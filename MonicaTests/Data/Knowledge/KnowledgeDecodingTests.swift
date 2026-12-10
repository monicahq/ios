// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// The Knowledge answers of the API, as `specs/020-knowledge-folders-notes/contracts/monica-api.md`
/// describes them.
struct KnowledgeDecodingTests {
    private func decode<Value: Decodable>(_ json: String, as _: Value.Type = Value.self) throws -> Value {
        try JSONDecoder().decode(Value.self, from: Data(json.utf8))
    }

    @Test func `a full folder`() throws {
        let list: ApiList<KnowledgeFolderResource> = try decode("""
        {"data":[{"type":"knowledge_folder","id":"f1","attributes":{"name":"Office","position":1,\
        "note_count":1,"list_count":1,"notes":[{"id":"n1","title":"Dundies speech"}],\
        "lists":[{"id":"l1","title":"Paper clients"}],"created_at":1773331200,"updated_at":1773331200},\
        "links":{"web":"https://monica.test/vaults/v/knowledge"}}]}
        """)

        #expect(list.items.map(\.folder) == [KnowledgeFolder(
            id: "f1", name: "Office", position: 1,
            notes: [KnowledgeEntry(id: "n1", title: "Dundies speech")],
            lists: [KnowledgeEntry(id: "l1", title: "Paper clients")]
        )])
    }

    @Test func `an empty folder with no date`() throws {
        let list: ApiList<KnowledgeFolderResource> = try decode("""
        {"data":[{"type":"knowledge_folder","id":"f2","attributes":{"name":"Warehouse","position":2,\
        "note_count":0,"list_count":0,"notes":[],"lists":[],"created_at":1773417600,"updated_at":null}}]}
        """)

        #expect(list.items.map(\.folder) == [KnowledgeFolder(id: "f2", name: "Warehouse", position: 2, notes: [], lists: [])])
    }

    @Test func `a row of the notes list`() throws {
        let list: ApiList<KnowledgeNoteResource> = try decode("""
        {"data":[{"type":"knowledge_note","id":"n1","attributes":{"title":"Dundies speech",\
        "folder":{"id":"f1","name":"Office"},"created_at":1773331200,"updated_at":1773417600}},\
        {"type":"knowledge_note","id":"n2","attributes":{"title":"Untitled note",\
        "folder":{"id":"f1","name":"Office"},"created_at":1773331200,"updated_at":null}}]}
        """)

        #expect(list.items.map(\.summary) == [
            KnowledgeNoteSummary(
                id: "n1", title: "Dundies speech", folderID: "f1",
                createdAt: Date(timeIntervalSince1970: 1_773_331_200), updatedAt: Date(timeIntervalSince1970: 1_773_417_600)
            ),
            KnowledgeNoteSummary(
                id: "n2", title: "Untitled note", folderID: "f1", createdAt: Date(timeIntervalSince1970: 1_773_331_200), updatedAt: nil
            ),
        ])
        #expect(list.items[1].summary.editedAt == Date(timeIntervalSince1970: 1_773_331_200))
    }

    @Test func `one note with its text`() throws {
        let document: ApiDocument<KnowledgeNoteResource> = try decode("""
        {"data":{"type":"knowledge_note","id":"n1","attributes":{"title":"Dundies speech","body":"# Who might win",\
        "headings":[{"text":"Who might win","level":1,"anchor":"who-might-win"}],\
        "folder":{"id":"f1","name":"Office"},"created_at":1773331200,"updated_at":1773417600}}}
        """)

        #expect(document.data.note == KnowledgeNote(
            id: "n1", title: "Dundies speech", folderID: "f1", folderName: "Office",
            createdAt: Date(timeIntervalSince1970: 1_773_331_200), updatedAt: Date(timeIntervalSince1970: 1_773_417_600),
            body: "# Who might win"
        ))
    }

    @Test func `one note without text`() throws {
        let document: ApiDocument<KnowledgeNoteResource> = try decode("""
        {"data":{"type":"knowledge_note","id":"n1","attributes":{"title":"Empty","body":null,\
        "folder":{"id":"f1","name":"Office"},"created_at":1773331200,"updated_at":null}}}
        """)

        #expect(document.data.note.body == nil)
        #expect(document.data.note.updatedAt == nil)
    }

    @Test func `rows that cannot be read are dropped`() throws {
        let folders: ApiList<KnowledgeFolderResource> = try decode("""
        {"data":[{"type":"knowledge_folder","id":"f1","attributes":{"name":"Office","position":1,\
        "notes":[{"id":"n1"},{"id":"n2","title":"Kept"}],"lists":[{"title":"No id"}]}},\
        {"type":"knowledge_folder","attributes":{"name":"No id","position":2}}]}
        """)
        let notes: ApiList<KnowledgeNoteResource> = try decode("""
        {"data":[{"type":"knowledge_note","id":"n1","attributes":{"title":"No folder","created_at":1}},\
        {"type":"knowledge_note","id":"n2","attributes":{"title":"Kept","folder":{"id":"f1","name":"Office"},"created_at":1}}]}
        """)

        #expect(folders.items.map(\.folder) == [
            KnowledgeFolder(id: "f1", name: "Office", position: 1, notes: [KnowledgeEntry(id: "n2", title: "Kept")], lists: []),
        ])
        #expect(notes.items.map(\.summary.id) == ["n2"])
    }
}
