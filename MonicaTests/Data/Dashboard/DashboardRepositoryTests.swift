// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import SwiftData
import Testing

@MainActor
struct DashboardRepositoryTests {
    private let harness = Harness()

    private func signedIn(_ dashboard: FakeMonica.Dashboard = FakeMonica.personalDashboard) async throws -> DashboardRepository {
        harness.monica.settings.vaults = FakeMonica.threeVaults
        harness.monica.settings.dashboards = ["personal": dashboard]
        try await harness.signIn()
        return harness.dashboardRepository
    }

    /// The path and query of the last request for `route`.
    private func lastRequest(endingWith route: String) throws -> URLComponents {
        let request = try #require(harness.monica.requests.last { $0.url.path().hasSuffix(route) })
        return try #require(URLComponents(url: request.url, resolvingAgainstBaseURL: false))
    }

    private func query(_ components: URLComponents) -> [String: String] {
        Dictionary((components.queryItems ?? []).map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { $1 })
    }

    // MARK: Asking the instance

    @Test func `Timeline asks the three latest life events before today, and counts them all`() async throws {
        let repository = try await signedIn()

        let section = try await repository.section(.timeline, vaultID: "personal")

        let request = try lastRequest(endingWith: "/life-events")
        #expect(request.path.hasSuffix("/api/v1/vaults/personal/life-events"))
        #expect(query(request) == ["slice": "past", "per_page": "3"])
        #expect(section.count == 4)
        guard case let .timeline(events) = section.entries else {
            Issue.record("Expected life events, got \(section.entries)")
            return
        }
        #expect(events.map(\.name) == ["Trip to London", "Cooking class", "Coffee at Central Perk"])
        #expect(events.first?.participants == ["Phoebe Buffay", "Richard Burke"])
    }

