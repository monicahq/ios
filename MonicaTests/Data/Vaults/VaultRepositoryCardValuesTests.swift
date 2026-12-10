// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// What Monica PR #8062 added to vaults: the web order, when each was opened, its faces and its dates.
@MainActor
struct VaultRepositoryCardValuesTests {
    private let harness = Harness()

    private func signedIn(with vaults: [FakeMonica.Vault] = []) async throws -> VaultRepository {
        harness.monica.settings.vaults = vaults
        try await harness.signIn()
        return harness.vaultRepository
    }

    private func numbered(_ count: Int) -> [FakeMonica.Vault] {
        (1 ... count).map { FakeMonica.Vault(id: "v\($0)", name: "Vault \($0)", isDefault: $0 == 1) }
    }

    private var listRequests: [FakeMonica.Request] {
        harness.monica.requests.filter { $0.method == "GET" && $0.url.path().hasSuffix("/api/v1/vaults") }
    }

    @Test func `asks for the web order on every page`() async throws {
        let repository = try await signedIn(with: numbered(150))

        _ = try await repository.vaults()

        #expect(listRequests.count == 2)
        for request in listRequests {
            let query = URLComponents(url: request.url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            #expect(query.contains(URLQueryItem(name: "sort", value: "recent")))
        }
    }

    @Test func `lists the vaults last opened first, as the web does`() async throws {
        let repository = try await signedIn(with: [
            FakeMonica.Vault(id: "never", name: "Never opened"),
            FakeMonica.Vault(id: "old", name: "Opened long ago", lastVisitedAt: 1_700_000_000),
            FakeMonica.Vault(id: "recent", name: "Opened today", lastVisitedAt: 1_799_990_000, upcomingReminderCount: 2),
        ])

        let vaults = try await repository.vaults()

        #expect(vaults.map(\.id) == ["recent", "old", "never"])
        #expect(vaults[0].lastVisitedAt == Date(timeIntervalSince1970: 1_799_990_000))
        #expect(vaults[0].upcomingReminderCount == 2)
        #expect(vaults[2].lastVisitedAt == nil)
        #expect(vaults.map(\.faces) == [[], [], []])
    }

    @Test func `an older instance keeps its own order and says nothing of the card values`() async throws {
        harness.monica.settings.sendsCardValues = false
        let repository = try await signedIn(with: [
            FakeMonica.Vault(id: "never", name: "Never opened"),
            FakeMonica.Vault(id: "recent", name: "Opened today", lastVisitedAt: 1_799_990_000),
        ])

        let vaults = try await repository.vaults()

        #expect(vaults.map(\.id) == ["never", "recent"])
        #expect(vaults.allSatisfy { $0.faces == nil && $0.lastVisitedAt == nil && $0.upcomingReminderCount == nil })
    }

    @Test func `the copy keeps when each vault was opened, its faces without photos, and its dates`() async throws {
        let repository = try await signedIn(with: [
            FakeMonica.Vault(id: "work", name: "Work", contactCount: 6, lastVisitedAt: 1_799_990_000, faces: [
                FakeMonica.Face(id: "pam", name: "Pam Beesly", photo: Data([1, 2, 3])),
                FakeMonica.Face(id: "dwight", name: "Dwight Schrute"),
            ], upcomingReminderCount: 2),
            FakeMonica.Vault(id: "home", name: "Home"),
        ])

        let vaults = try await repository.vaults()

        #expect(vaults[0].faces?.first?.avatarURL != nil)
        let cached = try #require(repository.cachedVaults()).value
        #expect(cached.map(\.id) == ["work", "home"])
        #expect(cached[0].lastVisitedAt == Date(timeIntervalSince1970: 1_799_990_000))
        #expect(cached[0].upcomingReminderCount == 2)
        #expect(cached[0].faces == [Face(id: "pam", name: "Pam Beesly"), Face(id: "dwight", name: "Dwight Schrute")])
        #expect(cached[1].lastVisitedAt == nil)
        #expect(cached[1].faces == [])
        #expect(cached[1].upcomingReminderCount == 0)
    }

    @Test func `one vault read keeps its details too`() async throws {
        let repository = try await signedIn(with: [
            FakeMonica.Vault(
                id: "work",
                name: "Work",
                lastVisitedAt: 1_799_990_000,
                faces: [FakeMonica.Face(id: "pam", name: "Pam Beesly")],
                upcomingReminderCount: 3
            ),
        ])

        _ = try await repository.vault(id: "work")

        let cached = try #require(repository.cachedVault(id: "work")).value
        #expect(cached.faces == [Face(id: "pam", name: "Pam Beesly")])
        #expect(cached.upcomingReminderCount == 3)
        #expect(cached.lastVisitedAt == Date(timeIntervalSince1970: 1_799_990_000))
    }

    @Test func `an older instance's answer keeps no details`() async throws {
        harness.monica.settings.sendsCardValues = false
        let repository = try await signedIn(with: [FakeMonica.Vault(id: "work", name: "Work", lastVisitedAt: 1_799_990_000)])

        _ = try await repository.vaults()

        let cached = try #require(repository.cachedVaults()).value
        #expect(cached[0].faces == nil)
        #expect(cached[0].lastVisitedAt == nil)
        #expect(cached[0].upcomingReminderCount == nil)
    }
}
