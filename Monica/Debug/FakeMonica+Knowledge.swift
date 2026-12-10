// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

#if DEBUG
    import Foundation

    /// What the fake Monica answers about a vault's Knowledge, as
    /// `resources/docs/api/33-knowledge-folders.php` and `34-knowledge-notes.php` describe them. Every
    /// vault of the account holds the same Knowledge. See
    /// `specs/020-knowledge-folders-notes/contracts/monica-api.md` and `research.md`, R11.
    extension FakeMonica {
        /// A folder of Knowledge as the instance keeps it; its notes name it.
        struct KnowledgeFolderRecord: Sendable {
            var id: String
            var name: String
            var lists: [KnowledgeEntry] = []
        }

        /// A vault's Knowledge as the instance keeps it.
        struct Knowledge: Sendable {
            /// In the vault's order.
            var folders: [KnowledgeFolderRecord] = Knowledge.sampleFolders
            var notes: [KnowledgeNote] = Knowledge.sampleNotes
            /// Notes the folders and the list still name, but that answer 404 when read: deleted meanwhile.
            var deletedNoteIDs: Set<String> = []

            /// A vault whose Knowledge holds no folder.
            static let empty = Knowledge(folders: [], notes: [])

            static let sampleFolders = [
                KnowledgeFolderRecord(id: "home", name: "Home", lists: [KnowledgeEntry(id: "books", title: "Books read")]),
                KnowledgeFolderRecord(id: "travel", name: "Travel", lists: [KnowledgeEntry(id: "restaurants", title: "Restaurants")]),
                KnowledgeFolderRecord(id: "health", name: "Health"),
            ]

            /// Every block a note can hold (research R6), an empty note and a very long one.
            static let sampleNotes = [
                note("paint", "Paint colours", folder: "home", day: 3, body: everyBlock),
                note("empty", "Empty note", folder: "home", day: 2, body: nil),
                note("long", "Trip journal", folder: "travel", day: 1, body: longText),
                note("lisbon", "Lisbon", folder: "travel", day: 5, body: "Pastéis de nata at **Manteigaria**."),
            ]

            static let everyBlock = """
            # Kitchen
            The walls are *Farrow & Ball* **Hague Blue**, with `No. 30` on the ceiling.

            ## Rooms
            - Living room
              - North wall
            - Bedroom

            1. Sand
            2. Paint

            ### Still to do
            - [ ] Buy brushes
            - [x] Pick the colour

            > Paint in the morning, the light is better.

            ```
            ratio = 1:3
            ```

            ---

            | Room | Colour |
            |---|---|
            | Kitchen | Blue |

            <b>Raw HTML</b> stays text. ![Swatch](https://example.com/swatch.png)

            [The shop](https://www.farrow-ball.com) and [not a link](javascript:alert(1)).
            """

            /// About 60,000 characters.
            static let longText = (1 ... 700).map { "## Day \($0)\nWe walked along the river and ate by the water, then slept early.\n" }
                .joined(separator: "\n")

            static func note(_ id: String, _ title: String, folder: String, day: Int, body: String?) -> KnowledgeNote {
                let folderName = sampleFolders.first { $0.id == folder }?.name ?? folder
                return KnowledgeNote(
                    id: id, title: title, folderID: folder, folderName: folderName,
                    createdAt: Date(timeIntervalSince1970: 1_800_000_000),
                    updatedAt: Date(timeIntervalSince1970: 1_800_000_000 + TimeInterval(day) * 86400),
                    body: body
                )
            }
        }

        /// The folders, the notes or one note of a vault, answered here; nil for any other route.
        /// `route` is what follows `/api/v1/vaults`.
        func knowledge(_ request: Request, route: String, settings: Settings) -> Answer? {
            let parts = route.split(separator: "/").map(String.init)
            guard request.method == "GET", parts.count >= 3, parts[1] == "knowledge" else { return nil }
            guard request.headers["Authorization"]?.hasPrefix("Bearer ") == true else {
                return .json(401, #"{"message":"Unauthenticated."}"#)
            }
            guard !settings.goneVaultIDs.contains(parts[0]), settings.vaults.contains(where: { $0.id == parts[0] }) else {
                return Self.notFound
            }
            let knowledge = settings.knowledge
            switch (parts[2], parts.count) {
            case ("folders", 3):
                let rows = knowledge.folders.enumerated().map { index, folder in
                    Self.json(folder, position: index + 1, notes: knowledge.notes.filter { $0.folderID == folder.id })
                }
                return .json(200, #"{"data":[\#(rows.joined(separator: ","))]}"#)
            case ("notes", 3):
                let notes = knowledge.notes.sorted { $0.title < $1.title }
                return .json(200, #"{"data":[\#(notes.map { Self.json($0, withBody: false) }.joined(separator: ","))]}"#)
            case ("notes", 4):
                guard !knowledge.deletedNoteIDs.contains(parts[3]), let note = knowledge.notes.first(where: { $0.id == parts[3] }) else {
                    return Self.notFound
                }
                return .json(200, #"{"data":\#(Self.json(note, withBody: true))}"#)
            default:
                return Self.notFound
            }
        }

        private static func json(_ folder: KnowledgeFolderRecord, position: Int, notes: [KnowledgeNote]) -> String {
            let entries = notes.map { #"{"id":"\#($0.id)","title":\#(text($0.title))}"# }.joined(separator: ",")
            let lists = folder.lists.map { #"{"id":"\#($0.id)","title":\#(text($0.title))}"# }.joined(separator: ",")
            return #"""
            {"type":"knowledge_folder","id":"\#(folder.id)","attributes":{"name":\#(text(folder.name)),"position":\#(position),\#
            "note_count":\#(notes.count),"list_count":\#(folder.lists.count),\#
            "notes":[\#(entries)],"lists":[\#(lists)],"created_at":1800000000,"updated_at":null},\#
            "links":{"web":"https://monica.test/vaults/v/knowledge"}}
            """#
        }

        private static func json(_ note: KnowledgeNote, withBody: Bool) -> String {
            let updatedAt = note.updatedAt.map { String(Int($0.timeIntervalSince1970)) } ?? "null"
            let body = withBody ? #""body":\#(note.body.map(text) ?? "null"),"headings":[],"# : ""
            return #"""
            {"type":"knowledge_note","id":"\#(note.id)","attributes":{"title":\#(text(note.title)),\#(body)\#
            "folder":{"id":"\#(note.folderID)","name":\#(text(note.folderName))},\#
            "created_at":\#(Int(note.createdAt.timeIntervalSince1970)),"updated_at":\#(updatedAt)},\#
            "links":{"self":"https://monica.test/api/v1/knowledge/notes/\#(note.id)","web":"https://monica.test/knowledge"}}
            """#
        }
    }
#endif
