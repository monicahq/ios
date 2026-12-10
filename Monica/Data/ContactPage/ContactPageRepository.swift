// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import SwiftData

/// The single source of truth for contacts' pages: each part is asked of the instance on its own and
/// kept on its own in the offline copy, so a part shows at once, refreshes or goes stale without the
/// others. See `specs/009-contact-view/contracts/monica-api.md` and `research.md`, R1 and R6.
@MainActor
final class ContactPageRepository {
    /// The largest page the API gives.
    static let pageSize = 100

    private let sessionManager: SessionManager
    private let offlineCopy: OfflineCopy
    /// The People rows and dashboard sections a deleted contact leaves.
    private let contacts: ContactRepository
    private let dashboard: DashboardRepository
    private let now: () -> Date
    private let calendar: Calendar

    init(
        sessionManager: SessionManager,
        offlineCopy: OfflineCopy,
        contacts: ContactRepository,
        dashboard: DashboardRepository,
        now: @escaping () -> Date = Date.init,
        calendar: Calendar = .current
    ) {
        self.sessionManager = sessionManager
        self.offlineCopy = offlineCopy
        self.contacts = contacts
        self.dashboard = dashboard
        self.now = now
        self.calendar = calendar
    }

    /// The instance address, under which contacts' photos are asked; nil while signed out.
    var instanceBase: String? {
        sessionManager.session?.instance
    }

    /// Today on the phone, which separates what is overdue from what is upcoming.
    var today: Day {
        Day(now(), calendar: calendar)
    }

    // MARK: The instance

    /// One part of a contact's page, as the instance answers it now, kept in the copy. A part made of
    /// two requests asks both together and succeeds only when both do.
    func part(_ part: ContactPart, vaultID: String, contactID: String) async throws(ApiError) -> ContactPartContent {
        let vault = Self.encoded(vaultID)
        let contact = Self.encoded(contactID)
        let path = "/api/v1/vaults/\(vault)/contacts/\(contact)"
        let content: ContactPartContent
        var updatedAt: Date?
        switch part {
        case .contact:
            let answer: ApiDocument<ContactSummaryResource> = try await get(path)
            updatedAt = answer.data.attributes.updatedAt.map { Date(timeIntervalSince1970: $0) }
            content = .contact(answer.data.summary)
        case .pages:
            let answer: ApiDocument<ContactPagesResource> = try await get("\(path)/pages")
            content = .pages(answer.data.pages)
        case .reminders:
            async let dates: ApiPage<ReminderDateResource> = get("\(path)/reminder-occurrences?per_page=\(Self.pageSize)")
            async let reminders: ApiPage<ReminderResource> = get("\(path)/reminders?per_page=\(Self.pageSize)")
            let datesAnswer: ApiPage<ReminderDateResource>, remindersAnswer: ApiPage<ReminderResource>
            do {
                (datesAnswer, remindersAnswer) = try await (dates, reminders)
            } catch {
                throw Self.apiError(error)
            }
            content = .reminders(contactReminders(dates: datesAnswer.items, reminders: remindersAnswer.items, today: today))
        case .relationships:
            async let relationships: [RelationshipResource] = every("\(path)/relationships")
            async let types: [RelationshipTypeResource] = every("/api/v1/relationship-types")
            let relationshipsAnswer: [RelationshipResource], typesAnswer: [RelationshipTypeResource]
            do {
                (relationshipsAnswer, typesAnswer) = try await (relationships, types)
            } catch {
                throw Self.apiError(error)
            }
            content = .relationships(contactRelationships(contactID: contactID, relationships: relationshipsAnswer, types: typesAnswer))
        case .groups:
            let answer: ApiList<MembershipResource> = try await get("\(path)/groups")
            content = .groups(ContactGroups(memberships: answer.items.map(\.membership)))
        case .timeline:
            content = try await .timeline(timelineBlock(vault: vault, contact: contact, contactID: contactID))
        }
        keep(content, vaultID: vaultID, contactID: contactID, serverUpdatedAt: updatedAt)
        return content
    }

