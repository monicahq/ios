// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// What the edit screen sends to the instance, what the copy keeps afterwards, and how refusals come
/// back. See `specs/014-contact-edit/contracts/monica-api.md`.
@MainActor
struct ContactPageRepositoryEditTests {
    private let harness = Harness()

    /// Signed in, Chandler and Ross on the pages, the design's people listed in `personal` and kept in
    /// the copy, as is the dashboard.
    private func signedIn() async throws -> ContactPageRepository {
        harness.monica.settings.vaults = FakeMonica.threeVaults
        harness.monica.settings.contactSheets = FakeMonica.sheetsOfTheDesign
        var dashboard = FakeMonica.personalDashboard
        dashboard.contacts += FakeMonica.peopleOfTheDesign.filter { ["chandlerbing", "rossgeller"].contains($0.id) }
            .map { var contact = $0; contact.isFavourite = true; return contact }
        harness.monica.settings.dashboards = ["personal": dashboard]
        try await harness.signIn()
        _ = try await harness.contactRepository.page(vaultID: "personal", filter: .all, page: 1)
        _ = try await harness.dashboardRepository.section(.favourites, vaultID: "personal")
        return harness.contactPageRepository
    }

    private func requests(_ method: String) -> [FakeMonica.Request] {
        harness.monica.requests.filter { $0.method == method }
    }

    private func sentBody(_ request: FakeMonica.Request?) throws -> NSDictionary {
        let request = try #require(request)
        return try #require(JSONSerialization.jsonObject(with: request.body) as? NSDictionary)
    }

    private func keptPeople() -> [String] {
        harness.contactRepository.cachedContacts(vaultID: "personal", filter: .all)?.value.map(\.id) ?? []
    }

    private func keptFavourites() -> [String] {
        guard case let .people(people) = harness.dashboardRepository.cachedSection(.favourites, vaultID: "personal")?.value.entries
        else { return [] }
        return people.map(\.id)
    }

    // MARK: Reading

    @Test func `the contact gives the edit screen its name's parts and template version`() async throws {
        let repository = try await signedIn()

        let content = try await repository.part(.contact, vaultID: "personal", contactID: "chandlerbing")

        guard case let .contact(summary) = content else {
            Issue.record("Expected the contact, got \(content)")
            return
        }
        #expect(summary.firstName == "Chandler")
        #expect(summary.lastName == "Bing")
        #expect(summary.middleName == nil)
        #expect(summary.structureVersionID == 41)
        #expect(summary.nameRepresentations?.count == 1)
        #expect(summary.nameRepresentations?.first?.isDisplay == true)
        #expect(summary.nameRepresentations?.first?.kind == .written)
    }

    @Test func `a copy written before the name's parts were kept still opens`() throws {
        let old = Data("""
        {"contact":{"_0":{"id":"c","name":"Old Copy","hasPhoto":false,"isFavourite":false,"isPartial":false,\
        "isArchived":false,"isMe":false}}}
        """.utf8)

        let content = try JSONDecoder().decode(ContactPartContent.self, from: old)

        guard case let .contact(summary) = content else {
            Issue.record("Expected the contact, got \(content)")
            return
        }
        #expect(summary.name == "Old Copy")
        #expect(summary.firstName == nil)
        #expect(summary.nameRepresentations == nil)
    }

    @Test func `an instance that gives no ways of writing the name leaves them unknown`() throws {
        let json = Data(#"{"data":{"id":"c","attributes":{"name":"Pam Beesly","first_name":"Pam"}}}"#.utf8)

        let summary = try JSONDecoder().decode(ApiDocument<ContactSummaryResource>.self, from: json).data.summary

        #expect(summary.firstName == "Pam")
        #expect(summary.nameRepresentations == nil)
    }

    // MARK: The name

    @Test func `saving the name sends only what changed, a part emptied as null`() async throws {
        let repository = try await signedIn()

        let summary = try await repository.saveName(
            ["last_name": "Bing-Geller", "nickname": "Chan", "middle_name": nil], vaultID: "personal", contactID: "chandlerbing"
        )

        #expect(requests("PUT").count == 1)
        #expect(requests("PUT").first?.url.path().hasSuffix("/api/v1/vaults/personal/contacts/chandlerbing/name") == true)
        #expect(try sentBody(requests("PUT").first) == ["last_name": "Bing-Geller", "nickname": "Chan", "middle_name": NSNull()])
        #expect(summary.name == "Chandler Bing-Geller")
        #expect(summary.nickname == "Chan")
    }

    @Test func `the copy keeps the new name`() async throws {
        let repository = try await signedIn()

        _ = try await repository.saveName(["first_name": "Chan"], vaultID: "personal", contactID: "chandlerbing")

        guard case let .contact(summary) = repository.cachedPart(.contact, vaultID: "personal", contactID: "chandlerbing")?.value else {
            Issue.record("Expected the contact in the copy")
            return
        }
        #expect(summary.name == "Chan Bing")
        #expect(summary.firstName == "Chan")
    }

    @Test func `a part refused comes back with its field's message`() async throws {
        let repository = try await signedIn()

        await #expect {
            try await repository.saveName(["prefix": String(repeating: "x", count: 51)], vaultID: "personal", contactID: "chandlerbing")
        } throws: { error in
            guard case let .invalid(refusal) = error as? ApiError else { return false }
            return refusal.fields["prefix"] == "The prefix field must not be greater than 50 characters."
        }
    }

