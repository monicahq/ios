// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// The Search screen's journeys: typing, answers, paging, offline and every vault.
@MainActor
struct SearchViewModelTests {
    private let harness = Harness()

    /// An answer finding somebody nobody else finds, for an answer that comes too late.
    private nonisolated static let tooLate = """
    {"data":[{"group":"people","label":"People","total":1,"next_page":null,"results":[\
    {"type":"contact","id":"late","name":"Too Late","vault":{"id":"work","name":"Work"}}]}]}
    """

    // MARK: Typing

    @Test func `the screen opens on this vault, with nothing searched`() async throws {
        let viewModel = try await harness.signedInToSearch()

        #expect(viewModel.state.phase == .idle)
        #expect(viewModel.state.scope == .vault)
        #expect(viewModel.state.query.isEmpty)
    }

    @Test func `a detail finds the person it is written on, and says where`() async throws {
        let viewModel = try await harness.signedInToSearch()

        await viewModel.search("farms")

        #expect(viewModel.state.phase == .found(
            people: [PersonFound(
                id: "dwight", name: "Dwight Schrute", vaultID: "work", vaultName: "Work", isArchived: false,
                matched: Match(label: "Employer", excerpt: "Schrute Farms")
            )],
            total: 1,
            nextPage: nil
        ))
        #expect(harness.searchesAsked == ["farms vault 1"])
    }

    @Test func `a person found by name has nothing more to say`() async throws {
        let viewModel = try await harness.signedInToSearch()

        await viewModel.search("dwight")

        #expect(viewModel.names == ["Dwight Schrute"])
        #expect(viewModel.state.people.first?.matched == nil)
    }

    @Test func `an archived person is said so`() async throws {
        let viewModel = try await harness.signedInToSearch()

        await viewModel.search("mung")

        #expect(viewModel.state.people.first?.isArchived == true)
    }

    @Test(arguments: ["d", " d ", "d.", "  "])
    func `a text too short is never sent`(text: String) async throws {
        let viewModel = try await harness.signedInToSearch()

        await viewModel.search(text)

        #expect(viewModel.state.phase == (text.trimmingCharacters(in: .whitespaces).isEmpty ? .idle : .tooShort))
        #expect(harness.searchesAsked.isEmpty)
    }

    @Test func `the text stops at 255 characters`() async throws {
        let viewModel = try await harness.signedInToSearch()

        viewModel.setQuery(String(repeating: "a", count: 300))

        #expect(viewModel.state.query.count == 255)
    }

    @Test func `typing fast asks once, for the last text`() async throws {
        let viewModel = try await harness.signedInToSearch()

        viewModel.setQuery("d")
        viewModel.setQuery("dw")
        viewModel.setQuery("dwi")
        viewModel.setQuery("dwight")
        await viewModel.searchFinished()

        #expect(harness.searchesAsked == ["dwight vault 1"])
        #expect(viewModel.names == ["Dwight Schrute"])
    }

    @Test func `an answer for an earlier text is dropped`() async throws {
        let viewModel = try await harness.signedInToSearch()
        harness.monica.settings.override = { request in
            request.url.query()?.contains("query=dwight") == true ? .delayed(0.3, .json(200, Self.tooLate)) : nil
        }

        viewModel.setQuery("dwight")
        try await Task.sleep(for: .milliseconds(50))
        await viewModel.search("farms")
        try await Task.sleep(for: .milliseconds(400))

        #expect(viewModel.names == ["Dwight Schrute"])
        #expect(viewModel.state.query == "farms")
    }

    @Test func `the keyboard's Search key searches at once, without waiting for the pause`() async throws {
        _ = try await harness.signedInToSearch()
        // A pause that never ends by itself: only the Search key can send the text.
        let viewModel = SearchViewModel(
            vaultID: "work", search: harness.searchRepository, contacts: harness.contactRepository, vaults: harness.vaultRepository,
            pause: { _ in try await Task.sleep(for: .seconds(3600)) }
        )

        viewModel.setQuery("dwight")
        viewModel.searchNow()
        await viewModel.searchFinished()

        #expect(viewModel.names == ["Dwight Schrute"])
        #expect(harness.searchesAsked == ["dwight vault 1"])
    }

    @Test func `the people shown stay while a refined search is on its way`() async throws {
        let viewModel = try await harness.signedInToSearch()
        await viewModel.search("farmer")
        harness.monica.settings.override = { request in
            request.url.query()?.contains("query=farmer%200") == true ? .delayed(0.3, .json(200, #"{"data":[]}"#)) : nil
        }

        viewModel.setQuery("farmer 0")
        try await Task.sleep(for: .milliseconds(100))

        #expect(viewModel.state.isSearching)
        #expect(viewModel.names.count == 25)
        await viewModel.searchFinished()
        #expect(!viewModel.state.isSearching)
        #expect(viewModel.state.phase == .nothing)
    }

    @Test func `what was found is said about the text answered, not the text being typed`() async throws {
        let viewModel = try await harness.signedInToSearch()
        await viewModel.search("farmer")
        let english = Locale(identifier: "en")
        let said = viewModel.state.announcement(locale: english)
        #expect(viewModel.state.countLine(locale: english) == "30 results for “farmer” in this vault")

        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/search") ? .delayed(0.3, .json(200, #"{"data":[]}"#)) : nil
        }
        viewModel.setQuery("farmers")
        viewModel.select(.account)
        try await Task.sleep(for: .milliseconds(100))

        #expect(viewModel.state.countLine(locale: english) == "30 results for “farmer” in this vault")
        #expect(viewModel.state.announcement(locale: english) == said)
        await viewModel.searchFinished()
        #expect(viewModel.state.announcement(locale: english) == "Nothing matches “farmers”")
        #expect(viewModel.state.nothingHint.key == "search_nothing_hint_account")
    }

    @Test func `a search that finds nobody says nothing matches`() async throws {
        let viewModel = try await harness.signedInToSearch()

        await viewModel.search("zzzz")

        #expect(viewModel.state.phase == .nothing)
    }

    @Test func `clearing the field shows nothing searched again`() async throws {
        let viewModel = try await harness.signedInToSearch()
        await viewModel.search("dwight")

        await viewModel.search("")

        #expect(viewModel.state.phase == .idle)
        #expect(viewModel.names.isEmpty)
    }

    // MARK: Errors

    @Test func `a text the instance finds too short says so`() async throws {
        let viewModel = try await harness.signedInToSearch()
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/search") ? .json(422, #"{"message":"Too short.","errors":{"query":["Too short."]}}"#) : nil
        }

        await viewModel.search("dwight")

        #expect(viewModel.state.phase == .tooShort)
    }

    @Test(arguments: [(403, AuthError.notAllowed), (404, AuthError.unexpectedAnswer), (429, AuthError.tooManyAttempts)])
    func `another error says what happened, and Try Again asks again`(status: Int, error: AuthError) async throws {
        let viewModel = try await harness.signedInToSearch()
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/search") ? .json(status, #"{"message":"No."}"#) : nil
        }
        await viewModel.search("dwight")
        #expect(viewModel.state.phase == .failed(error))

        harness.monica.settings.override = nil
        viewModel.tryAgain()
        await viewModel.searchFinished()

        #expect(viewModel.names == ["Dwight Schrute"])
    }

    @Test func `an ended session leaves the screen as it is, the root shows the welcome screen`() async throws {
        let viewModel = try await harness.signedInToSearch()
        harness.monica.settings.refusesRenewal = true
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/search") ? .json(401, #"{"message":"Unauthenticated."}"#) : nil
        }

        await viewModel.search("dwight")

        #expect(viewModel.state.phase == .searching)
        #expect(harness.sessionManager.session == nil)
    }

    // MARK: Paging

    @Test func `scrolling loads the next page, nobody twice`() async throws {
        let viewModel = try await harness.signedInToSearch()
        await viewModel.search("farmer")
        #expect(viewModel.names.count == 25)
        #expect(viewModel.state.hasMore)

        await viewModel.loadMore()

        #expect(viewModel.names.count == 30)
        #expect(Set(viewModel.names).count == 30)
        #expect(!viewModel.state.hasMore)
        await viewModel.loadMore()
        #expect(harness.searchesAsked == ["farmer vault 1", "farmer vault 2"])
    }

    @Test func `a page that fails keeps the people shown, and can be asked again`() async throws {
        let viewModel = try await harness.signedInToSearch()
        await viewModel.search("farmer")
        harness.monica.settings.unreachable = true

        await viewModel.loadMore()

        #expect(viewModel.state.pageFailed == .unreachable)
        #expect(viewModel.names.count == 25)
        #expect(!viewModel.state.hasMore)
        if case .found = viewModel.state.phase {} else {
            Issue.record("A failed page must not switch to the offline results")
        }

        harness.monica.settings.unreachable = false
        await viewModel.retryPage()

        #expect(viewModel.state.pageFailed == nil)
        #expect(viewModel.names.count == 30)
    }
}