    /// Marks a contact as a favourite or takes the mark off, stating the state wanted rather than
    /// asking for a toggle, and returns the contact as the instance now reads, kept in the copy.
    /// Nothing is written on the phone before the instance answers. See
    /// `specs/012-contact-favorite/contracts/monica-api.md`.
    func setFavourite(_ favourite: Bool, vaultID: String, contactID: String) async throws(ApiError) -> ContactSummary {
        let path = "/api/v1/vaults/\(Self.encoded(vaultID))/contacts/\(Self.encoded(contactID))/favourite"
        let answer: ApiDocument<ContactSummaryResource> = try await send("PUT", path, json: Data(#"{"favourite":\#(favourite)}"#.utf8))
            .decoded()
        let summary = answer.data.summary
        let updatedAt = answer.data.attributes.updatedAt.map { Date(timeIntervalSince1970: $0) }
        keep(.contact(summary), vaultID: vaultID, contactID: contactID, serverUpdatedAt: updatedAt)
        return summary
    }

    // MARK: Editing (`specs/014-contact-edit/contracts/monica-api.md`)

    /// Changes the parts of the name sent (by API key; nil clears one) and returns the contact as the
    /// instance now reads, kept in the copy. The parts not sent stay as they are on the instance.
    func saveName(_ changes: [String: String?], vaultID: String, contactID: String) async throws(ApiError) -> ContactSummary {
        let body = changes.mapValues { $0.map { $0 as Any } ?? NSNull() }
        let json = (try? JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])) ?? Data("{}".utf8)
        return try await write("PUT", "name", json: json, vaultID: vaultID, contactID: contactID)
    }

    /// Deletes a contact, then forgets it on the phone: its page, its People row and its place on the
    /// dashboard, so nothing shows it offline. A contact the instance no longer has counts as
    /// deleted. Nothing is forgotten when the instance refuses or cannot be reached.
    func delete(vaultID: String, contactID: String) async throws(ApiError) {
        let path = "/api/v1/vaults/\(Self.encoded(vaultID))/contacts/\(Self.encoded(contactID))"
        do {
            try await send("DELETE", path, json: nil).succeeded()
        } catch .notFound {
            // Already deleted (on the web, or by a first try whose answer was lost).
        }
        forget(vaultID: vaultID, contactID: contactID)
        contacts.forget(contactID: contactID, vaultID: vaultID)
        dashboard.forget(contactID: contactID, vaultID: vaultID)
    }

    // MARK: Sections (`specs/016-contact-section-edit/contracts/monica-api.md`)

    /// Writes the fields of one section that changed, in one call, and returns the contact as the
    /// instance now reads, kept in the copy. The pages are asked again by the page afterwards
    /// (research.md R9). A file goes in a multipart body, anything else as JSON.
    func saveSection(
        _ changes: SectionChanges,
        sectionID: String,
        vaultID: String,
        contactID: String
    ) async throws(ApiError) -> ContactSummary {
        let route = "sections/\(Self.encoded(sectionID))"
        guard changes.needsMultipart else {
            return try await write("PUT", route, json: changes.json(), vaultID: vaultID, contactID: contactID)
        }
        let path = "/api/v1/vaults/\(Self.encoded(vaultID))/contacts/\(Self.encoded(contactID))/\(route)"
        let response: MonicaClient.Response
        do {
            let body = MultipartBody(parts: changes.formParts())
            response = try await sessionManager.authorized("POST", path, json: body.data, contentType: body.contentType)
        } catch {
            throw ApiError(error)
        }
        let answer: ApiDocument<ContactSummaryResource> = try response.decoded()
        let summary = answer.data.summary
        let updatedAt = answer.data.attributes.updatedAt.map { Date(timeIntervalSince1970: $0) }
        keep(.contact(summary), vaultID: vaultID, contactID: contactID, serverUpdatedAt: updatedAt)
        return summary
    }

    /// Sends a change of the contact to `…/contacts/{c}/{route}` and keeps the contact it answers.
    private func write(
        _ method: String, _ route: String, json: Data?, vaultID: String, contactID: String
    ) async throws(ApiError) -> ContactSummary {
        let path = "/api/v1/vaults/\(Self.encoded(vaultID))/contacts/\(Self.encoded(contactID))/\(route)"
        let answer: ApiDocument<ContactSummaryResource> = try await send(method, path, json: json).decoded()
        let summary = answer.data.summary
        let updatedAt = answer.data.attributes.updatedAt.map { Date(timeIntervalSince1970: $0) }
        keep(.contact(summary), vaultID: vaultID, contactID: contactID, serverUpdatedAt: updatedAt)
        return summary
    }

