// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import SwiftData
import Testing

/// A copy kept before photos were kept opens with it, and photos are kept in the copy
/// (`specs/025-offline-photos/data-model.md`).
@MainActor
struct OfflinePhotosMigrationTests {
    private let folder = temporaryCopyFolder()
    private let owner = UUID()
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    /// Writes a store as version 8 of the app did, then lets it go.
    private func writeVersion8() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let schema = Schema(versionedSchema: OfflineSchemaV8.self)
        let container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(schema: schema, url: folder.appending(path: OfflineCopy.storeName))
        )
        let context = ModelContext(container)
        context.insert(OfflineSchemaV1.CopyInfo(owner: owner, lastContactAt: start))
        context.insert(OfflineSchemaV7.CachedAccountPart(part: "activity", serverID: nil, content: Data("{}".utf8), syncedAt: start))
        try context.save()
    }

    @Test func `a copy of version 8 opens with its rows intact and no photo yet`() throws {
        try writeVersion8()
        let copy = OfflineCopy(directory: folder, isProtectedDataAvailable: { true })

        copy.open(owner: owner, now: start.addingTimeInterval(60))

        let context = try #require(copy.context)
        #expect(try context.fetch(FetchDescriptor<CachedAccountPart>()).map(\.part) == ["activity"])
        #expect(try context.fetchCount(FetchDescriptor<CachedPhoto>()) == 0)
    }

    @Test func `a photo is kept, read back and erased with the copy`() throws {
        let copy = OfflineCopy(directory: folder, isProtectedDataAvailable: { true })
        copy.open(owner: owner, now: start)
        let context = try #require(copy.context)
        context.insert(CachedPhoto(address: "https://monica.test/photo", kind: "face", content: Data([1, 2]), syncedAt: start))
        copy.save()

        let rows = try context.fetch(FetchDescriptor<CachedPhoto>())
        #expect(rows.map(\.content) == [Data([1, 2])])
        #expect(rows.first?.syncState == .synced)

        copy.erase()
        copy.open(owner: owner, now: start)
        #expect(try copy.context?.fetchCount(FetchDescriptor<CachedPhoto>()) == 0)
    }
}
