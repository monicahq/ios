// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import SwiftData
import Testing

@MainActor
struct SearchRepositoryTests {
    private let harness = Harness()

    /// Signed in to the three vaults of the fake: Dwight (employer Schrute Farms) and 30 people
    /// named "Farmer …" in `work`, Pam in `family`.
    private func signedIn() async throws -> SearchRepository {
        harness.monica.settings.vaults = FakeMonica.threeVaults
        harness.monica.settings.dashboards = FakeMonica.searchDashboards
        try await harness.signIn()
        return harness.searchRepository
    }

    private func lastQuery() throws -> [String: String] {
        let request = try #require(harness.monica.requests.last { $0.url.path().hasSuffix("/search") })
        let components = try #require(URLComponents(url: request.url, resolvingAgainstBaseURL: false))
        return Dictionary((components.queryItems ?? []).map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { $1 })
    }

    @Test func `asks the people group of the vault's search, 25 a page`() async throws {
        let repository = try await signedIn()

        let page = try await repository.people(vaultID: "work", query: "  schrute farms ", scope: .vault, page: 1)

        let request = try #require(harness.monica.requests.last)
        #expect(request.url.path().hasSuffix("/api/v1/vaults/work/search"))
        #expect(try lastQuery() == ["query": "schrute farms", "scope": "vault", "group": "people", "page": "1", "per_page": "25"])
        #expect(page.people.map(\.name) == ["Dwight Schrute"])
        #expect(page.people.first?.matched == Match(label: "Employer", excerpt: "Schrute Farms"))
    }

    @Test func `the total and the next page drive paging`() async throws {
        let repository = try await signedIn()

        let first = try await repository.people(vaultID: "work", query: "farmer", scope: .vault, page: 1)
        let second = try await repository.people(vaultID: "work", query: "farmer", scope: .vault, page: 2)

        #expect(first.people.count == 25)
        #expect(first.total == 30)
        #expect(first.nextPage == 2)
        #expect(second.people.count == 5)
        #expect(second.nextPage == nil)
        #expect(try lastQuery()["page"] == "2")
    }

    @Test func `a plus and an odd vault id are sent encoded`() async throws {
        let repository = try await signedIn()
        harness.monica.settings.override = { _ in .json(200, #"{"data":[]}"#) }

        _ = try await repository.people(vaultID: "a b", query: "c++", scope: .vault, page: 1)

        let request = try #require(harness.monica.requests.last)
        #expect(request.url.absoluteString.contains("/vaults/a%20b/search"))
        #expect(request.url.absoluteString.contains("query=c%2B%2B"))
    }

    @Test func `every vault is searched with the account scope`() async throws {
        let repository = try await signedIn()

        let page = try await repository.people(vaultID: "work", query: "pam", scope: .account, page: 1)

        #expect(try lastQuery()["scope"] == "account")
        #expect(page.people.map(\.vaultName) == ["Family"])
    }

    @Test(arguments: [
        (403, ApiError.failed(.notAllowed)),
        (404, ApiError.notFound),
        (429, ApiError.failed(.tooManyAttempts)),
        (503, ApiError.failed(.unavailable)),
    ])
    func `an answer other than success is told apart`(status: Int, error: ApiError) async throws {
        let repository = try await signedIn()
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/search") ? .json(status, #"{"message":"No."}"#) : nil
        }

        await #expect(throws: error) { try await repository.people(vaultID: "work", query: "dwight", scope: .vault, page: 1) }
    }

    @Test func `a text too short is refused by the instance`() async throws {
        let repository = try await signedIn()

        await #expect {
            try await repository.people(vaultID: "work", query: "d", scope: .vault, page: 1)
        } throws: { error in
            if case .invalid = error as? ApiError {
                true
            } else {
                false
            }
        }
    }

    @Test func `the search engine being down is the instance unable to answer`() async throws {
        let repository = try await signedIn()
        harness.monica.settings.searchUnavailable = true

        await #expect(throws: ApiError.failed(.unavailable)) {
            try await repository.people(vaultID: "work", query: "dwight", scope: .vault, page: 1)
        }
    }

    @Test func `no network is the instance unreachable`() async throws {
        let repository = try await signedIn()
        harness.monica.settings.unreachable = true

        await #expect(throws: ApiError.failed(.unreachable)) {
            try await repository.people(vaultID: "work", query: "dwight", scope: .vault, page: 1)
        }
    }

    @Test func `nothing found is kept on the phone`() async throws {
        let repository = try await signedIn()

        _ = try await repository.people(vaultID: "work", query: "farmer", scope: .vault, page: 1)

        let context = try #require(harness.offlineCopy.context)
        #expect(try context.fetchCount(FetchDescriptor<CachedContact>()) == 0)
    }
}
