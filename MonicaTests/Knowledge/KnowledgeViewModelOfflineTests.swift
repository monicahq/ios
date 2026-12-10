// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// Knowledge without a connection: the copy stays readable and says since when (spec, user story 3).
@MainActor
struct KnowledgeViewModelOfflineTests {
    private let harness = Harness()

    /// Knowledge and the Lisbon note read online once, an hour ago, then the instance out of reach.
    private func offline() async throws -> Date {
        let first = try await harness.signedInToKnowledge()
        let readAt = harness.clock.now
        await first.load()
        await harness.note("lisbon").load()
        harness.clock.advance(by: 3600)
        harness.monica.settings.unreachable = true
        return readAt
    }

    @Test func `a server error keeps the copy shown, said not up to date`() async throws {
        let readAt = try await offline()
        let viewModel = harness.knowledge(id: "personal")
        harness.monica.settings.unreachable = false
        harness.monica.settings.override = { _ in .json(500, "{}") }

        await viewModel.load()

        #expect(viewModel.contents?.folders.map(\.name) == ["Home", "Travel", "Health"])
        #expect(viewModel.state.contents.staleSince == readAt)
    }

    @Test func `offline, the contents say they are not up to date and since when`() async throws {
        let readAt = try await offline()
        let viewModel = harness.knowledge(id: "personal")

        await viewModel.load()

        #expect(viewModel.state.contents.staleSince == readAt)
        #expect(viewModel.contents?.noteCount == 4)
        #expect(viewModel.contents?.listCount == 2)
    }

    @Test func `offline, a note read before opens and says since when`() async throws {
        let readAt = try await offline()
        let viewModel = harness.note("lisbon", title: "Lisbon")

        await viewModel.load()

        #expect(viewModel.state.note.staleSince == readAt)
        #expect(viewModel.shown?.note.body == "Pastéis de nata at **Manteigaria**.")
    }

    @Test func `offline, a note never read says why`() async throws {
        _ = try await offline()
        let viewModel = harness.note("paint", title: "Paint colours")

        await viewModel.load()

        #expect(viewModel.state.note == .failed(.unreachable))
        #expect(viewModel.state.title == "Paint colours")
    }

    @Test func `back online, refreshing brings the contents up to date`() async throws {
        _ = try await offline()
        let viewModel = harness.knowledge(id: "personal")
        await viewModel.load()
        harness.monica.settings.unreachable = false

        await viewModel.refresh()

        #expect(viewModel.state.contents.staleSince == nil)
        #expect(viewModel.contents?.folders.count == 3)
    }

    @Test func `back online, refreshing a note brings it up to date`() async throws {
        _ = try await offline()
        let viewModel = harness.note("lisbon")
        await viewModel.load()
        harness.monica.settings.unreachable = false

        await viewModel.refresh()

        #expect(viewModel.state.note.staleSince == nil)
    }

    @Test func `nothing is shown from a copy erased at the session's end`() async throws {
        _ = try await offline()
        harness.monica.settings.unreachable = false
        await harness.sessionManager.logOut()

        #expect(harness.knowledgeRepository.cachedContents(vaultID: "personal") == nil)
        #expect(harness.knowledgeRepository.cachedNote(vaultID: "personal", noteID: "lisbon") == nil)
    }
}
