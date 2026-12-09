// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import SwiftData

/// The single source of truth for vaults' dashboards: each section is one small page asked of the
/// instance, which computes every list and count, and is kept on its own in the offline copy, so a
/// section shows at once, refreshes or goes stale without the others. See
/// `specs/006-vault-dashboard/contracts/monica-api.md` and `research.md`, R1 to R4.
@MainActor
final class DashboardRepository {
    /// How many people Recently viewed asks for, as the web lists them.
    static let recentlyViewedAsked = 5

    private let sessionManager: SessionManager
    private let offlineCopy: OfflineCopy
    private let now: () -> Date
    private let calendar: Calendar

    init(
        sessionManager: SessionManager,
        offlineCopy: OfflineCopy,
        now: @escaping () -> Date = Date.init,
        calendar: Calendar = .current
    ) {
        self.sessionManager = sessionManager
        self.offlineCopy = offlineCopy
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

    /// One section of a vault's dashboard, as the instance answers it now, kept in the copy. An
    /// instance before Monica PR #8114 refuses Recently viewed with `.invalid`.
    func section(_ kind: DashboardSectionKind, vaultID: String) async throws(ApiError) -> DashboardSection {
        let vault = vaultID.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? vaultID
        let path = "/api/v1/vaults/\(vault)"
        let section: DashboardSection
        switch kind {
        case .timeline:
            let page: ApiPage<LifeEventResource> =
                try await get("\(path)/life-events?slice=past&per_page=\(DashboardSection.rowsShown)")
            section = DashboardSection(kind: kind, count: page.total, entries: .timeline(page.items.compactMap(\.entry)))
        case .attention:
            let page: ApiPage<ReminderDateResource> =
                try await get("\(path)/reminder-occurrences?per_page=\(DashboardSection.rowsShown)")
            let today = today
            section = DashboardSection(kind: kind, count: page.total, entries: .attention(page.items.compactMap { $0.entry(today: today) }))
        case .favourites:
            let page: ApiPage<ContactResource> =
                try await get("\(path)/contacts?filter=favourites&sort=name&per_page=\(DashboardSection.rowsShown)")
            section = DashboardSection(kind: kind, count: page.total, entries: .people(page.items.map(\.entry)))
        case .recent:
            let page: ApiPage<ContactResource> = try await get(
                "\(path)/contacts?sort=last-viewed&direction=desc&per_page=\(Self.recentlyViewedAsked)"
            )
            // People never viewed come last in the answer; they are not "recently viewed".
            let viewed = page.items.map(\.entry).filter { $0.viewedAt != nil }
            section = DashboardSection(kind: kind, count: viewed.count, entries: .people(viewed))
        }
        keep(section, vaultID: vaultID)
        return section
    }

    private func get<Value: Decodable>(_ path: String) async throws(ApiError) -> Value {
        let response: MonicaClient.Response
        do {
            response = try await sessionManager.authorized("GET", path)
        } catch {
            throw ApiError(error)
        }
        return try response.decoded()
    }

    // MARK: The offline copy

    /// A section as the instance last answered it, or nil when none was kept or it cannot be read
    /// (a copy written by a later version of the app).
    func cachedSection(_ kind: DashboardSectionKind, vaultID: String) -> Cached<DashboardSection>? {
        guard let row = row(kind, vaultID: vaultID),
              let entries = try? JSONDecoder().decode(DashboardEntries.self, from: row.entries)
        else { return nil }
        return Cached(value: DashboardSection(kind: kind, count: row.count, entries: entries), updatedAt: row.syncedAt)
    }

    /// Forgets every section of a vault the instance no longer has.
    func forget(vaultID: String) {
        guard let context = offlineCopy.context,
              let rows = try? context.fetch(FetchDescriptor<CachedDashboardSection>(predicate: #Predicate { $0.vaultID == vaultID }))
        else { return }
        for row in rows {
            context.delete(row)
        }
        offlineCopy.save()
    }

    /// Takes a contact deleted on the instance out of the people the copy lists (Favourite people,
    /// Recently viewed), and out of their counts. The instance's next answer replaces it anyway.
    func forget(contactID: String, vaultID: String) {
        guard let context = offlineCopy.context,
              let rows = try? context.fetch(FetchDescriptor<CachedDashboardSection>(predicate: #Predicate { $0.vaultID == vaultID }))
        else { return }
        for row in rows {
            guard case let .people(people) = try? JSONDecoder().decode(DashboardEntries.self, from: row.entries) else { continue }
            let kept = people.filter { $0.id != contactID }
            guard kept.count < people.count, let entries = try? JSONEncoder().encode(DashboardEntries.people(kept)) else { continue }
            row.entries = entries
            row.count = max(row.count - (people.count - kept.count), 0)
        }
        offlineCopy.save()
    }

    /// Makes the copy of a section what the instance just answered. Read only: a section is never
    /// changed on the phone, so it always matches the instance.
    private func keep(_ section: DashboardSection, vaultID: String) {
        guard let context = offlineCopy.context, let entries = try? JSONEncoder().encode(section.entries) else { return }
        if let row = row(section.kind, vaultID: vaultID) {
            row.count = section.count
            row.entries = entries
            row.syncedAt = now()
        } else {
            context.insert(CachedDashboardSection(
                vaultID: vaultID, kind: section.kind.rawValue, count: section.count, entries: entries, syncedAt: now()
            ))
        }
        offlineCopy.save()
    }

    private func row(_ kind: DashboardSectionKind, vaultID: String) -> CachedDashboardSection? {
        let kind = kind.rawValue
        var descriptor = FetchDescriptor<CachedDashboardSection>(predicate: #Predicate { $0.vaultID == vaultID && $0.kind == kind })
        descriptor.fetchLimit = 1
        return try? offlineCopy.context?.fetch(descriptor).first
    }
}
