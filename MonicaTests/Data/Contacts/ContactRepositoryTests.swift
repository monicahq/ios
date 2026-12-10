// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import SwiftData
import Testing

@MainActor
struct ContactRepositoryTests {
    private let harness = Harness()

    /// Signed in to the three vaults of the fake, `personal` holding the design's people and `work`
    /// holding 150 people.
    private func signedIn() async throws -> ContactRepository {
        harness.monica.settings.vaults = FakeMonica.threeVaults
        harness.monica.settings.dashboards = [
            "personal": FakeMonica.Dashboard(contacts: FakeMonica.peopleOfTheDesign),
            "work": FakeMonica.Dashboard(contacts: FakeMonica.manyPeople(150)),
        ]
        try await harness.signIn()
        return harness.contactRepository
    }

    private func lastQuery() throws -> [String: String] {
        let request = try #require(harness.monica.requests.last { $0.url.path().hasSuffix("/contacts") })
        let components = try #require(URLComponents(url: request.url, resolvingAgainstBaseURL: false))
        return Dictionary((components.queryItems ?? []).map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { $1 })
    }

    /// One parameter of the last contacts request.
    private func value(_ name: String) throws -> String? {
        try lastQuery()[name]
    }

    // MARK: Asking the instance

    @Test func `asks a page of a hundred people, by name, as the web lists them`() async throws {
        let repository = try await signedIn()

        let page = try await repository.page(vaultID: "work", filter: .all, page: 1)

        let request = try #require(harness.monica.requests.last)
        #expect(request.url.path().hasSuffix("/api/v1/vaults/work/contacts"))
        #expect(try lastQuery() == ["filter": "all", "sort": "name", "per_page": "100", "page": "1"])
        #expect(page.rows.count == 100)
        #expect(page.total == 150)
        #expect(page.page == 1)
        #expect(page.rows.first?.name == "Person 001")
    }

    @Test func `the next page holds the people after`() async throws {
        let repository = try await signedIn()

        let page = try await repository.page(vaultID: "work", filter: .all, page: 2)

        #expect(try value("page") == "2")
        #expect(page.rows.map(\.name).first == "Person 101")
        #expect(page.rows.count == 50)
    }

    @Test func `each filter asks the instance for its grouping`() async throws {
        let repository = try await signedIn()

        let favourites = try await repository.page(vaultID: "personal", filter: .favourites, page: 1)
        #expect(try value("filter") == "favourites")
        let partial = try await repository.page(vaultID: "personal", filter: .partial, page: 1)
        #expect(try value("filter") == "names-only")
        let everybody = try await repository.page(vaultID: "personal", filter: .all, page: 1)

        #expect(favourites.rows.map(\.name) == ["Judy Geller", "Phoebe Buffay", "Rachel Green"])
        #expect(partial.rows.map(\.name) == ["Charles Bing", "Estelle Leonard", "Mr. Heckles"])
        #expect(partial.rows.allSatisfy { $0.isPartial })
        #expect(everybody.total == 22)
        #expect(!everybody.rows.contains { $0.isPartial })
    }

    @Test func `a search is sent trimmed, encoded, and at most 255 characters long`() async throws {
        let repository = try await signedIn()

        let found = try await repository.page(vaultID: "personal", filter: .all, query: "  chan ", page: 1)
        #expect(try value("query") == "chan")
        #expect(found.rows.map(\.name) == ["Chandler Bing"])

        _ = try await repository.page(vaultID: "personal", filter: .all, query: "a+b&c", page: 1)
        let request = try #require(harness.monica.requests.last)
        #expect(request.url.absoluteString.contains("query=a%2Bb%26c"))

        _ = try await repository.page(vaultID: "personal", filter: .all, query: String(repeating: "x", count: 300), page: 1)
        #expect(try value("query")?.count == 255)
    }

    @Test func `no query is sent without a search`() async throws {
        let repository = try await signedIn()

        _ = try await repository.page(vaultID: "personal", filter: .all, query: "   ", page: 1)

        #expect(try value("query") == nil)
    }

