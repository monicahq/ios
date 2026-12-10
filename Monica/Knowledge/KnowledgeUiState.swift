// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// What the Knowledge screen of a vault shows: the vault (for the top bar) and its folders and
/// notes. See `specs/020-knowledge-folders-notes/data-model.md`, "UI states".
struct KnowledgeUiState: Equatable {
    var vault: VaultState = .loading
    /// The vaults of the vault menu, in the list's order.
    var vaults: [Vault] = []
    var contents: KnowledgeState = .loading
}

enum KnowledgeState: Equatable {
    case loading
    /// The contents, and since when they are not up to date when they are the copy kept on the phone.
    case loaded(KnowledgeContents, staleSince: Date?)
    case failed(AuthError)
    /// The vault was deleted since it was opened.
    case notFound

    var staleSince: Date? {
        if case let .loaded(_, staleSince) = self {
            staleSince
        } else {
            nil
        }
    }
}

// MARK: What the screen says

/// The texts of the Knowledge screens, in `locale`'s language, for the screen and for VoiceOver.
/// Pure, so each one is unit tested in English and French.
enum KnowledgeText {
    private static func text(_ value: String.LocalizationValue, locale: Locale) -> String {
        String(localized: value, bundle: localizedBundle(for: locale), locale: locale)
    }

    /// "3 folders, 4 notes, 2 lists", as the web's Contents.
    static func summary(of contents: KnowledgeContents, locale: Locale) -> String {
        let folders = text("knowledge_folders \(contents.folders.count)", locale: locale)
        let notes = text("knowledge_notes \(contents.noteCount)", locale: locale)
        let lists = text("knowledge_lists \(contents.listCount)", locale: locale)
        return text("knowledge_summary \(folders) \(notes) \(lists)", locale: locale)
    }

    /// "3 notes and lists"; nil for an empty folder, as the web.
    static func count(of folder: FolderContents, locale: Locale) -> String? {
        folder.count.map { text("knowledge_folder_count \($0)", locale: locale) }
    }

    /// "Note · Edited 2 days ago", or "Note" when the instance did not say when.
    static func noteLine(editedAt: Date?, now: Date, locale: Locale) -> String {
        let kind = text("knowledge_note", locale: locale)
        guard let editedAt else { return kind }
        return "\(kind) · \(edited(relativeTime(editedAt, now: now, locale: locale), locale: locale))"
    }

    /// "List · Not in the app yet".
    static func listLine(locale: Locale) -> String {
        "\(text("knowledge_list", locale: locale)) · \(text("knowledge_not_in_app", locale: locale))"
    }

    /// A row as VoiceOver reads it: "Paint colours, Note, Edited 21 December 2026 at 14:05", or
    /// "Books read, List, Not in the app yet".
    static func label(of document: KnowledgeDocument, locale: Locale) -> String {
        switch document {
        case let .note(_, title, editedAt):
            [title, text("knowledge_note", locale: locale), editedAt.map { edited(exactMoment($0, locale: locale), locale: locale) }]
                .compactMap(\.self)
                .joined(separator: ", ")
        case let .list(_, title):
            [title, text("knowledge_list", locale: locale), text("knowledge_not_in_app", locale: locale)].joined(separator: ", ")
        }
    }

    /// A folder's header as VoiceOver reads it: "Home, 3 notes and lists".
    static func label(of folder: FolderContents, locale: Locale) -> String {
        [folder.name, count(of: folder, locale: locale)].compactMap(\.self).joined(separator: ", ")
    }

    /// "21 December 2026 at 14:05", read in place of the relative time.
    static func exactMoment(_ date: Date, locale: Locale) -> String {
        date.formatted(Date.FormatStyle(date: .long, time: .shortened).locale(locale))
    }

    /// "Edited 2 days ago".
    static func edited(_ when: String, locale: Locale) -> String {
        text("knowledge_edited \(when)", locale: locale)
    }
}

// MARK: A note

/// What the note screen shows: the title (the tapped row's while the note loads) and the note.
struct NoteUiState: Equatable {
    var title: String?
    var note: NoteState = .loading
}

enum NoteState: Equatable {
    case loading
    /// The note, its text as blocks, and since when it is not up to date when it is the copy.
    case loaded(KnowledgeNote, blocks: [NoteBlock], staleSince: Date?)
    case failed(AuthError)
    /// The note was deleted since the list was shown.
    case notFound

    var staleSince: Date? {
        if case let .loaded(_, _, staleSince) = self {
            staleSince
        } else {
            nil
        }
    }
}

extension KnowledgeText {
    /// "Note · Travel · Edited 3 days ago", under the note's title.
    static func noteHeader(_ note: KnowledgeNote, now: Date, locale: Locale) -> String {
        [note.folderName.isEmpty ? nil : note.folderName, edited(relativeTime(note.editedAt, now: now, locale: locale), locale: locale)]
            .compactMap(\.self)
            .reduce(text("knowledge_note", locale: locale)) { "\($0) · \($1)" }
    }

    /// The same line as VoiceOver reads it, with the exact moment.
    static func noteHeaderLabel(_ note: KnowledgeNote, locale: Locale) -> String {
        [
            text("knowledge_note", locale: locale),
            note.folderName.isEmpty ? nil : note.folderName,
            edited(exactMoment(note.editedAt, locale: locale), locale: locale),
        ]
        .compactMap(\.self)
        .joined(separator: ", ")
    }

    /// "Done" or "Not done", read before a task's text.
    static func task(done: Bool, locale: Locale) -> String {
        text(done ? "knowledge_task_done" : "knowledge_task_not_done", locale: locale)
    }
}
