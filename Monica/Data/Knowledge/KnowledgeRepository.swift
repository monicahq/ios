// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import SwiftData

/// The single source of truth for a vault's Knowledge: its folders and notes, read through the API
/// and never written here. What the instance answers is kept in the offline copy, one record per
/// folder and per note, a note's text once it was read. See
/// `specs/020-knowledge-folders-notes/research.md`, R2 and R3.
@MainActor
final class KnowledgeRepository {
    private let sessionManager: SessionManager
    private let offlineCopy: OfflineCopy
    private let now: () -> Date

    init(sessionManager: SessionManager, offlineCopy: OfflineCopy, now: @escaping () -> Date = Date.init) {
        self.sessionManager = sessionManager
        self.offlineCopy = offlineCopy
        self.now = now
    }

    // MARK: The instance

    /// Every folder of the vault with its notes and lists, the folders and the notes asked at the
    /// same time and joined (research R1). Kept for offline reading.
    func contents(vaultID: String, locale: Locale = .current) async throws(ApiError) -> KnowledgeContents {
        let base = Self.base(vaultID)
        async let folderAnswer: Result<ApiList<KnowledgeFolderResource>, ApiError> = result(base + "/folders")
        async let noteAnswer: Result<ApiList<KnowledgeNoteResource>, ApiError> = result(base + "/notes")
        let folders = try await folderAnswer.get().items.map(\.folder)
        let notes = try await noteAnswer.get().items.map(\.summary)
        keep(folders: folders, notes: notes, vaultID: vaultID)
        return knowledgeContents(folders: folders, notes: notes, locale: locale)
    }

    /// One note with its text, kept for offline reading. A note the instance no longer has (404) is
    /// removed from the copy.
    func note(vaultID: String, noteID: String) async throws(ApiError) -> KnowledgeNote {
        let path = Self.base(vaultID) + "/notes/" + Self.encoded(noteID)
        do {
            let answer: ApiDocument<KnowledgeNoteResource> = try await result(path).get()
            keep(answer.data.note, vaultID: vaultID)
            return answer.data.note
        } catch .notFound {
            if let row = noteRow(id: noteID, vaultID: vaultID) {
                offlineCopy.context?.delete(row)
                offlineCopy.save()
            }
            throw .notFound
        }
    }

    // MARK: The offline copy

