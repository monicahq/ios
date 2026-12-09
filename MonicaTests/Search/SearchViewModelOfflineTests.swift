// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// The Search screen offline, when the search engine is down, and across every vault.
@MainActor
struct SearchViewModelOfflineTests {
    private let harness = Harness()

    // MARK: Offline

    /// People of `work` kept on the phone, as the People screen keeps them.
    private func keepPeople(of vaultID: String) async throws {
        _ = try await harness.contactRepository.page(vaultID: vaultID, filter: .all, page: 1)
    }

    @Test func `offline, the people kept on the phone are searched, with the copy's date`() async throws {
        let viewModel = try await harness.signedInToSearch()
        try await keepPeople(of: "work")
        let keptAt = harness.clock.now
        harness.clock.advance(by: 3600)
        harness.monica.settings.unreachable = true

        await viewModel.search("dwight")

        #expect(viewModel.state.phase == .offline(
            people: [PersonFound(
                id: "dwight",
                name: "Dwight Schrute",
                vaultID: "work",
                vaultName: "Work",
                isArchived: false,
                matched: nil
            )],
            since: keptAt
        ))
    }

    @Test func `offline, the second line kept is searched too`() async throws {
        let viewModel = try await harness.signedInToSearch()
        try await keepPeople(of: "work")
        harness.monica.settings.unreachable = true

        await viewModel.search("schrutefarms")

        #expect(viewModel.names == ["Dwight Schrute"])
    }

    @Test func `offline with nobody matching, the copy's date still shows`() async throws {
        let viewModel = try await harness.signedInToSearch()
        try await keepPeople(of: "work")
        harness.monica.settings.unreachable = true

        await viewModel.search("Employer")

        #expect(viewModel.state.phase == .offline(people: [], since: harness.clock.now))
    }

    @Test func `offline with nothing kept, searching needs a connection and the text stays`() async throws {
        let viewModel = try await harness.signedInToSearch()
        harness.monica.settings.unreachable = true

        await viewModel.search("dwight")

        #expect(viewModel.state.phase == .needsConnection)
        #expect(viewModel.state.query == "dwight")
    }

    @Test func `a timeout is offline too`() async throws {
        let viewModel = try await harness.signedInToSearch()
        try await keepPeople(of: "work")
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/search") ? .failure(.timedOut) : nil
        }

        await viewModel.search("dwight")

        #expect(viewModel.names == ["Dwight Schrute"])
        if case .offline = viewModel.state.phase {} else {
            Issue.record("A timeout must search the copy")
        }
    }

    @Test func `back online, Try Again replaces the offline results`() async throws {
        let viewModel = try await harness.signedInToSearch()
        try await keepPeople(of: "work")
        harness.monica.settings.unreachable = true
        // Creed's hobby is not kept on the phone, only his name.
        await viewModel.search("mung")
        #expect(viewModel.state.phase == .offline(people: [], since: harness.clock.now))

        harness.monica.settings.unreachable = false
        viewModel.tryAgain()
        await viewModel.searchFinished()

        #expect(viewModel.names == ["Creed Bratton"])
        #expect(viewModel.state.people.first?.matched != nil)
    }

    @Test func `the search engine down says search is unavailable, never the copy`() async throws {
        let viewModel = try await harness.signedInToSearch()
        try await keepPeople(of: "work")
        harness.monica.settings.searchUnavailable = true

        await viewModel.search("dwight")

        #expect(viewModel.state.phase == .unavailable)
    }

    @Test func `an instance refusing never shows the copy`() async throws {
        let viewModel = try await harness.signedInToSearch()
        try await keepPeople(of: "work")
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/search") ? .json(500, "Oops") : nil
        }

        await viewModel.search("dwight")

        #expect(viewModel.state.phase == .failed(.unexpectedAnswer))
    }

    // MARK: Every vault

    @Test func `every vault searches the account at once, each person with their vault`() async throws {
        let viewModel = try await harness.signedInToSearch()
        await viewModel.search("pam")
        #expect(viewModel.state.phase == .nothing)

        viewModel.select(.account)
        await viewModel.searchFinished()

        #expect(viewModel.state.scope == .account)
        #expect(viewModel.state.people.map(\.vaultName) == ["Family"])
        #expect(harness.searchesAsked == ["pam vault 1", "pam account 1"])
    }

    @Test func `choosing the scope already chosen asks nothing`() async throws {
        let viewModel = try await harness.signedInToSearch()
        await viewModel.search("pam")

        viewModel.select(.vault)
        await viewModel.searchFinished()

        #expect(harness.searchesAsked == ["pam vault 1"])
    }

    @Test func `choosing a scope with nothing typed asks nothing`() async throws {
        let viewModel = try await harness.signedInToSearch()

        viewModel.select(.account)
        await viewModel.searchFinished()

        #expect(viewModel.state.phase == .idle)
        #expect(harness.searchesAsked.isEmpty)
    }

    @Test func `offline, every vault searches the people kept of every vault`() async throws {
        let viewModel = try await harness.signedInToSearch()
        try await keepPeople(of: "work")
        try await keepPeople(of: "family")
        harness.monica.settings.unreachable = true
        viewModel.select(.account)

        await viewModel.search("pam")

        #expect(viewModel.state.people.map(\.vaultName) == ["Family"])
    }
}