    @Test func `Needs your attention asks the vault's reminder dates, as the web dashboard lists them`() async throws {
        let repository = try await signedIn()

        let section = try await repository.section(.attention, vaultID: "personal")

        #expect(try query(lastRequest(endingWith: "/reminder-occurrences")) == ["per_page": "3"])
        #expect(section.count == 3)
        guard case let .attention(dates) = section.entries else {
            Issue.record("Expected reminder dates, got \(section.entries)")
            return
        }
        #expect(dates.map(\.category) == [.overdue, .upcoming, .upcoming])
        #expect(dates.map(\.subject) == [
            .contact(id: "joey", name: "Joey Tribbiani"), .contact(id: "rachel", name: "Rachel Green"), .other(name: "Book club"),
        ])
        #expect(dates.last?.id == "r3@2026-12-08")
    }

    @Test func `Favourite people asks the favourites by name`() async throws {
        let repository = try await signedIn()

        let section = try await repository.section(.favourites, vaultID: "personal")

        #expect(try query(lastRequest(endingWith: "/contacts")) == ["filter": "favourites", "sort": "name", "per_page": "3"])
        #expect(section.count == 3)
        #expect(section.people.map(\.name) == ["Judy Geller", "Phoebe Buffay", "Rachel Green"])
        #expect(section.people.map(\.hasPhoto) == [false, true, false])
    }

    @Test func `Recently viewed asks five by last viewed, and keeps only people viewed`() async throws {
        let repository = try await signedIn()

        let section = try await repository.section(.recent, vaultID: "personal")

        #expect(try query(lastRequest(endingWith: "/contacts")) == ["sort": "last-viewed", "direction": "desc", "per_page": "5"])
        #expect(section.people.map(\.name) == ["Phoebe Buffay", "Nora Bing", "Judy Geller"])
        #expect(section.count == 3)
    }

    @Test func `an instance that cannot sort by last viewed refuses Recently viewed`() async throws {
        let repository = try await signedIn()
        harness.monica.settings.refusesLastViewed = true

        await #expect {
            try await repository.section(.recent, vaultID: "personal")
        } throws: { error in
            if case .invalid = error as? ApiError {
                true
            } else {
                false
            }
        }
    }

    @Test func `a vault id is written safely in the path`() async throws {
        let repository = try await signedIn()

        _ = try? await repository.section(.timeline, vaultID: "a b")

        #expect(harness.monica.requests.contains { $0.url.absoluteString.contains("/api/v1/vaults/a%20b/life-events") })
    }

    @Test(arguments: [
        (FakeMonica.Answer.failure(.notConnectedToInternet), ApiError.failed(.unreachable)),
        (.json(403, #"{"message":"No."}"#), .failed(.notAllowed)),
        (.json(500, "<html>"), .failed(.unexpectedAnswer)),
        (.json(200, #"{"data":"nope"}"#), .failed(.unexpectedAnswer)),
        (.json(404, #"{"message":"Not found."}"#), .notFound),
    ])
    func `a failure is reported as the error it stands for`(answer: FakeMonica.Answer, expected: ApiError) async throws {
        let repository = try await signedIn()
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/life-events") ? answer : nil
        }

        await #expect(throws: expected) {
            try await repository.section(.timeline, vaultID: "personal")
        }
    }

    // MARK: The offline copy

    @Test func `a section answered is kept, one row per vault and kind, replaced by the next answer`() async throws {
        let repository = try await signedIn()
        _ = try await repository.section(.timeline, vaultID: "personal")
        harness.clock.advance(by: 60)
        harness.monica.settings.dashboards["personal"]?.lifeEvents.removeFirst()

        _ = try await repository.section(.timeline, vaultID: "personal")

        let context = try #require(harness.offlineCopy.context)
        let rows = try context.fetch(FetchDescriptor<CachedDashboardSection>())
        #expect(rows.count == 1)
        let row = try #require(rows.first)
        #expect(row.vaultID == "personal")
        #expect(row.kind == "timeline")
        #expect(row.count == 3)
        #expect(row.syncState == .synced)
        #expect(row.serverID == nil)
        #expect(row.syncedAt == harness.clock.now)
        let cached = try #require(repository.cachedSection(.timeline, vaultID: "personal"))
        #expect(cached.value.count == 3)
        #expect(cached.updatedAt == harness.clock.now)
    }

    @Test func `a section that fails leaves its copy as it was`() async throws {
        let repository = try await signedIn()
        let kept = try await repository.section(.favourites, vaultID: "personal")
        let keptAt = harness.clock.now
        harness.clock.advance(by: 60)
        harness.monica.settings.unreachable = true

        _ = try? await repository.section(.favourites, vaultID: "personal")

        #expect(repository.cachedSection(.favourites, vaultID: "personal") == Cached(value: kept, updatedAt: keptAt))
    }

    @Test func `the copy keeps whether a person has a photo, never where it is`() async throws {
        let repository = try await signedIn()
        _ = try await repository.section(.favourites, vaultID: "personal")

        let row = try #require(try harness.offlineCopy.context?.fetch(FetchDescriptor<CachedDashboardSection>()).first)
        let json = try #require(String(data: row.entries, encoding: .utf8))

        #expect(json.contains("hasPhoto"))
        #expect(!json.contains("avatar"))
        #expect(!json.contains("http"))
    }

    @Test func `a copy that cannot be read counts as none`() async throws {
        let repository = try await signedIn()
        _ = try await repository.section(.recent, vaultID: "personal")
        let row = try #require(try harness.offlineCopy.context?.fetch(FetchDescriptor<CachedDashboardSection>()).first)

        row.entries = Data(#"{"somethingNew":{}}"#.utf8)

        #expect(repository.cachedSection(.recent, vaultID: "personal") == nil)
    }

    @Test func `forgetting a vault deletes its sections only`() async throws {
        let repository = try await signedIn()
        harness.monica.settings.dashboards["family"] = FakeMonica.personalDashboard
        _ = try await repository.section(.timeline, vaultID: "personal")
        _ = try await repository.section(.favourites, vaultID: "personal")
        _ = try await repository.section(.timeline, vaultID: "family")

        repository.forget(vaultID: "personal")

        #expect(repository.cachedSection(.timeline, vaultID: "personal") == nil)
        #expect(repository.cachedSection(.favourites, vaultID: "personal") == nil)
        #expect(repository.cachedSection(.timeline, vaultID: "family") != nil)
    }

    @Test func `without a copy open, nothing is kept and nothing is read`() async throws {
        let repository = try await signedIn()
        harness.offlineCopy.erase()

        _ = try await repository.section(.timeline, vaultID: "personal")

        #expect(repository.cachedSection(.timeline, vaultID: "personal") == nil)
    }
}

private extension DashboardSection {
    var people: [PersonEntry] {
        if case let .people(people) = entries {
            people
        } else {
            []
        }
    }
}