    /// The vault's Knowledge as the instance last answered it; nil when none was kept.
    func cachedContents(vaultID: String, locale: Locale = .current) -> Cached<KnowledgeContents>? {
        guard let context = offlineCopy.context,
              let freshness = try? context.fetch(freshness(vaultID)).first,
              let folderRows = try? context.fetch(FetchDescriptor<CachedKnowledgeFolder>(
                  predicate: #Predicate { $0.vaultID == vaultID }, sortBy: [SortDescriptor(\.position)]
              )),
              let noteRows = try? context.fetch(FetchDescriptor<CachedKnowledgeNote>(predicate: #Predicate { $0.vaultID == vaultID }))
        else { return nil }
        let folders = folderRows.map { row in
            KnowledgeFolder(
                id: row.serverID ?? row.localID.uuidString,
                name: row.name,
                position: row.position,
                notes: noteRows.filter { $0.folderID == row.serverID }.map { KnowledgeEntry(id: $0.noteID, title: $0.title) },
                lists: (try? JSONDecoder().decode([KnowledgeEntry].self, from: row.lists)) ?? []
            )
        }
        let notes = noteRows.map { row in
            KnowledgeNoteSummary(
                id: row.noteID,
                title: row.title,
                folderID: row.folderID,
                createdAt: row.createdAt,
                updatedAt: row.serverUpdatedAt
            )
        }
        return Cached(value: knowledgeContents(folders: folders, notes: notes, locale: locale), updatedAt: freshness.updatedAt)
    }

    /// A note read before, with its text, as the instance answered it; nil when its text was never read.
    func cachedNote(vaultID: String, noteID: String) -> Cached<KnowledgeNote>? {
        guard let row = noteRow(id: noteID, vaultID: vaultID), let bodySyncedAt = row.bodySyncedAt else { return nil }
        let note = KnowledgeNote(
            id: row.noteID, title: row.title, folderID: row.folderID, folderName: row.folderName ?? "",
            createdAt: row.createdAt, updatedAt: row.serverUpdatedAt, body: row.body
        )
        return Cached(value: note, updatedAt: bodySyncedAt)
    }

    /// Removes the vault's Knowledge from the copy: the vault no longer exists.
    func forget(vaultID: String) {
        guard let context = offlineCopy.context else { return }
        try? context.delete(model: CachedKnowledgeFolder.self, where: #Predicate { $0.vaultID == vaultID })
        try? context.delete(model: CachedKnowledgeNote.self, where: #Predicate { $0.vaultID == vaultID })
        for row in (try? context.fetch(freshness(vaultID))) ?? [] {
            context.delete(row)
        }
        offlineCopy.save()
    }

    /// Makes the copy of the vault's folders and notes what the instance just answered, leaving any
    /// record with a change waiting untouched. A note keeps the text read before.
    private func keep(folders: [KnowledgeFolder], notes: [KnowledgeNoteSummary], vaultID: String) {
        guard let context = offlineCopy.context,
              let folderRows = try? context.fetch(FetchDescriptor<CachedKnowledgeFolder>(predicate: #Predicate { $0.vaultID == vaultID })),
              let noteRows = try? context.fetch(FetchDescriptor<CachedKnowledgeNote>(predicate: #Predicate { $0.vaultID == vaultID }))
        else { return }
        let date = now()
        keep(folders, rows: folderRows, vaultID: vaultID, date: date, in: context)
        // Only the notes the folders hold: the folders answer is the structure.
        let folderIDs = Set(folders.map(\.id))
        keep(notes.filter { folderIDs.contains($0.folderID) }, rows: noteRows, vaultID: vaultID, date: date, in: context)
        if let freshness = try? context.fetch(freshness(vaultID)).first {
            freshness.updatedAt = date
        } else {
            context.insert(Freshness(kind: Self.freshnessKind(vaultID), updatedAt: date))
        }
        offlineCopy.save()
    }

    private func keep(
        _ folders: [KnowledgeFolder], rows: [CachedKnowledgeFolder], vaultID: String, date: Date, in context: ModelContext
    ) {
        let changes = reconcile(existing: rows.map { ($0.serverID, $0.syncState) }, incoming: folders.map(\.id))
        let rowsByID = Dictionary(rows.compactMap { row in row.serverID.map { ($0, row) } }, uniquingKeysWith: { first, _ in first })
        for (position, folder) in folders.enumerated() {
            let lists = (try? JSONEncoder().encode(folder.lists)) ?? Data("[]".utf8)
            if changes.update.contains(folder.id), let row = rowsByID[folder.id] {
                row.position = position
                row.name = folder.name
                row.lists = lists
                row.syncedAt = date
            } else if changes.insert.contains(folder.id) {
                context.insert(CachedKnowledgeFolder(
                    serverID: folder.id, vaultID: vaultID, position: position, name: folder.name, lists: lists, syncedAt: date
                ))
            }
        }
        for id in changes.delete {
            if let row = rowsByID[id] {
                context.delete(row)
            }
        }
    }

    private func keep(
        _ notes: [KnowledgeNoteSummary], rows: [CachedKnowledgeNote], vaultID: String, date: Date, in context: ModelContext
    ) {
        let changes = reconcile(existing: rows.map { ($0.serverID, $0.syncState) }, incoming: notes.map(\.id))
        let rowsByID = Dictionary(rows.compactMap { row in row.serverID.map { ($0, row) } }, uniquingKeysWith: { first, _ in first })
        for note in notes {
            if changes.update.contains(note.id), let row = rowsByID[note.id] {
                row.folderID = note.folderID
                row.title = note.title
                row.createdAt = note.createdAt
                row.serverUpdatedAt = note.updatedAt
                row.syncedAt = date
            } else if changes.insert.contains(note.id) {
                context.insert(CachedKnowledgeNote(
                    serverID: note.id, vaultID: vaultID, folderID: note.folderID, title: note.title,
                    createdAt: note.createdAt, serverUpdatedAt: note.updatedAt, syncedAt: date
                ))
            }
        }
        for id in changes.delete {
            if let row = rowsByID[id] {
                context.delete(row)
            }
        }
    }

    /// Keeps one note read on its own, with its text.
    private func keep(_ note: KnowledgeNote, vaultID: String) {
        guard let context = offlineCopy.context else { return }
        let date = now()
        let row: CachedKnowledgeNote
        if let existing = noteRow(id: note.id, vaultID: vaultID) {
            guard existing.syncState == .synced else { return }
            row = existing
        } else {
            row = CachedKnowledgeNote(
                serverID: note.id, vaultID: vaultID, folderID: note.folderID, title: note.title,
                createdAt: note.createdAt, serverUpdatedAt: note.updatedAt, syncedAt: date
            )
            context.insert(row)
        }
        row.folderID = note.folderID
        row.title = note.title
        row.createdAt = note.createdAt
        row.serverUpdatedAt = note.updatedAt
        row.syncedAt = date
        row.folderName = note.folderName
        row.body = note.body
        row.bodySyncedAt = date
        offlineCopy.save()
    }

    private func noteRow(id: String, vaultID: String) -> CachedKnowledgeNote? {
        var descriptor = FetchDescriptor<CachedKnowledgeNote>(predicate: #Predicate { $0.serverID == id && $0.vaultID == vaultID })
        descriptor.fetchLimit = 1
        return try? offlineCopy.context?.fetch(descriptor).first
    }

    private func freshness(_ vaultID: String) -> FetchDescriptor<Freshness> {
        let kind = Self.freshnessKind(vaultID)
        return FetchDescriptor<Freshness>(predicate: #Predicate { $0.kind == kind })
    }

    // MARK: Private

    private static func freshnessKind(_ vaultID: String) -> String {
        "knowledge:\(vaultID)"
    }

    private static func encoded(_ id: String) -> String {
        id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
    }

    private static func base(_ vaultID: String) -> String {
        "/api/v1/vaults/\(encoded(vaultID))/knowledge"
    }

    /// The answer to `GET path`, as a result, so two requests can run at the same time.
    private func result<Value: Decodable>(_ path: String) async -> Result<Value, ApiError> {
        let response: MonicaClient.Response
        do {
            response = try await sessionManager.authorized("GET", path)
        } catch {
            return .failure(.failed(error))
        }
        do throws(ApiError) {
            return try .success(response.decoded())
        } catch {
            return .failure(error)
        }
    }
}

private extension CachedKnowledgeNote {
    /// The note's id, as the screens know it.
    var noteID: String {
        serverID ?? localID.uuidString
    }
}
