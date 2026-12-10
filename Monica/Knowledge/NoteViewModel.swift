// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation

/// One note of a vault's Knowledge: the copy of its text at once when it was read before, then the
/// instance's answer. Its Markdown is turned into blocks off the main actor. See
/// `specs/020-knowledge-folders-notes/research.md`, R6 and R9.
@MainActor
@Observable
final class NoteViewModel {
    private(set) var state: NoteUiState
    let vaultID: String
    let noteID: String
    private let knowledge: KnowledgeRepository

    /// `title` is the tapped row's, shown while the note loads.
    init(vaultID: String, noteID: String, title: String?, knowledge: KnowledgeRepository) {
        self.vaultID = vaultID
        self.noteID = noteID
        self.knowledge = knowledge
        state = NoteUiState(title: title)
    }

    /// Shows the copy kept on the phone, then asks the instance.
    func load() async {
        if case .loaded = state.note {
            // Already shown: kept until the instance answers.
        } else if let cached = knowledge.cachedNote(vaultID: vaultID, noteID: noteID) {
            await show(cached.value, staleSince: nil)
        } else {
            state.note = .loading
        }
        await ask()
    }

    /// Pull to refresh: the instance's answer replaces what is shown.
    func refresh() async {
        await ask()
    }

    func tryAgain() async {
        await load()
    }

    /// Asks the instance; on a failure, a copy shown stays, said not up to date.
    private func ask() async {
        do {
            let note = try await knowledge.note(vaultID: vaultID, noteID: noteID)
            await show(note, staleSince: nil)
        } catch {
            switch error {
            case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled):
                break
            case .notFound:
                state.note = .notFound
            case let .failed(error):
                await fail(error)
            case .invalid:
                await fail(.unexpectedAnswer)
            }
        }
    }

    private func fail(_ error: AuthError) async {
        if let cached = knowledge.cachedNote(vaultID: vaultID, noteID: noteID) {
            await show(cached.value, staleSince: cached.updatedAt)
        } else {
            state.note = .failed(error)
        }
    }

    private func show(_ note: KnowledgeNote, staleSince: Date?) async {
        let blocks = await Self.blocks(of: note.body)
        state.title = note.title
        state.note = .loaded(note, blocks: blocks, staleSince: staleSince)
    }

    /// The note's text as blocks, made off the main actor: a long note takes a moment.
    @concurrent private static func blocks(of body: String?) async -> [NoteBlock] {
        noteBlocks(from: body ?? "")
    }
}