    /// The Timeline block: the five latest past life events, and how many are upcoming, asked
    /// together. `vault` and `contact` are already encoded.
    private func timelineBlock(vault: String, contact: String, contactID: String) async throws(ApiError) -> ContactTimeline {
        async let past: ApiPage<LifeEventResource> = get(
            "/api/v1/vaults/\(vault)/life-events?contact=\(contact)&slice=past&per_page=\(ContactTimeline.rowsShown)"
        )
        async let slices: ApiList<TimelineSliceResource> = get("/api/v1/vaults/\(vault)/life-event-slices?contact=\(contact)")
        let pastAnswer: ApiPage<LifeEventResource>, slicesAnswer: ApiList<TimelineSliceResource>
        do {
            (pastAnswer, slicesAnswer) = try await (past, slices)
        } catch {
            throw Self.apiError(error)
        }
        return ContactTimeline(
            events: pastAnswer.items.map { $0.event(contactID: contactID) },
            total: pastAnswer.total,
            upcoming: TimelineCounts(slicesAnswer.items).upcoming
        )
    }

    // MARK: Whole timeline (`specs/015-contact-timeline/contracts/monica-api.md`)

    /// The first load of a contact's whole timeline: the counts of every slice and the first page of
    /// the upcoming and past slices, asked together.
    func wholeTimeline(vaultID: String, contactID: String) async throws(ApiError) -> WholeTimeline {
        let vault = Self.encoded(vaultID)
        let contact = Self.encoded(contactID)
        async let slices: ApiList<TimelineSliceResource> = get("/api/v1/vaults/\(vault)/life-event-slices?contact=\(contact)")
        async let upcoming = timelinePage(TimelinePageRequest(slice: .upcoming, page: 1), vaultID: vaultID, contactID: contactID)
        async let past = timelinePage(TimelinePageRequest(slice: .past, page: 1), vaultID: vaultID, contactID: contactID)
        let slicesAnswer: ApiList<TimelineSliceResource>, upcomingRows: TimelineRows, pastRows: TimelineRows
        do {
            (slicesAnswer, upcomingRows, pastRows) = try await (slices, upcoming, past)
        } catch {
            throw Self.apiError(error)
        }
        let timeline = WholeTimeline.first(counts: TimelineCounts(slicesAnswer.items), upcoming: upcomingRows, past: pastRows)
        if let data = try? JSONEncoder().encode(timeline) {
            store(data, part: Self.wholeTimelinePart, vaultID: vaultID, contactID: contactID, serverUpdatedAt: nil)
        }
        return timeline
    }

    /// One page of one slice of a contact's life events.
    func timelinePage(_ request: TimelinePageRequest, vaultID: String, contactID: String) async throws(ApiError) -> TimelineRows {
        let path = "/api/v1/vaults/\(Self.encoded(vaultID))/life-events?contact=\(Self.encoded(contactID))"
            + "&slice=\(request.slice.queryValue)&per_page=\(WholeTimeline.pageSize)&page=\(request.page)"
        let answer: ApiPage<LifeEventResource> = try await get(path)
        return TimelineRows(events: answer.items.map { $0.event(contactID: contactID) }, total: answer.total)
    }

    /// The error of one of two requests started together.
    private static func apiError(_ error: any Error) -> ApiError {
        error as? ApiError ?? .failed(.unexpectedAnswer)
    }

    /// Every item of a paged list, page after page until the instance's total is reached.
    private func every<Item: Decodable & Sendable>(_ path: String) async throws(ApiError) -> [Item] {
        var items: [Item] = []
        var page = 1
        while true {
            let answer: ApiPage<Item> = try await get("\(path)?per_page=\(Self.pageSize)&page=\(page)")
            items += answer.items
            // An empty page ends it too, should the total be wrong.
            guard items.count < answer.total, !answer.items.isEmpty else { return items }
            page += 1
        }
    }

    private func get<Value: Decodable>(_ path: String) async throws(ApiError) -> Value {
        try await send("GET", path, json: nil).decoded()
    }

