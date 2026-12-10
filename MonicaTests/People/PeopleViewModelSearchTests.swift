// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// The People list's search, filters and offline copy.
@MainActor
struct PeopleViewModelSearchTests {
    private let harness = Harness()

    // MARK: Search

    @Test func `a search asks the instance once typing stops, and shows what it finds`() async throws {
        let viewModel = try await harness.signedInToPeople()
        await viewModel.load()

        viewModel.setQuery("ross")
        #expect(viewModel.state.query == "ross")
        await viewModel.searchFinished()

        #expect(viewModel.names == ["Ross Geller"])
        #expect(viewModel.state.empty == nil)
    }

    @Test func `the nickname is searched too`() async throws {
        let viewModel = try await harness.signedInToPeople()
        await viewModel.load()

        viewModel.setQuery("Chan")
        await viewModel.searchFinished()

        #expect(viewModel.names == ["Chandler Bing"])
    }

    @Test func `a search finding nobody says no results`() async throws {
        let viewModel = try await harness.signedInToPeople()
        await viewModel.load()

        viewModel.setQuery("zzzz")
        await viewModel.searchFinished()

        #expect(viewModel.state.empty == .noResults)
    }

    @Test func `clearing the search shows everybody again`() async throws {
        let viewModel = try await harness.signedInToPeople()
        await viewModel.load()
        viewModel.setQuery("ross")
        await viewModel.searchFinished()

        viewModel.setQuery("")
        await viewModel.searchFinished()

        #expect(viewModel.state.rows.count == 22)
    }

    @Test func `a new keystroke cancels the search waiting to be sent`() async throws {
        let viewModel = try await harness.signedInToPeople()
        await viewModel.load()

        viewModel.setQuery("r")
        viewModel.setQuery("ro")
        viewModel.setQuery("ross")
        await viewModel.searchFinished()

        let searches = harness.monica.requests.compactMap { request -> String? in
            URLComponents(url: request.url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "query" }?.value
        }
        #expect(searches == ["ross"])
        #expect(viewModel.names == ["Ross Geller"])
    }

    @Test func `the people shown stay while a search is on its way`() async throws {
        let viewModel = try await harness.signedInToPeople()
        await viewModel.load()

        viewModel.setQuery("ross")

        #expect(viewModel.state.rows.count == 22)
        await viewModel.searchFinished()
        #expect(viewModel.state.rows.count == 1)
    }

    @Test func `pages follow the search`() async throws {
        let viewModel = try await harness.signedInToPeople(id: "work")
        await viewModel.load()
        viewModel.setQuery("Person")
        await viewModel.searchFinished()
        #expect(viewModel.state.rows.count == 100)

        await viewModel.loadMore()

        #expect(viewModel.state.rows.count == 150)
        let last = try #require(harness.monica.requests.last)
        #expect(last.url.query()?.contains("query=Person") == true)
        #expect(last.url.query()?.contains("page=2") == true)
    }

    // MARK: Filters

    @Test func `each filter shows its people, within the search`() async throws {
        let viewModel = try await harness.signedInToPeople()
        await viewModel.load()

        await viewModel.select(.favourites)
        #expect(viewModel.state.filter == .favourites)
        #expect(viewModel.names == ["Judy Geller", "Phoebe Buffay", "Rachel Green"])

        await viewModel.select(.partial)
        #expect(viewModel.names == ["Charles Bing", "Estelle Leonard", "Mr. Heckles"])

        viewModel.setQuery("heck")
        await viewModel.searchFinished()
        #expect(viewModel.names == ["Mr. Heckles"])

        await viewModel.select(.all)
        #expect(viewModel.state.empty == .noResults)
    }

    @Test func `choosing the filter already shown asks nothing`() async throws {
        let viewModel = try await harness.signedInToPeople()
        await viewModel.load()
        let asked = harness.monica.requests.count

        await viewModel.select(.all)

        #expect(harness.monica.requests.count == asked)
    }

    @Test func `a filter holding nobody says so`() async throws {
        let viewModel = try await harness.signedInToPeople(id: "work")
        await viewModel.load()

        await viewModel.select(.favourites)

        #expect(viewModel.state.empty == .nobody)
    }

    @Test func `an answer for a filter no longer chosen is dropped`() async throws {
        let viewModel = try await harness.signedInToPeople()
        await viewModel.load()
        harness.slowly(filter: "favourites", answering: "Too Late")

        async let favourites: Void = viewModel.select(.favourites)
        try await Task.sleep(for: .milliseconds(50))
        await viewModel.select(.partial)
        await favourites

        #expect(viewModel.state.filter == .partial)
        #expect(viewModel.names == ["Charles Bing", "Estelle Leonard", "Mr. Heckles"])
    }

    // MARK: Offline

    @Test func `the copy shows at once, then the instance's answer replaces it`() async throws {
        let first = try await harness.signedInToPeople()
        await first.load()
        let next = harness.people(id: "personal")
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/contacts") ? .delayed(0.3, .json(200, #"{"data":[],"meta":{"page":1,"total":0}}"#)) : nil
        }

        async let loading: Void = next.load()
        try await Task.sleep(for: .milliseconds(100))
        #expect(next.state.rows.count == 22)
        #expect(next.state.staleSince == nil)
        await loading

        #expect(next.state.rows.isEmpty)
    }

    @Test func `offline, the copy stays, said not up to date since it was answered`() async throws {
        let first = try await harness.signedInToPeople()
        await first.load()
        let answeredAt = harness.clock.now
        harness.clock.advance(by: 3600)
        harness.monica.settings.unreachable = true

        let offline = harness.people(id: "personal")
        await offline.load()

        #expect(offline.state.rows.count == 22)
        #expect(offline.state.staleSince == answeredAt)
        #expect(!offline.state.hasMore)
        #expect(offline.state.face(of: offline.state.rows[0]).avatarURL == nil)
    }

    @Test func `offline, a search narrows the copy on the phone`() async throws {
        let viewModel = try await harness.signedInToPeople()
        await viewModel.load()
        harness.monica.settings.unreachable = true

        viewModel.setQuery("ROSS")
        await viewModel.searchFinished()

        #expect(viewModel.names == ["Ross Geller"])
        #expect(viewModel.state.staleSince != nil)

        viewModel.setQuery("zz")
        await viewModel.searchFinished()
        #expect(viewModel.state.empty == .noResults)
    }

    @Test func `offline, each filter shows its own copy`() async throws {
        let viewModel = try await harness.signedInToPeople()
        await viewModel.load()
        await viewModel.select(.favourites)
        await viewModel.select(.all)
        harness.monica.settings.unreachable = true

        await viewModel.select(.favourites)
        #expect(viewModel.names == ["Judy Geller", "Phoebe Buffay", "Rachel Green"])
        #expect(viewModel.state.staleSince != nil)

        await viewModel.select(.partial)
        #expect(viewModel.state.list == .failed(.unreachable))
    }

    @Test func `a vault deleted meanwhile forgets its people`() async throws {
        let viewModel = try await harness.signedInToPeople()
        await viewModel.load()
        harness.monica.settings.goneVaultIDs = ["personal"]

        await viewModel.load()

        #expect(viewModel.state.vault == .notFound)
        #expect(harness.contactRepository.cachedContacts(vaultID: "personal", filter: .all) == nil)
    }
}
