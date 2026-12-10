// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import SwiftData
import Testing

@MainActor
struct ContactPageRepositoryTests {
    private let harness = Harness()

    private func signedIn() async throws -> ContactPageRepository {
        harness.monica.settings.vaults = FakeMonica.threeVaults
        harness.monica.settings.contactSheets = FakeMonica.sheetsOfTheDesign
        try await harness.signIn()
        return harness.contactPageRepository
    }

    /// Every request whose path ends with `route`, as URL components.
    private func requests(endingWith route: String) -> [URLComponents] {
        harness.monica.requests
            .filter { $0.url.path().hasSuffix(route) }
            .compactMap { URLComponents(url: $0.url, resolvingAgainstBaseURL: false) }
    }

    private func query(_ components: URLComponents?) -> [String: String] {
        Dictionary((components?.queryItems ?? []).map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { $1 })
    }

    private func records() throws -> [CachedContactPart] {
        try #require(harness.offlineCopy.context).fetch(FetchDescriptor<CachedContactPart>())
    }

    // MARK: Asking the instance

    @Test func `the contact part asks the contact`() async throws {
        let repository = try await signedIn()

        let content = try await repository.part(.contact, vaultID: "personal", contactID: "chandlerbing")

        #expect(requests(endingWith: "/api/v1/vaults/personal/contacts/chandlerbing").count == 1)
        guard case let .contact(summary) = content else {
            Issue.record("Expected the contact, got \(content)")
            return
        }
        #expect(summary.name == "Chandler Bing")
        #expect(summary.age == 58)
    }