    private func send(_ method: String, _ path: String, json: Data?) async throws(ApiError) -> MonicaClient.Response {
        do {
            return try await sessionManager.authorized(method, path, json: json)
        } catch {
            throw ApiError(error)
        }
    }

    private static func encoded(_ id: String) -> String {
        id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
    }

    // MARK: The offline copy

    /// A part as the instance last answered it, or nil when none was kept or it cannot be read (a
    /// copy written by a later version of the app).
    func cachedPart(_ part: ContactPart, vaultID: String, contactID: String) -> Cached<ContactPartContent>? {
        guard let row = row(part.rawValue, vaultID: vaultID, contactID: contactID),
              let content = try? JSONDecoder().decode(ContactPartContent.self, from: row.content),
              content.part == part
        else { return nil }
        return Cached(value: content, updatedAt: row.syncedAt)
    }

    /// The name under which the first load of a contact's whole timeline is kept. Not a
    /// `ContactPart`: the contact's page does not load it (`specs/015-contact-timeline/research.md`, R4).
    static let wholeTimelinePart = "wholeTimeline"

    /// The first load of a contact's whole timeline as the instance last answered it; nil when none
    /// was kept or it cannot be read.
    func cachedWholeTimeline(vaultID: String, contactID: String) -> Cached<WholeTimeline>? {
        guard let row = row(Self.wholeTimelinePart, vaultID: vaultID, contactID: contactID),
              let timeline = try? JSONDecoder().decode(WholeTimeline.self, from: row.content)
        else { return nil }
        return Cached(value: timeline, updatedAt: row.syncedAt)
    }

    /// Forgets every part of a contact the instance no longer has, its whole timeline included.
    func forget(vaultID: String, contactID: String) {
        guard let context = offlineCopy.context,
              let rows = try? context.fetch(FetchDescriptor<CachedContactPart>(
                  predicate: #Predicate { $0.vaultID == vaultID && $0.contactID == contactID }
              ))
        else { return }
        for row in rows {
            context.delete(row)
        }
        offlineCopy.save()
    }

    /// Makes the copy of a part what the instance just answered. Read only: a part is never changed
    /// on the phone. No photo address is kept: the summary only says whether there is a photo.
    private func keep(_ content: ContactPartContent, vaultID: String, contactID: String, serverUpdatedAt: Date?) {
        guard let data = try? JSONEncoder().encode(content) else { return }
        store(data, part: content.part.rawValue, vaultID: vaultID, contactID: contactID, serverUpdatedAt: serverUpdatedAt)
    }

    /// Makes the row named `part` hold `data`, answered now.
    private func store(_ data: Data, part: String, vaultID: String, contactID: String, serverUpdatedAt: Date?) {
        guard let context = offlineCopy.context else { return }
        if let row = row(part, vaultID: vaultID, contactID: contactID) {
            row.content = data
            row.serverUpdatedAt = serverUpdatedAt
            row.syncedAt = now()
        } else {
            context.insert(CachedContactPart(
                vaultID: vaultID, contactID: contactID, part: part,
                content: data, serverUpdatedAt: serverUpdatedAt, syncedAt: now()
            ))
        }
        offlineCopy.save()
    }

    private func row(_ part: String, vaultID: String, contactID: String) -> CachedContactPart? {
        var descriptor = FetchDescriptor<CachedContactPart>(
            predicate: #Predicate { $0.vaultID == vaultID && $0.contactID == contactID && $0.part == part }
        )
        descriptor.fetchLimit = 1
        return try? offlineCopy.context?.fetch(descriptor).first
    }
}

extension ContactPageRepository {
    /// Every country an address can be in, the account's favourites first, as the instance names
    /// them. Not kept: preparing a write (constitution, principle VIII, named exception).
    func countries() async throws(ApiError) -> [Country] {
        let answer: CountriesAnswer = try await get("/api/v1/countries")
        // A favourite is listed twice: first among the favourites, then in its place among all.
        var counts: [String: Int] = [:]
        for item in answer.data {
            counts[item.code, default: 0] += 1
        }
        var seen = Set<String>()
        return answer.data.map { item in
            let isFavourite = item.favouriteID != nil && counts[item.code, default: 0] > 1 && seen.insert(item.code).inserted
            return Country(code: item.code, name: item.name, isFavourite: isFavourite)
        }
    }
}
