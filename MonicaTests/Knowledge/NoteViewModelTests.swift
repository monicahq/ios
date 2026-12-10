// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

extension Harness {
    func note(_ id: String, title: String? = nil) -> NoteViewModel {
        NoteViewModel(vaultID: "personal", noteID: id, title: title, knowledge: knowledgeRepository)
    }
}

extension NoteViewModel {
    /// The note shown and its blocks, when shown.
    var shown: (note: KnowledgeNote, blocks: [NoteBlock])? {
        if case let .loaded(note, blocks, _) = state.note {
            (note, blocks)
        } else {
            nil
        }
    }
}

/// The note screen's view model online (spec, user story 2).
@MainActor
struct NoteViewModelTests {
    private let harness = Harness()

    init() {
        harness.monica.settings.vaults = FakeMonica.threeVaults
    }

    @Test func `it shows the row's title while loading, then the note as blocks`() async throws {
        try await harness.signIn()
        let viewModel = harness.note("paint", title: "Paint colours")
        #expect(viewModel.state == NoteUiState(title: "Paint colours", note: .loading))

        await viewModel.load()

        let shown = try #require(viewModel.shown)
        #expect(shown.note.folderName == "Home")
        #expect(shown.blocks.first == .heading(level: 1, text: AttributedString("Kitchen")))
        #expect(shown.blocks == noteBlocks(from: FakeMonica.Knowledge.everyBlock))
        #expect(viewModel.state.note.staleSince == nil)
        #expect(viewModel.state.title == "Paint colours")
    }

    @Test func `an empty note has no block`() async throws {
        try await harness.signIn()
        let viewModel = harness.note("empty")

        await viewModel.load()

        #expect(viewModel.shown?.blocks == [])
        #expect(viewModel.state.title == "Empty note")
    }

    @Test func `a failure with nothing kept says why, and trying again loads`() async throws {
        try await harness.signIn()
        harness.monica.settings.override = { request in
            request.url.path().contains("/knowledge/") ? .json(429, #"{"message":"Slow down"}"#) : nil
        }
        let viewModel = harness.note("lisbon", title: "Lisbon")

        await viewModel.load()
        #expect(viewModel.state.note == .failed(.tooManyAttempts))
        #expect(viewModel.state.title == "Lisbon")

        harness.monica.settings.override = nil
        await viewModel.tryAgain()
        #expect(viewModel.shown?.note.body == "Pastéis de nata at **Manteigaria**.")
    }

    @Test func `a note deleted on the web no longer exists`() async throws {
        harness.monica.settings.knowledge.deletedNoteIDs = ["paint"]
        try await harness.signIn()
        let viewModel = harness.note("paint", title: "Paint colours")

        await viewModel.load()

        #expect(viewModel.state.note == .notFound)
    }

    @Test func `refresh shows the text changed on the web`() async throws {
        try await harness.signIn()
        let viewModel = harness.note("lisbon")
        await viewModel.load()
        harness.monica.settings.knowledge.notes[3] = FakeMonica.Knowledge.note(
            "lisbon",
            "Lisboa",
            folder: "travel",
            day: 6,
            body: "Tram 28."
        )

        await viewModel.refresh()

        #expect(viewModel.state.title == "Lisboa")
        #expect(viewModel.shown?.blocks == [.paragraph(AttributedString("Tram 28."))])
    }

    @Test func `a session ending changes nothing: the root view leaves`() async throws {
        try await harness.signIn()
        await harness.sessionManager.logOut()
        let viewModel = harness.note("paint")

        await viewModel.load()

        #expect(viewModel.state.note == .loading)
    }
}