    @Test func `the pages part asks the contact's pages`() async throws {
        let repository = try await signedIn()

        let content = try await repository.part(.pages, vaultID: "personal", contactID: "rossgeller")

        #expect(requests(endingWith: "/contacts/rossgeller/pages").count == 1)
        #expect(content == .pages(ContactPages(pages: [TemplatePage(id: "p-work", key: "work", label: "Work", sections: [
            TemplateSection(id: "s-job", title: "Job", fields: [
                TemplateField(
                    id: "f-company", label: "Company", type: "text", isHidden: false,
                    value: "Museum of Prehistoric History", rawValue: nil, file: nil, rows: nil, storesValue: true, isRequired: false
                ),
                TemplateField(
                    id: "f-phone", label: "Work phone", type: "phone", isHidden: false,
                    value: nil, rawValue: nil, file: nil, rows: nil, storesValue: true, isRequired: false
                ),
            ]),
        ])])))
    }

    @Test func `the reminders part asks the dates and the reminders, a hundred at a time`() async throws {
        let repository = try await signedIn()

        let content = try await repository.part(.reminders, vaultID: "personal", contactID: "chandlerbing")

        #expect(query(requests(endingWith: "/contacts/chandlerbing/reminder-occurrences").first) == ["per_page": "100"])
        #expect(query(requests(endingWith: "/contacts/chandlerbing/reminders").first) == ["per_page": "100"])
        guard case let .reminders(reminders) = content else {
            Issue.record("Expected reminders, got \(content)")
            return
        }
        #expect(reminders.dates.count == 4)
        #expect(reminders.dates.first?.repeat == .init(cadence: .monthly, interval: 1))
    }

    @Test func `the relationships part asks the links and the relationship types`() async throws {
        let repository = try await signedIn()

        let content = try await repository.part(.relationships, vaultID: "personal", contactID: "chandlerbing")

        #expect(query(requests(endingWith: "/contacts/chandlerbing/relationships").first) == ["per_page": "100", "page": "1"])
        #expect(query(requests(endingWith: "/api/v1/relationship-types").first) == ["per_page": "100", "page": "1"])
        guard case let .relationships(relationships) = content else {
            Issue.record("Expected relationships, got \(content)")
            return
        }
        #expect(relationships.relationships.count == 7)
        #expect(relationships.relationships.first?.behaviour == .parentage)
    }

    @Test func `relationships follow every page until the total`() async throws {
        let repository = try await signedIn()
        harness.monica.settings.contactSheets["popular"] = FakeMonica.linkedToMany(230)

        let content = try await repository.part(.relationships, vaultID: "personal", contactID: "popular")

        #expect(requests(endingWith: "/contacts/popular/relationships").map { query($0)["page"] } == ["1", "2", "3"])
        guard case let .relationships(relationships) = content else {
            Issue.record("Expected relationships, got \(content)")
            return
        }
        #expect(relationships.relationships.count == 230)
        #expect(relationships.relationships.last?.other.name == "Friend 230")
    }

    @Test func `the groups part asks the contact's groups`() async throws {
        let repository = try await signedIn()

        let content = try await repository.part(.groups, vaultID: "personal", contactID: "chandlerbing")

        #expect(requests(endingWith: "/contacts/chandlerbing/groups").count == 1)
        guard case let .groups(groups) = content else {
            Issue.record("Expected groups, got \(content)")
            return
        }
        #expect(groups.memberships.count == 3)
    }

    @Test func `the timeline part asks the contact's five latest past life events`() async throws {
        let repository = try await signedIn()

        let content = try await repository.part(.timeline, vaultID: "personal", contactID: "chandlerbing")

        let request = try #require(requests(endingWith: "/vaults/personal/life-events").first)
        #expect(query(request) == ["contact": "chandlerbing", "slice": "past", "per_page": "5"])
        let slices = try #require(requests(endingWith: "/vaults/personal/life-event-slices").first)
        #expect(query(slices) == ["contact": "chandlerbing"])
        guard case let .timeline(timeline) = content else {
            Issue.record("Expected the timeline, got \(content)")
            return
        }
        #expect(timeline.events.count == 5)
        #expect(timeline.total == 6)
        #expect(timeline.upcoming == 2)
        #expect(timeline.hasMore)
    }

    @Test func `a timeline kept before upcoming events were counted still reads`() throws {
        let json = Data(#"{"events":[],"total":3}"#.utf8)

        let timeline = try JSONDecoder().decode(ContactTimeline.self, from: json)

        #expect(timeline == ContactTimeline(events: [], total: 3, upcoming: 0))
    }

    @Test func `ids are percent-encoded in the path`() async throws {
        let repository = try await signedIn()

        _ = try? await repository.part(.contact, vaultID: "personal", contactID: "a b")

        #expect(harness.monica.requests.last?.url.absoluteString.hasSuffix("/contacts/a%20b") == true)
    }

    // MARK: Errors

    @Test func `a contact the instance does not have is not found`() async throws {
        let repository = try await signedIn()

        await #expect(throws: ApiError.notFound) {
            try await repository.part(.contact, vaultID: "personal", contactID: "nobody")
        }
    }

    @Test func `groups switched off answer not found`() async throws {
        let repository = try await signedIn()
        harness.monica.settings.groupsOff = true

        await #expect(throws: ApiError.notFound) {
            try await repository.part(.groups, vaultID: "personal", contactID: "chandlerbing")
        }
    }

    @Test(arguments: [FakeMonica.ContactRoute.reminderDates, .reminders])
    func `the reminders part fails when either request fails`(route: FakeMonica.ContactRoute) async throws {
        let repository = try await signedIn()
        harness.monica.settings.failingContactRoutes = [route]

        await #expect(throws: ApiError.failed(.unreachable)) {
            try await repository.part(.reminders, vaultID: "personal", contactID: "chandlerbing")
        }
        #expect(repository.cachedPart(.reminders, vaultID: "personal", contactID: "chandlerbing") == nil)
    }

    @Test(arguments: [FakeMonica.ContactRoute.relationships, .relationshipTypes])
    func `the relationships part fails when either request fails`(route: FakeMonica.ContactRoute) async throws {
        let repository = try await signedIn()
        harness.monica.settings.failingContactRoutes = [route]

        await #expect(throws: ApiError.failed(.unreachable)) {
            try await repository.part(.relationships, vaultID: "personal", contactID: "chandlerbing")
        }
    }

    @Test func `an unavailable instance fails as unavailable`() async throws {
        let repository = try await signedIn()
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/pages") ? .json(503, "{}") : nil
        }

        await #expect(throws: ApiError.failed(.unavailable)) {
            try await repository.part(.pages, vaultID: "personal", contactID: "chandlerbing")
        }
    }

    @Test func `a refused request fails as invalid`() async throws {
        let repository = try await signedIn()
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/life-events") ? .json(422, #"{"message":"No.","errors":{}}"#) : nil
        }

        await #expect(throws: ApiError.invalid(Refusal(message: "No."))) {
            try await repository.part(.timeline, vaultID: "personal", contactID: "chandlerbing")
        }
    }

    // MARK: The offline copy

    @Test func `each answer is kept, one record per vault, contact and part`() async throws {
        let repository = try await signedIn()

        for part in ContactPart.allCases {
            _ = try await repository.part(part, vaultID: "personal", contactID: "chandlerbing")
        }
        _ = try await repository.part(.contact, vaultID: "personal", contactID: "chandlerbing")
        _ = try await repository.part(.contact, vaultID: "work", contactID: "chandlerbing")

        #expect(try records().count == 7)
        for part in ContactPart.allCases {
            let cached = try #require(repository.cachedPart(part, vaultID: "personal", contactID: "chandlerbing"))
            #expect(cached.value.part == part)
            #expect(cached.updatedAt == harness.clock.now)
        }
    }

    @Test func `a new answer replaces the kept one`() async throws {
        let repository = try await signedIn()
        _ = try await repository.part(.contact, vaultID: "personal", contactID: "rossgeller")
        harness.monica.settings.contactSheets["rossgeller"]?.contact = FakeMonica.contactJSON(id: "rossgeller", name: "Dr. Ross Geller")
        harness.clock.advance(by: 60)

        let content = try await repository.part(.contact, vaultID: "personal", contactID: "rossgeller")

        let cached = try #require(repository.cachedPart(.contact, vaultID: "personal", contactID: "rossgeller"))
        #expect(cached.value == content)
        #expect(cached.updatedAt == harness.clock.now)
        #expect(try records().count == 1)
    }

    @Test func `only the contact part carries the contact's last change`() async throws {
        let repository = try await signedIn()

        _ = try await repository.part(.contact, vaultID: "personal", contactID: "chandlerbing")
        _ = try await repository.part(.pages, vaultID: "personal", contactID: "chandlerbing")

        let rows = try records()
        #expect(rows.first { $0.part == "contact" }?.serverUpdatedAt == Date(timeIntervalSince1970: 1_796_000_000))
        #expect(rows.first { $0.part == "pages" }?.serverUpdatedAt == nil)
        #expect(rows.allSatisfy { $0.syncState == .synced && $0.serverID == nil })
    }

    @Test func `a failed answer keeps the copy`() async throws {
        let repository = try await signedIn()
        _ = try await repository.part(.pages, vaultID: "personal", contactID: "chandlerbing")
        harness.monica.settings.failingContactRoutes = [.pages]

        _ = try? await repository.part(.pages, vaultID: "personal", contactID: "chandlerbing")

        #expect(repository.cachedPart(.pages, vaultID: "personal", contactID: "chandlerbing") != nil)
    }

    @Test func `a copy that cannot be read is no copy`() async throws {
        let repository = try await signedIn()
        _ = try await repository.part(.pages, vaultID: "personal", contactID: "chandlerbing")
        try records().first?.content = Data("{\"later\":true}".utf8)

        #expect(repository.cachedPart(.pages, vaultID: "personal", contactID: "chandlerbing") == nil)
    }

    @Test func `no part is kept before an answer`() async throws {
        let repository = try await signedIn()

        #expect(repository.cachedPart(.contact, vaultID: "personal", contactID: "chandlerbing") == nil)
    }

    @Test func `forgetting a contact removes only its parts`() async throws {
        let repository = try await signedIn()
        _ = try await repository.part(.contact, vaultID: "personal", contactID: "chandlerbing")
        _ = try await repository.part(.pages, vaultID: "personal", contactID: "chandlerbing")
        _ = try await repository.part(.contact, vaultID: "personal", contactID: "rossgeller")
        _ = try await repository.part(.contact, vaultID: "work", contactID: "chandlerbing")

        repository.forget(vaultID: "personal", contactID: "chandlerbing")

        #expect(repository.cachedPart(.contact, vaultID: "personal", contactID: "chandlerbing") == nil)
        #expect(repository.cachedPart(.pages, vaultID: "personal", contactID: "chandlerbing") == nil)
        #expect(repository.cachedPart(.contact, vaultID: "personal", contactID: "rossgeller") != nil)
        #expect(repository.cachedPart(.contact, vaultID: "work", contactID: "chandlerbing") != nil)
    }

    @Test func `no photo address is kept, and every part stays synced`() async throws {
        let repository = try await signedIn()

        for part in ContactPart.allCases {
            _ = try await repository.part(part, vaultID: "personal", contactID: "chandlerbing")
        }

        let rows = try records()
        #expect(rows.count == ContactPart.allCases.count)
        for row in rows {
            let json = try #require(String(bytes: row.content, encoding: .utf8))
            #expect(!json.contains("avatar") && !json.contains("files/"))
            #expect(row.syncState == .synced)
        }
    }

    @Test func `the instance address is the session's`() async throws {
        let repository = try await signedIn()

        #expect(repository.instanceBase == harness.monica.base)
    }
}
