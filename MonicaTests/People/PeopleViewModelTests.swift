// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// The People list of a vault: loading, pages, failures and faces. Search, filters and the offline
/// copy are in `PeopleViewModelSearchTests`.
@MainActor
struct PeopleViewModelTests {
    private let harness = Harness()

    // MARK: The list

    @Test func `starts loading, on Everybody, without a search`() async throws {
        let state = try await harness.signedInToPeople().state

        #expect(state.list == .loading)
        #expect(state.filter == .all)
        #expect(state.query.isEmpty)
    }

    @Test func `shows the vault from the copy and the first people, grouped by letter`() async throws {
        let viewModel = try await harness.signedInToPeople()

        await viewModel.load()

        let state = viewModel.state
        #expect(state.vault.vault?.name == "Personal")
        #expect(state.vaults.map(\.id) == ["personal", "family", "work"])
        #expect(state.rows.count == 22)
        #expect(state.staleSince == nil)
        #expect(state.groups.map(\.letter) == ["B", "C", "E", "F", "G", "H", "J", "M", "N", "P", "R", "S", "U"])
        #expect(state.groups.first { $0.letter == "C" }?.rows.map(\.name) == ["Carol Willick", "Chandler Bing"])
        #expect(state.letters == state.groups.map(\.letter))
        #expect(state.empty == nil)
        #expect(!state.hasMore)
    }

    @Test func `the person's own contact and the favourites are marked`() async throws {
        let viewModel = try await harness.signedInToPeople()

        await viewModel.load()

        let rows = viewModel.state.rows
        #expect(rows.filter(\.isMe).map(\.name) == ["Regis Freyd"])
        #expect(rows.filter(\.isFavourite).map(\.name) == ["Judy Geller", "Phoebe Buffay", "Rachel Green"])
    }

    @Test func `a vault holding nobody says so`() async throws {
        let viewModel = try await harness.signedInToPeople(id: "family")

        await viewModel.load()

        #expect(viewModel.state.list == .loaded(rows: [], total: 0, staleSince: nil))
        #expect(viewModel.state.empty == .nobody)
    }

    @Test func `the next hundred load when asked, once`() async throws {
        let viewModel = try await harness.signedInToPeople(id: "work")
        await viewModel.load()
        #expect(viewModel.state.rows.count == 100)
        #expect(viewModel.state.hasMore)

        async let first: Void = viewModel.loadMore()
        async let second: Void = viewModel.loadMore()
        _ = await (first, second)

        #expect(viewModel.state.rows.count == 150)
        #expect(Set(viewModel.state.rows.map(\.id)).count == 150)
        #expect(!viewModel.state.hasMore)
        #expect(!viewModel.state.isLoadingMore)
        let pages = harness.monica.requests.filter { $0.url.path().hasSuffix("/contacts") && $0.url.query()?.contains("page=2") == true }
        #expect(pages.count == 1)
    }

    @Test func `nothing more is asked once everybody is loaded`() async throws {
        let viewModel = try await harness.signedInToPeople()
        await viewModel.load()
        let asked = harness.monica.requests.count

        await viewModel.loadMore()

        #expect(harness.monica.requests.count == asked)
    }

    @Test func `a failing later page keeps the people shown, and can be asked again`() async throws {
        let viewModel = try await harness.signedInToPeople(id: "work")
        await viewModel.load()
        harness.monica.settings.unreachable = true

        await viewModel.loadMore()

        #expect(viewModel.state.rows.count == 100)
        #expect(viewModel.state.pageFailed == .unreachable)
        #expect(!viewModel.state.hasMore)

        harness.monica.settings.unreachable = false
        await viewModel.retryPage()

        #expect(viewModel.state.pageFailed == nil)
        #expect(viewModel.state.rows.count == 150)
    }

    @Test func `with no copy, a failure says why, and trying again loads the people`() async throws {
        let viewModel = try await harness.signedInToPeople()
        harness.monica.settings.unreachable = true

        await viewModel.load()
        #expect(viewModel.state.list == .failed(.unreachable))

        harness.monica.settings.unreachable = false
        await viewModel.tryAgain()

        #expect(viewModel.state.rows.count == 22)
    }

    @Test func `a vault deleted meanwhile is not found`() async throws {
        let viewModel = try await harness.signedInToPeople(id: "work")
        harness.monica.settings.goneVaultIDs = ["work"]

        await viewModel.load()

        #expect(viewModel.state.vault == .notFound)
    }

    @Test func `an answer the app cannot read is an unexpected answer`() async throws {
        let viewModel = try await harness.signedInToPeople()
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/contacts") ? .json(422, #"{"message":"Bad.","errors":{"sort":["Bad."]}}"#) : nil
        }

        await viewModel.load()

        #expect(viewModel.state.list == .failed(.unexpectedAnswer))
    }

    @Test func `a session ending changes nothing: the root view leaves`() async throws {
        let viewModel = try await harness.signedInToPeople()
        await harness.sessionManager.logOut()

        await viewModel.load()

        #expect(viewModel.state.list == .loading)
    }

    // MARK: Faces

    @Test func `a face points at its photo only in the instance's answer, and its photo loads once`() async throws {
        var people = FakeMonica.peopleOfTheDesign
        people[0].photo = Data("ben".utf8)
        harness.monica.settings.vaults = FakeMonica.threeVaults
        harness.monica.settings.dashboards = ["personal": FakeMonica.Dashboard(contacts: people)]
        try await harness.signIn()
        _ = try await harness.vaultRepository.vaults()
        let viewModel = harness.people(id: "personal")
        await viewModel.load()
        let ben = try #require(viewModel.state.rows.first)
        let address = try #require(viewModel.state.face(of: ben).avatarURL)

        await viewModel.loadAvatar(for: ben)
        await viewModel.loadAvatar(for: ben)

        #expect(viewModel.state.avatars[address] == Data("ben".utf8))
        #expect(harness.monica.requests.filter { $0.url.path().hasSuffix("/avatar") }.count == 1)
        #expect(viewModel.state.face(of: viewModel.state.rows[1]).avatarURL == nil)
    }
}
