// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// What the Knowledge screens say, in English and French.
struct KnowledgeUiStateTests {
    private let english = Locale(identifier: "en")
    private let french = Locale(identifier: "fr")
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func contents(folders: Int, notes: Int, lists: Int) -> KnowledgeContents {
        let documents = (0 ..< notes).map { KnowledgeDocument.note(id: "n\($0)", title: "N\($0)", editedAt: nil) }
            + (0 ..< lists).map { KnowledgeDocument.list(id: "l\($0)", title: "L\($0)") }
        let first = FolderContents(id: "f0", name: "Home", documents: documents)
        let others = (1 ..< max(folders, 1)).map { FolderContents(id: "f\($0)", name: "F\($0)", documents: []) }
        return KnowledgeContents(folders: folders == 0 ? [] : [first] + others)
    }

    @Test func `the summary counts folders, notes and lists`() {
        #expect(KnowledgeText.summary(of: contents(folders: 3, notes: 4, lists: 2), locale: english) == "3 folders, 4 notes, 2 lists")
        #expect(KnowledgeText.summary(of: contents(folders: 1, notes: 1, lists: 1), locale: english) == "1 folder, 1 note, 1 list")
        #expect(KnowledgeText.summary(of: contents(folders: 1, notes: 0, lists: 0), locale: english) == "1 folder, 0 notes, 0 lists")
        #expect(KnowledgeText.summary(of: contents(folders: 2, notes: 1, lists: 3), locale: french) == "2 dossiers, 1 note, 3 listes")
    }

    @Test func `a folder counts its notes and lists, and says nothing when empty`() {
        let one = FolderContents(id: "a", name: "Home", documents: [.list(id: "l", title: "L")])
        let three = contents(folders: 1, notes: 2, lists: 1).folders[0]
        let empty = FolderContents(id: "b", name: "Health", documents: [])

        #expect(KnowledgeText.count(of: one, locale: english) == "1 note or list")
        #expect(KnowledgeText.count(of: three, locale: english) == "3 notes and lists")
        #expect(KnowledgeText.count(of: three, locale: french) == "3 notes et listes")
        #expect(KnowledgeText.count(of: empty, locale: english) == nil)
        #expect(KnowledgeText.label(of: three, locale: english) == "Home, 3 notes and lists")
        #expect(KnowledgeText.label(of: empty, locale: english) == "Health")
    }

    @Test func `a note says when it was edited`() {
        let threeDaysAgo = now.addingTimeInterval(-3 * 86400)

        #expect(KnowledgeText.noteLine(editedAt: threeDaysAgo, now: now, locale: english) == "Note · Edited 3 days ago")
        #expect(KnowledgeText.noteLine(editedAt: threeDaysAgo, now: now, locale: french) == "Note · Modifié il y a 3 jours")
        #expect(KnowledgeText.noteLine(editedAt: nil, now: now, locale: english) == "Note")
    }

    @Test func `a list says it is not in the app yet`() {
        #expect(KnowledgeText.listLine(locale: english) == "List · Not in the app yet")
        #expect(KnowledgeText.listLine(locale: french) == "Liste · Pas encore dans l’app")
    }

    @Test func `rows are read whole, with the exact moment`() {
        let note = KnowledgeDocument.note(id: "n", title: "Paint colours", editedAt: now)
        let exact = KnowledgeText.exactMoment(now, locale: english)

        #expect(KnowledgeText.label(of: note, locale: english) == "Paint colours, Note, Edited \(exact)")
        #expect(KnowledgeText.label(of: .note(id: "n", title: "Paint", editedAt: nil), locale: english) == "Paint, Note")
        #expect(KnowledgeText.label(of: .list(id: "l", title: "Books"), locale: english) == "Books, List, Not in the app yet")
        #expect(KnowledgeText.label(of: .list(id: "l", title: "Livres"), locale: french) == "Livres, Liste, Pas encore dans l’app")
    }

    // MARK: A note

    private func note(folder: String = "Travel") -> KnowledgeNote {
        KnowledgeNote(
            id: "n", title: "Lisbon", folderID: "f", folderName: folder,
            createdAt: now.addingTimeInterval(-10 * 86400), updatedAt: now.addingTimeInterval(-3 * 86400), body: nil
        )
    }

    @Test func `a note's header says its folder and when it was edited`() {
        let exact = KnowledgeText.exactMoment(now.addingTimeInterval(-3 * 86400), locale: english)

        #expect(KnowledgeText.noteHeader(note(), now: now, locale: english) == "Note · Travel · Edited 3 days ago")
        #expect(KnowledgeText.noteHeader(note(), now: now, locale: french) == "Note · Travel · Modifié il y a 3 jours")
        #expect(KnowledgeText.noteHeader(note(folder: ""), now: now, locale: english) == "Note · Edited 3 days ago")
        #expect(KnowledgeText.noteHeaderLabel(note(), locale: english) == "Note, Travel, Edited \(exact)")
    }

    @Test func `a task says whether it is done`() {
        #expect(KnowledgeText.task(done: true, locale: english) == "Done")
        #expect(KnowledgeText.task(done: false, locale: english) == "Not done")
        #expect(KnowledgeText.task(done: true, locale: french) == "Fait")
        #expect(KnowledgeText.task(done: false, locale: french) == "Pas fait")
    }

    @Test func `only a shown note is not up to date`() {
        #expect(NoteState.loading.staleSince == nil)
        #expect(NoteState.loaded(note(), blocks: [], staleSince: now).staleSince == now)
        #expect(KnowledgeState.failed(.unreachable).staleSince == nil)
    }
}
