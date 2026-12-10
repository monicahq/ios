// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import SwiftData
import Testing

/// A copy kept before Knowledge opens with it, and Knowledge is kept in the copy
/// (`specs/020-knowledge-folders-notes/data-model.md`).
@MainActor
struct OfflineKnowledgeMigrationTests {
    private let folder = temporaryCopyFolder()
    private let owner = UUID()
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    /// Writes a store as version 7 of the app did, then lets it go.
    private func writeVersion7() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let schema = Schema(versionedSchema: OfflineSchemaV7.self)
        let container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(schema: schema, url: folder.appending(path: OfflineCopy.storeName))
        )
        let context = ModelContext(container)
        context.insert(OfflineSchemaV1.CopyInfo(owner: owner, lastContactAt: start))
        context.insert(OfflineSchemaV7.CachedAccountPart(part: "activity", serverID: nil, content: Data("{}".utf8), syncedAt: start))
        try context.save()
    }

    @Test func `a copy of version 7 opens with its logs intact and no Knowledge yet`() throws {
        try writeVersion7()
        let copy = OfflineCopy(directory: folder, isProtectedDataAvailable: { true })

        copy.open(owner: owner, now: start.addingTimeInterval(60))

        let context = try #require(copy.context)
        #expect(try context.fetch(FetchDescriptor<CachedAccountPart>()).map(\.part) == ["activity"])
        #expect(try context.fetchCount(FetchDescriptor<CachedKnowledgeFolder>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<CachedKnowledgeNote>()) == 0)
    }

    @Test func `a Knowledge folder and note are kept, read back and erased with the copy`() throws {
        let copy = OfflineCopy(directory: folder, isProtectedDataAvailable: { true })
        copy.open(owner: owner, now: start)
        let context = try #require(copy.context)
        context.insert(CachedKnowledgeFolder(
            serverID: "f1",
            vaultID: "v1",
            position: 0,
            name: "Home",
            lists: Data("[]".utf8),
            syncedAt: start
        ))
        let note = CachedKnowledgeNote(
            serverID: "n1", vaultID: "v1", folderID: "f1", title: "Paint", createdAt: start, serverUpdatedAt: nil, syncedAt: start
        )
        note.body = "# Kitchen"
        note.bodySyncedAt = start
        context.insert(note)
        copy.save()

        #expect(try context.fetch(FetchDescriptor<CachedKnowledgeFolder>()).map(\.name) == ["Home"])
        let notes = try context.fetch(FetchDescriptor<CachedKnowledgeNote>())
        #expect(notes.map(\.body) == ["# Kitchen"])
        #expect(notes.map(\.syncState) == [.synced])

        copy.erase()
        copy.open(owner: owner, now: start)
        #expect(try copy.context?.fetchCount(FetchDescriptor<CachedKnowledgeFolder>()) == 0)
        #expect(try copy.context?.fetchCount(FetchDescriptor<CachedKnowledgeNote>()) == 0)
    }
}
