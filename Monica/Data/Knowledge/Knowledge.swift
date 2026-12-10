// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// A note or a list named by a folder: its id and its title. See
/// `specs/020-knowledge-folders-notes/data-model.md`.
struct KnowledgeEntry: Hashable, Codable, Sendable {
    let id: String
    let title: String
}

/// A folder of a vault's Knowledge, as `GET /knowledge/folders` describes it. Folders are flat.
struct KnowledgeFolder: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    /// Where it stands among the vault's folders, from 1.
    let position: Int
    /// Its notes and lists, in no promised order.
    let notes: [KnowledgeEntry]
    let lists: [KnowledgeEntry]
}

/// A note as `GET /knowledge/notes` lists it, without its text.
struct KnowledgeNoteSummary: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let folderID: String
    let createdAt: Date
    /// Nil when the instance does not say.
    let updatedAt: Date?

    /// When it was last edited, as the web counts it.
    var editedAt: Date {
        updatedAt ?? createdAt
    }
}

/// One note read on its own, with its text.
struct KnowledgeNote: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let title: String
    let folderID: String
    let folderName: String
    let createdAt: Date
    let updatedAt: Date?
    /// Its Markdown exactly as written; nil or blank for an empty note.
    let body: String?

    var editedAt: Date {
        updatedAt ?? createdAt
    }
}

// MARK: Decoding

/// A value that decodes to nil instead of throwing: a note or list of a folder that cannot be read
/// is dropped rather than failing the folder.
struct Optionally<Value: Decodable & Sendable>: Decodable, Sendable {
    let value: Value?

    init(from decoder: any Decoder) throws {
        value = try? Value(from: decoder)
    }
}

/// A folder as the API writes it: `{"type":"knowledge_folder","id":"…","attributes":{…}}`.
struct KnowledgeFolderResource: Decodable, Sendable {
    let folder: KnowledgeFolder

    private enum CodingKeys: String, CodingKey {
        case id, attributes
    }

    private struct Attributes: Decodable {
        let name: String
        let position: Int
        let notes: [Optionally<KnowledgeEntry>]?
        let lists: [Optionally<KnowledgeEntry>]?
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let attributes = try container.decode(Attributes.self, forKey: .attributes)
        folder = try KnowledgeFolder(
            id: container.decode(String.self, forKey: .id),
            name: attributes.name,
            position: attributes.position,
            notes: (attributes.notes ?? []).compactMap(\.value),
            lists: (attributes.lists ?? []).compactMap(\.value)
        )
    }
}

/// A note's `attributes`, as the API writes them.
private struct KnowledgeNoteAttributes: Decodable {
    struct Folder: Decodable {
        let id: String
        let name: String
    }

    let title: String
    let body: String?
    let folder: Folder
    let createdAt: TimeInterval
    let updatedAt: TimeInterval?

    enum CodingKeys: String, CodingKey {
        case title, body, folder
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

/// A note as the API writes it, in the list (without `body`) or on its own.
struct KnowledgeNoteResource: Decodable, Sendable {
    let summary: KnowledgeNoteSummary
    let note: KnowledgeNote

    private enum CodingKeys: String, CodingKey {
        case id, attributes
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let id = try container.decode(String.self, forKey: .id)
        let attributes = try container.decode(KnowledgeNoteAttributes.self, forKey: .attributes)
        let createdAt = Date(timeIntervalSince1970: attributes.createdAt)
        let updatedAt = attributes.updatedAt.map { Date(timeIntervalSince1970: $0) }
        summary = KnowledgeNoteSummary(
            id: id, title: attributes.title, folderID: attributes.folder.id, createdAt: createdAt, updatedAt: updatedAt
        )
        note = KnowledgeNote(
            id: id, title: attributes.title, folderID: attributes.folder.id, folderName: attributes.folder.name,
            createdAt: createdAt, updatedAt: updatedAt, body: attributes.body
        )
    }
}