    @Test func `a vault deleted meanwhile is not found`() async throws {
        let repository = try await signedIn()
        harness.monica.settings.goneVaultIDs = ["work"]

        await #expect(throws: ApiError.notFound) {
            try await repository.page(vaultID: "work", filter: .all, page: 1)
        }
    }

    @Test func `no connection is a failure saying so`() async throws {
        let repository = try await signedIn()
        harness.monica.settings.unreachable = true

        await #expect(throws: ApiError.failed(.unreachable)) {
            try await repository.page(vaultID: "work", filter: .all, page: 1)
        }
    }

    // MARK: The offline copy

    private func records() throws -> [CachedContact] {
        try #require(harness.offlineCopy.context).fetch(FetchDescriptor<CachedContact>())
    }

    @Test func `the first page is kept, in order, with when it was answered`() async throws {
        let repository = try await signedIn()

        let page = try await repository.page(vaultID: "personal", filter: .all, page: 1)

        let cached = try #require(repository.cachedContacts(vaultID: "personal", filter: .all))
        #expect(cached.value == page.rows)
        #expect(cached.updatedAt == harness.clock.now)
        #expect(repository.cachedContacts(vaultID: "personal", filter: .favourites) == nil)
        #expect(repository.cachedContacts(vaultID: "work", filter: .all) == nil)
    }

    @Test func `each kept contact carries the five sync fields`() async throws {
        let repository = try await signedIn()

        _ = try await repository.page(vaultID: "personal", filter: .all, page: 1)

        let ross = try #require(try records().first { $0.serverID == "rossgeller" })
        #expect(ross.syncState == .synced)
        #expect(ross.syncedAt == harness.clock.now)
        #expect(ross.serverUpdatedAt == Date(timeIntervalSince1970: 1_796_000_000))
        #expect(ross.vaultID == "personal")
        #expect(ross.allPosition == 19)
        #expect(try Set(records().map(\.localID)).count == 22)
    }

    @Test func `a later page takes its places after the first`() async throws {
        let repository = try await signedIn()

        _ = try await repository.page(vaultID: "work", filter: .all, page: 1)
        _ = try await repository.page(vaultID: "work", filter: .all, page: 2)

        let cached = try #require(repository.cachedContacts(vaultID: "work", filter: .all))
        #expect(cached.value.count == 150)
        #expect(cached.value.map(\.name) == (1 ... 150).map { String(format: "Person %03d", $0) })
    }

    @Test func `a new first page makes the list that page, forgetting who is no longer listed`() async throws {
        let repository = try await signedIn()
        _ = try await repository.page(vaultID: "work", filter: .all, page: 1)
        _ = try await repository.page(vaultID: "work", filter: .all, page: 2)
        harness.monica.settings.dashboards["work"]?.contacts.removeFirst()

        _ = try await repository.page(vaultID: "work", filter: .all, page: 1)

        let cached = try #require(repository.cachedContacts(vaultID: "work", filter: .all))
        #expect(cached.value.count == 100)
        #expect(cached.value.first?.name == "Person 002")
        #expect(try records().count == 100)
    }

    @Test func `a contact in two lists is one record with two places`() async throws {
        let repository = try await signedIn()

        _ = try await repository.page(vaultID: "personal", filter: .all, page: 1)
        _ = try await repository.page(vaultID: "personal", filter: .favourites, page: 1)
        _ = try await repository.page(vaultID: "personal", filter: .partial, page: 1)

        let judy = try records().filter { $0.serverID == "judygeller" }
        #expect(judy.count == 1)
        #expect(judy.first?.allPosition == 11)
        #expect(judy.first?.favouritePosition == 0)
        #expect(try records().count == 25)
        #expect(repository.cachedContacts(vaultID: "personal", filter: .favourites)?.value.map(\.name)
            == ["Judy Geller", "Phoebe Buffay", "Rachel Green"])
    }

    @Test func `a contact leaving one list stays for the other`() async throws {
        let repository = try await signedIn()
        _ = try await repository.page(vaultID: "personal", filter: .all, page: 1)
        _ = try await repository.page(vaultID: "personal", filter: .favourites, page: 1)
        harness.monica.settings.dashboards["personal"]?.contacts[13].isFavourite = false

        _ = try await repository.page(vaultID: "personal", filter: .favourites, page: 1)

        let judy = try #require(try records().first { $0.serverID == "judygeller" })
        #expect(judy.favouritePosition == nil)
        #expect(judy.allPosition == 11)
        // Her values change when a list holding her is answered again.
        _ = try await repository.page(vaultID: "personal", filter: .all, page: 1)
        #expect(!judy.isFavourite)
    }

    @Test func `a contact with a change waiting is neither overwritten nor removed`() async throws {
        let repository = try await signedIn()
        _ = try await repository.page(vaultID: "personal", filter: .all, page: 1)
        let ross = try #require(try records().first { $0.serverID == "rossgeller" })
        ross.syncState = .pendingUpdate
        ross.nickname = "Edited offline"
        harness.monica.settings.dashboards["personal"]?.contacts.removeAll { $0.id == "rossgeller" }

        _ = try await repository.page(vaultID: "personal", filter: .all, page: 1)

        let kept = try #require(try records().first { $0.serverID == "rossgeller" })
        #expect(kept.nickname == "Edited offline")
        #expect(kept.allPosition == nil)
    }

    @Test func `a search's answer is not kept`() async throws {
        let repository = try await signedIn()

        _ = try await repository.page(vaultID: "personal", filter: .all, query: "ross", page: 1)

        #expect(repository.cachedContacts(vaultID: "personal", filter: .all) == nil)
        #expect(try records().isEmpty)
    }

    @Test func `forgetting a vault removes its people and only its`() async throws {
        let repository = try await signedIn()
        _ = try await repository.page(vaultID: "personal", filter: .all, page: 1)
        _ = try await repository.page(vaultID: "personal", filter: .partial, page: 1)
        _ = try await repository.page(vaultID: "work", filter: .all, page: 1)

        repository.forget(vaultID: "personal")

        #expect(repository.cachedContacts(vaultID: "personal", filter: .all) == nil)
        #expect(repository.cachedContacts(vaultID: "personal", filter: .partial) == nil)
        #expect(repository.cachedContacts(vaultID: "work", filter: .all)?.value.count == 100)
        #expect(try records().allSatisfy { $0.vaultID == "work" })
    }

    @Test func `forgetting a vault also removes the pages of its people, and only its`() async throws {
        let repository = try await signedIn()
        harness.monica.settings.contactSheets = FakeMonica.sheetsOfTheDesign
        let pages = harness.contactPageRepository
        _ = try await pages.part(.contact, vaultID: "personal", contactID: "chandlerbing")
        _ = try await pages.part(.pages, vaultID: "personal", contactID: "chandlerbing")
        _ = try await pages.part(.contact, vaultID: "work", contactID: "rossgeller")

        repository.forget(vaultID: "personal")

        #expect(pages.cachedPart(.contact, vaultID: "personal", contactID: "chandlerbing") == nil)
        #expect(pages.cachedPart(.pages, vaultID: "personal", contactID: "chandlerbing") == nil)
        #expect(pages.cachedPart(.contact, vaultID: "work", contactID: "rossgeller") != nil)
    }

    @Test func `the people kept are gone once the session ends`() async throws {
        let repository = try await signedIn()
        _ = try await repository.page(vaultID: "personal", filter: .all, page: 1)

        await harness.sessionManager.logOut()
        try await harness.signIn()

        #expect(repository.cachedContacts(vaultID: "personal", filter: .all) == nil)
    }

    // MARK: The people kept, for the search offline

    @Test func `nobody is kept until a list was answered`() async throws {
        let repository = try await signedIn()

        #expect(repository.keptPeople(vaultID: "personal") == nil)
        #expect(repository.keptPeople(vaultID: nil) == nil)
    }

    @Test func `a person listed by several filters is kept once`() async throws {
        let repository = try await signedIn()
        _ = try await repository.page(vaultID: "personal", filter: .all, page: 1)
        _ = try await repository.page(vaultID: "personal", filter: .favourites, page: 1)

        let kept = try #require(repository.keptPeople(vaultID: "personal"))

        #expect(kept.value.filter { $0.row.name == "Rachel Green" }.count == 1)
        #expect(kept.value.allSatisfy { $0.vaultID == "personal" })
        #expect(Set(kept.value.map(\.row.id)).count == kept.value.count)
    }

    @Test func `one vault's people, or every vault's, dated by the oldest list read`() async throws {
        let repository = try await signedIn()
        _ = try await repository.page(vaultID: "personal", filter: .all, page: 1)
        let first = harness.clock.now
        harness.clock.advance(by: 600)
        _ = try await repository.page(vaultID: "work", filter: .all, page: 1)
        let context = try #require(harness.offlineCopy.context)
        let before = try context.fetchCount(FetchDescriptor<CachedContact>())

        let work = try #require(repository.keptPeople(vaultID: "work"))
        let every = try #require(repository.keptPeople(vaultID: nil))

        #expect(work.value.count == 100)
        #expect(work.updatedAt == harness.clock.now)
        #expect(Set(every.value.map(\.vaultID)) == ["personal", "work"])
        #expect(every.updatedAt == first)
        #expect(repository.keptPeople(vaultID: "family") == nil)
        #expect(try context.fetchCount(FetchDescriptor<CachedContact>()) == before)
    }

    // MARK: A deleted contact (`specs/014-contact-edit`)

    @Test func `forgetting a contact removes their row only, the others keep their order`() async throws {
        let repository = try await signedIn()
        _ = try await repository.page(vaultID: "personal", filter: .all, page: 1)
        _ = try await repository.page(vaultID: "work", filter: .all, page: 1)
        let before = try #require(repository.cachedContacts(vaultID: "personal", filter: .all)).value.map(\.id)
        let gone = try #require(before.dropFirst().first)
        let workBefore = repository.cachedContacts(vaultID: "work", filter: .all)?.value.count

        repository.forget(contactID: gone, vaultID: "personal")

        let after = try #require(repository.cachedContacts(vaultID: "personal", filter: .all)).value.map(\.id)
        #expect(after == before.filter { $0 != gone })
        #expect(repository.cachedContacts(vaultID: "work", filter: .all)?.value.count == workBefore)
    }
}
