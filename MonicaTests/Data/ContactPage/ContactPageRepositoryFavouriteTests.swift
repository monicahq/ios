// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// Marking a contact as a favourite: what is sent, what the copy keeps, and how the instance's
/// refusals come back. See `specs/012-contact-favorite/contracts/monica-api.md`.
@MainActor
struct ContactPageRepositoryFavouriteTests {
    private let harness = Harness()

    private func signedIn() async throws -> ContactPageRepository {
        harness.monica.settings.vaults = FakeMonica.threeVaults
        harness.monica.settings.contactSheets = FakeMonica.sheetsOfTheDesign
        try await harness.signIn()
        return harness.contactPageRepository
    }

    private var puts: [FakeMonica.Request] {
        harness.monica.requests.filter { $0.method == "PUT" }
    }

    private func sentBody(_ request: FakeMonica.Request?) throws -> [String: AnyHashable] {
        let request = try #require(request)
        return try #require(JSONSerialization.jsonObject(with: request.body) as? [String: AnyHashable])
    }

    // MARK: Asking the instance

    @Test func `marking a favourite states the state wanted`() async throws {
        let repository = try await signedIn()

        let summary = try await repository.setFavourite(true, vaultID: "personal", contactID: "rossgeller")

        #expect(puts.count == 1)
        #expect(puts.first?.url.path().hasSuffix("/api/v1/vaults/personal/contacts/rossgeller/favourite") == true)
        #expect(try sentBody(puts.first) == ["favourite": true])
        #expect(summary.isFavourite)
        #expect(summary.name == "Ross Geller")
    }

    @Test func `taking the mark off sends false`() async throws {
        let repository = try await signedIn()

        let summary = try await repository.setFavourite(false, vaultID: "personal", contactID: "chandlerbing")

        #expect(try sentBody(puts.first) == ["favourite": false])
        #expect(!summary.isFavourite)
    }

    @Test func `the contact reads the change afterwards`() async throws {
        let repository = try await signedIn()

        _ = try await repository.setFavourite(true, vaultID: "personal", contactID: "rossgeller")
        let content = try await repository.part(.contact, vaultID: "personal", contactID: "rossgeller")

        guard case let .contact(summary) = content else {
            Issue.record("Expected the contact, got \(content)")
            return
        }
        #expect(summary.isFavourite)
    }

    @Test func `ids are percent encoded`() async throws {
        let repository = try await signedIn()

        _ = try? await repository.setFavourite(true, vaultID: "personal", contactID: "ross geller")

        #expect(puts.first?.url.absoluteString.hasSuffix("/contacts/ross%20geller/favourite") == true)
    }

    // MARK: The offline copy

    @Test func `the copy keeps the instance's answer`() async throws {
        let repository = try await signedIn()

        _ = try await repository.setFavourite(true, vaultID: "personal", contactID: "rossgeller")

        let cached = try #require(repository.cachedPart(.contact, vaultID: "personal", contactID: "rossgeller"))
        guard case let .contact(summary) = cached.value else {
            Issue.record("Expected the contact, got \(cached.value)")
            return
        }
        #expect(summary.isFavourite)
        #expect(cached.updatedAt == harness.clock.now)
    }

    @Test func `a failed change leaves the copy as it was`() async throws {
        let repository = try await signedIn()
        _ = try await repository.part(.contact, vaultID: "personal", contactID: "rossgeller")
        harness.monica.settings.failingContactRoutes = [.favourite]

        await #expect(throws: ApiError.failed(.unreachable)) {
            try await repository.setFavourite(true, vaultID: "personal", contactID: "rossgeller")
        }

        let cached = try #require(repository.cachedPart(.contact, vaultID: "personal", contactID: "rossgeller"))
        guard case let .contact(summary) = cached.value else {
            Issue.record("Expected the contact, got \(cached.value)")
            return
        }
        #expect(!summary.isFavourite)
    }

    // MARK: Refusals

    @Test func `an unknown contact is not found`() async throws {
        let repository = try await signedIn()

        await #expect(throws: ApiError.notFound) {
            try await repository.setFavourite(true, vaultID: "personal", contactID: "nobody")
        }
    }

    @Test func `a refused change is neither found missing nor a success`() async throws {
        let repository = try await signedIn()
        harness.monica.settings.override = { request in
            request.method == "PUT" ? .json(422, #"{"message":"No.","errors":{"favourite":["No."]}}"#) : nil
        }

        do {
            _ = try await repository.setFavourite(true, vaultID: "personal", contactID: "rossgeller")
            Issue.record("Expected a refusal")
        } catch {
            #expect(error != .notFound)
        }
    }

    // MARK: The fake instance

    @Test func `the fake refuses a body without a boolean`() async throws {
        _ = try await signedIn()

        let response = try await harness.sessionManager.authorized(
            "PUT", "/api/v1/vaults/personal/contacts/rossgeller/favourite", json: Data(#"{"favourite":1}"#.utf8)
        )

        #expect(response.status == 422)
    }

    @Test func `the fake's list follows the change`() async throws {
        harness.monica.settings.dashboards = ["personal": FakeMonica.Dashboard(contacts: FakeMonica.peopleOfTheDesign)]
        let repository = try await signedIn()

        _ = try await repository.setFavourite(true, vaultID: "personal", contactID: "rossgeller")
        let favourites = try await harness.contactRepository.page(vaultID: "personal", filter: .favourites, page: 1)

        #expect(favourites.rows.contains { $0.id == "rossgeller" })
    }
}
