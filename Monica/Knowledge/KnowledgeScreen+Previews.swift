// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

#if DEBUG
    import SwiftUI

    // The Knowledge screens' states, as their view models produce them, to check by eye in light, dark
    // and at the largest text size. The contents are the fake instance's sample Knowledge.

    private enum Sample {
        static let now = Date(timeIntervalSince1970: 1_800_000_000 + 6 * 86400)
        static let personal = Vault(
            id: "personal", name: "Personal", description: nil, colour: .blue, isDefault: true, contactCount: 25
        )

        static let contents: KnowledgeContents = {
            let knowledge = FakeMonica.Knowledge()
            let folders = knowledge.folders.enumerated().map { index, folder in
                KnowledgeFolder(
                    id: folder.id, name: folder.name, position: index + 1,
                    notes: knowledge.notes.filter { $0.folderID == folder.id }.map { KnowledgeEntry(id: $0.id, title: $0.title) },
                    lists: folder.lists
                )
            }
            let notes = knowledge.notes.map {
                KnowledgeNoteSummary(id: $0.id, title: $0.title, folderID: $0.folderID, createdAt: $0.createdAt, updatedAt: $0.updatedAt)
            }
            return knowledgeContents(folders: folders, notes: notes, locale: .current)
        }()

        static func state(_ contents: KnowledgeState = .loaded(contents, staleSince: nil), vault: VaultState? = nil) -> KnowledgeUiState {
            var state = KnowledgeUiState()
            state.vault = vault ?? .loaded(personal, staleSince: nil)
            state.vaults = [personal]
            state.contents = contents
            return state
        }
    }

    private struct KnowledgePreview: View {
        let state: KnowledgeUiState

        var body: some View {
            NavigationStack {
                KnowledgeScreen(state: state, account: AccountBadge(name: "Regis Freyd"), now: Sample.now)
                    .safeAreaInset(edge: .bottom, spacing: 0) { VaultTabBarView(selection: .knowledge) { _ in } }
            }
        }
    }

    #Preview("Knowledge") {
        KnowledgePreview(state: Sample.state())
    }

    #Preview("Knowledge, dark") {
        KnowledgePreview(state: Sample.state())
            .preferredColorScheme(.dark)
    }

    #Preview("Knowledge, largest text") {
        KnowledgePreview(state: Sample.state())
            .dynamicTypeSize(.accessibility5)
    }

    #Preview("Knowledge, French") {
        KnowledgePreview(state: Sample.state())
            .environment(\.locale, Locale(identifier: "fr"))
    }

    #Preview("Not up to date") {
        KnowledgePreview(state: Sample.state(.loaded(Sample.contents, staleSince: Sample.now.addingTimeInterval(-3 * 3600))))
    }

    #Preview("Nothing in Knowledge, dark") {
        KnowledgePreview(state: Sample.state(.loaded(KnowledgeContents(folders: []), staleSince: nil)))
            .preferredColorScheme(.dark)
    }

    #Preview("Loading") {
        KnowledgePreview(state: Sample.state(.loading))
    }

    #Preview("Failed") {
        KnowledgePreview(state: Sample.state(.failed(.unreachable)))
    }

    #Preview("Vault not found") {
        KnowledgePreview(state: Sample.state(.notFound, vault: .notFound))
    }

    // MARK: A note

    private struct NotePreview: View {
        let state: NoteUiState

        var body: some View {
            NavigationStack {
                NoteScreen(state: state, now: Sample.now)
            }
        }

        static func loaded(_ id: String, staleSince: Date? = nil) -> NoteUiState {
            let note = FakeMonica.Knowledge.sampleNotes.first { $0.id == id } ?? FakeMonica.Knowledge.sampleNotes[0]
            return NoteUiState(title: note.title, note: .loaded(note, blocks: noteBlocks(from: note.body ?? ""), staleSince: staleSince))
        }
    }

    #Preview("Note, every block") {
        NotePreview(state: NotePreview.loaded("paint"))
    }

    #Preview("Note, every block, dark") {
        NotePreview(state: NotePreview.loaded("paint"))
            .preferredColorScheme(.dark)
    }

    #Preview("Note, largest text") {
        NotePreview(state: NotePreview.loaded("paint"))
            .dynamicTypeSize(.accessibility5)
    }

    #Preview("Note, not up to date") {
        NotePreview(state: NotePreview.loaded("lisbon", staleSince: Sample.now.addingTimeInterval(-86400)))
    }

    #Preview("Empty note") {
        NotePreview(state: NotePreview.loaded("empty"))
    }

    #Preview("Note loading") {
        NotePreview(state: NoteUiState(title: "Paint colours", note: .loading))
    }

    #Preview("Note failed, dark") {
        NotePreview(state: NoteUiState(title: "Paint colours", note: .failed(.unreachable)))
            .preferredColorScheme(.dark)
    }

    #Preview("Note no longer exists") {
        NotePreview(state: NoteUiState(title: "Paint colours", note: .notFound))
    }
#endif
