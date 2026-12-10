// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// What the Knowledge screen shows, as the web's Contents: every folder in the vault's order, each
/// with its notes and lists. See `specs/020-knowledge-folders-notes/data-model.md`.
struct KnowledgeContents: Equatable, Sendable {
    let folders: [FolderContents]

    /// No folder at all: the screen explains what Knowledge is for.
    var isEmpty: Bool {
        folders.isEmpty
    }

    var noteCount: Int {
        folders.reduce(0) { $0 + $1.documents.count { $0.isNote } }
    }

    var listCount: Int {
        folders.reduce(0) { $0 + $1.documents.count { !$0.isNote } }
    }
}

/// One folder and what it holds, ordered as the web shows them.
struct FolderContents: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let documents: [KnowledgeDocument]

    /// How many notes and lists it holds; nil when none, as the web shows no count then.
    var count: Int? {
        documents.isEmpty ? nil : documents.count
    }
}

/// A note, which opens, or a list, which is not in the app yet.
enum KnowledgeDocument: Identifiable, Equatable, Sendable {
    /// `editedAt` is nil when the notes list did not name the note.
    case note(id: String, title: String, editedAt: Date?)
    case list(id: String, title: String)

    var id: String {
        switch self {
        case let .note(id, _, _), let .list(id, _): id
        }
    }

    var title: String {
        switch self {
        case let .note(_, title, _), let .list(_, title): title
        }
    }

    var isNote: Bool {
        if case .note = self {
            true
        } else {
            false
        }
    }
}

/// The folders joined with the notes list: folders in the instance's order; in each, its notes (with
/// when they were edited) and its lists together by title in `locale`, as the web's
/// `LocaleCollation` orders them, notes first on equal titles. See research R1 and R4.
func knowledgeContents(folders: [KnowledgeFolder], notes: [KnowledgeNoteSummary], locale: Locale) -> KnowledgeContents {
    let editedAt = Dictionary(notes.map { ($0.id, $0.editedAt) }, uniquingKeysWith: { first, _ in first })
    return KnowledgeContents(folders: folders.map { folder in
        let documents = folder.notes.map { KnowledgeDocument.note(id: $0.id, title: $0.title, editedAt: editedAt[$0.id]) }
            + folder.lists.map { KnowledgeDocument.list(id: $0.id, title: $0.title) }
        return FolderContents(id: folder.id, name: folder.name, documents: documents.sorted { inTitleOrder($0, $1, locale: locale) })
    })
}

private func inTitleOrder(_ first: KnowledgeDocument, _ second: KnowledgeDocument, locale: Locale) -> Bool {
    switch first.title.compare(second.title, options: [.caseInsensitive, .diacriticInsensitive, .numeric], locale: locale) {
    case .orderedAscending: true
    case .orderedDescending: false
    case .orderedSame: first.isNote != second.isNote ? first.isNote : first.id < second.id
    }
}
