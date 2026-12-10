// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// Joining the folders with the notes list, as the web's Contents shows them (research R1, R4, R5).
struct KnowledgeContentsTests {
    private let english = Locale(identifier: "en_US")

    private func folder(_ id: String, notes: [(String, String)] = [], lists: [(String, String)] = []) -> KnowledgeFolder {
        KnowledgeFolder(
            id: id, name: id.capitalized, position: 1,
            notes: notes.map { KnowledgeEntry(id: $0.0, title: $0.1) },
            lists: lists.map { KnowledgeEntry(id: $0.0, title: $0.1) }
        )
    }

    private func summary(
        _ id: String,
        folder: String = "home",
        created: TimeInterval = 100,
        updated: TimeInterval? = nil
    ) -> KnowledgeNoteSummary {
        KnowledgeNoteSummary(
            id: id, title: id, folderID: folder,
            createdAt: Date(timeIntervalSince1970: created), updatedAt: updated.map { Date(timeIntervalSince1970: $0) }
        )
    }

    @Test func `folders keep the instance's order`() {
        let contents = knowledgeContents(folders: [folder("travel"), folder("home"), folder("health")], notes: [], locale: english)

        #expect(contents.folders.map(\.id) == ["travel", "home", "health"])
    }

    @Test func `notes and lists are together by title in the locale`() {
        let home = folder(
            "home",
            notes: [("n1", "Note 10"), ("n2", "éclair recipe"), ("n3", "Note 2")],
            lists: [("l1", "Books"), ("l2", "Zebra"), ("l3", "Eggs")]
        )

        let contents = knowledgeContents(folders: [home], notes: [], locale: english)

        #expect(contents.folders[0].documents.map(\.title) == ["Books", "éclair recipe", "Eggs", "Note 2", "Note 10", "Zebra"])
    }

    @Test func `notes come first on equal titles, then by id`() {
        let home = folder("home", notes: [("n2", "Paint"), ("n1", "paint")], lists: [("l1", "Paint")])

        let contents = knowledgeContents(folders: [home], notes: [], locale: english)

        #expect(contents.folders[0].documents.map(\.id) == ["n1", "n2", "l1"])
    }

    @Test func `a note is edited when last updated, or when written`() {
        let home = folder("home", notes: [("a", "A"), ("b", "B"), ("c", "C")])

        let contents = knowledgeContents(
            folders: [home], notes: [summary("a", created: 100, updated: 200), summary("b", created: 150)], locale: english
        )

        #expect(contents.folders[0].documents == [
            .note(id: "a", title: "A", editedAt: Date(timeIntervalSince1970: 200)),
            .note(id: "b", title: "B", editedAt: Date(timeIntervalSince1970: 150)),
            // Not in the notes list: deleted between the two answers.
            .note(id: "c", title: "C", editedAt: nil),
        ])
    }

    @Test func `a note of no folder in the answer is not shown`() {
        let contents = knowledgeContents(folders: [folder("home")], notes: [summary("lost", folder: "gone")], locale: english)

        #expect(contents.noteCount == 0)
    }

    @Test func `the counts`() {
        let contents = knowledgeContents(
            folders: [
                folder("home", notes: [("n1", "A"), ("n2", "B")], lists: [("l1", "C")]),
                folder("travel", lists: [("l2", "D")]),
                folder("health"),
            ],
            notes: [],
            locale: english
        )

        #expect(contents.noteCount == 2)
        #expect(contents.listCount == 2)
        #expect(contents.folders.map(\.count) == [3, 1, nil])
        #expect(!contents.isEmpty)
    }

    @Test func `no folder at all`() {
        let contents = knowledgeContents(folders: [], notes: [], locale: english)

        #expect(contents.isEmpty)
        #expect(contents.noteCount == 0)
    }
}