    @Test func `offline, the name is not saved and the copy stays`() async throws {
        let repository = try await signedIn()
        _ = try await repository.part(.contact, vaultID: "personal", contactID: "chandlerbing")
        harness.monica.settings.failingContactRoutes = [.name]

        await #expect(throws: ApiError.failed(.unreachable)) {
            try await repository.saveName(["first_name": "Chan"], vaultID: "personal", contactID: "chandlerbing")
        }

        guard case let .contact(summary) = repository.cachedPart(.contact, vaultID: "personal", contactID: "chandlerbing")?.value else {
            Issue.record("Expected the contact in the copy")
            return
        }
        #expect(summary.name == "Chandler Bing")
    }

    @Test func `the name of a contact deleted meanwhile is not found`() async throws {
        let repository = try await signedIn()

        await #expect(throws: ApiError.notFound) {
            try await repository.saveName(["first_name": "Gunther"], vaultID: "personal", contactID: "gunther")
        }
    }

    // MARK: Deleting

    @Test func `deleting a contact asks the instance, then forgets them everywhere on the phone`() async throws {
        let repository = try await signedIn()
        _ = try await repository.part(.contact, vaultID: "personal", contactID: "chandlerbing")
        #expect(keptPeople().contains("chandlerbing"))
        #expect(keptFavourites().contains("chandlerbing"))
        let favouritesBefore = harness.dashboardRepository.cachedSection(.favourites, vaultID: "personal")?.value.count ?? 0

        try await repository.delete(vaultID: "personal", contactID: "chandlerbing")

        #expect(requests("DELETE").count == 1)
        #expect(requests("DELETE").first?.url.path().hasSuffix("/api/v1/vaults/personal/contacts/chandlerbing") == true)
        #expect(repository.cachedPart(.contact, vaultID: "personal", contactID: "chandlerbing") == nil)
        #expect(!keptPeople().contains("chandlerbing"))
        #expect(keptPeople().contains("rossgeller"))
        #expect(!keptFavourites().contains("chandlerbing"))
        #expect(harness.dashboardRepository.cachedSection(.favourites, vaultID: "personal")?.value.count == favouritesBefore - 1)
    }

    @Test func `the contact representing the person is refused, and nothing is forgotten`() async throws {
        let repository = try await signedIn()
        harness.monica.settings.contactSheets["rossgeller"]?.contact = FakeMonica.contactJSON(
            id: "rossgeller",
            name: "Ross Geller",
            isMe: true
        )

        await #expect {
            try await repository.delete(vaultID: "personal", contactID: "rossgeller")
        } throws: { error in
            guard case let .invalid(refusal) = error as? ApiError else { return false }
            return refusal.message.hasPrefix("This is the contact that represents you")
        }
        #expect(keptPeople().contains("rossgeller"))
    }

    @Test func `a contact already deleted counts as deleted`() async throws {
        let repository = try await signedIn()
        harness.monica.settings.contactSheets["chandlerbing"] = nil

        try await repository.delete(vaultID: "personal", contactID: "chandlerbing")

        #expect(!keptPeople().contains("chandlerbing"))
    }

    @Test func `offline, nothing is deleted nor forgotten`() async throws {
        let repository = try await signedIn()
        harness.monica.settings.failingContactRoutes = [.delete]

        await #expect(throws: ApiError.failed(.unreachable)) {
            try await repository.delete(vaultID: "personal", contactID: "chandlerbing")
        }
        #expect(keptPeople().contains("chandlerbing"))
    }

    @Test func `the people list no longer has them afterwards`() async throws {
        let repository = try await signedIn()

        try await repository.delete(vaultID: "personal", contactID: "chandlerbing")
        let page = try await harness.contactRepository.page(vaultID: "personal", filter: .all, page: 1)

        #expect(!page.rows.map(\.id).contains("chandlerbing"))
    }
}
