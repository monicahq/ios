// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import SwiftData
import Testing

/// A copy kept by an earlier version of the app opens in this one, without loss.
@MainActor
struct OfflineMigrationTests {
    private let folder = temporaryCopyFolder()
    private let owner = UUID()
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    /// Writes a store as version 1 of the app did, then lets it go.
    private func writeVersion1() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let schema = Schema(versionedSchema: OfflineSchemaV1.self)
        let container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(schema: schema, url: folder.appending(path: OfflineCopy.storeName))
        )
        let context = ModelContext(container)
        context.insert(OfflineSchemaV1.CopyInfo(owner: owner, lastContactAt: start))
        context.insert(OfflineSchemaV1.Freshness(kind: "vaults", updatedAt: start))
        for (position, name) in ["Personal", "Work"].enumerated() {
            context.insert(OfflineSchemaV1.CachedVault(
                serverID: name.lowercased(),
                syncedAt: start,
                position: position,
                name: name,
                details: nil,
                colour: "#3f5fd0",
                isDefault: position == 0,
                contactCount: 6
            ))
        }
        try context.save()
    }

    @Test func `a copy of version 1 opens with its vaults, without the details it did not keep`() throws {
        try writeVersion1()
        let copy = OfflineCopy(directory: folder, isProtectedDataAvailable: { true })

        copy.open(owner: owner, now: start.addingTimeInterval(60))

        let context = try #require(copy.context)
        let rows = try context.fetch(FetchDescriptor<CachedVault>(sortBy: [SortDescriptor(\.position)]))
        #expect(rows.map(\.name) == ["Personal", "Work"])
        #expect(rows.map(\.contactCount) == [6, 6])
        #expect(rows.allSatisfy { $0.lastVisitedAt == nil && $0.faces == nil && $0.upcomingReminderCount == nil })
        #expect(try context.fetchCount(FetchDescriptor<Freshness>()) == 1)
    }

    @Test func `a vault of version 1 reads back as the card from before`() throws {
        try writeVersion1()
        let harness = Harness()
        let copy = OfflineCopy(directory: folder, isProtectedDataAvailable: { true })
        copy.open(owner: owner, now: start.addingTimeInterval(60))
        let repository = VaultRepository(sessionManager: harness.sessionManager, offlineCopy: copy)

        let cached = try #require(repository.cachedVaults())

        #expect(cached.value.map(\.name) == ["Personal", "Work"])
        #expect(cached.value.allSatisfy { $0.faces == nil && $0.lastVisitedAt == nil && $0.upcomingReminderCount == nil })
        #expect(cached.updatedAt == start)
    }

    @Test func `the new details are kept once the copy is of version 2`() throws {
        try writeVersion1()
        let copy = OfflineCopy(directory: folder, isProtectedDataAvailable: { true })
        copy.open(owner: owner, now: start.addingTimeInterval(60))
        let row = try #require(try copy.context?.fetch(FetchDescriptor<CachedVault>()).first)

        row.faces = [CachedFace(id: "pam", name: "Pam Beesly")]
        row.upcomingReminderCount = 2
        copy.save()
        let reopened = OfflineCopy(directory: folder, isProtectedDataAvailable: { true })
        reopened.open(owner: owner, now: start.addingTimeInterval(120))

        let rows = try #require(try reopened.context?.fetch(FetchDescriptor<CachedVault>()))
        #expect(rows.contains { $0.faces == [CachedFace(id: "pam", name: "Pam Beesly")] && $0.upcomingReminderCount == 2 })
    }

    /// Writes a store as version 2 of the app did (vaults with their faces), then lets it go.
    private func writeVersion2() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let schema = Schema(versionedSchema: OfflineSchemaV2.self)
        let container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(schema: schema, url: folder.appending(path: OfflineCopy.storeName))
        )
        let context = ModelContext(container)
        context.insert(OfflineSchemaV1.CopyInfo(owner: owner, lastContactAt: start))
        context.insert(OfflineSchemaV1.Freshness(kind: "vaults", updatedAt: start))
        context.insert(OfflineSchemaV2.CachedVault(
            serverID: "personal",
            syncedAt: start,
            position: 0,
            name: "Personal",
            details: nil,
            colour: "#3f5fd0",
            isDefault: true,
            contactCount: 6,
            faces: [OfflineSchemaV2.CachedFace(id: "pam", name: "Pam Beesly")],
            upcomingReminderCount: 2
        ))
        try context.save()
    }

    @Test func `a copy of version 2 opens with its vaults intact and no dashboard yet`() throws {
        try writeVersion2()
        let copy = OfflineCopy(directory: folder, isProtectedDataAvailable: { true })

        copy.open(owner: owner, now: start.addingTimeInterval(60))

        let context = try #require(copy.context)
        let rows = try context.fetch(FetchDescriptor<CachedVault>())
        #expect(rows.map(\.name) == ["Personal"])
        #expect(rows.first?.faces == [CachedFace(id: "pam", name: "Pam Beesly")])
        #expect(rows.first?.upcomingReminderCount == 2)
        #expect(try context.fetchCount(FetchDescriptor<CachedDashboardSection>()) == 0)
    }

    private func writeVersion3() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let schema = Schema(versionedSchema: OfflineSchemaV3.self)
        let container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(schema: schema, url: folder.appending(path: OfflineCopy.storeName))
        )
        let context = ModelContext(container)
        context.insert(OfflineSchemaV1.CopyInfo(owner: owner, lastContactAt: start))
        context.insert(OfflineSchemaV1.Freshness(kind: "vaults", updatedAt: start))
        context.insert(OfflineSchemaV2.CachedVault(
            serverID: "personal",
            syncedAt: start,
            position: 0,
            name: "Personal",
            details: nil,
            colour: "#3f5fd0",
            isDefault: true,
            contactCount: 6,
            faces: [OfflineSchemaV2.CachedFace(id: "pam", name: "Pam Beesly")],
            upcomingReminderCount: 2
        ))
        context.insert(OfflineSchemaV3.CachedDashboardSection(
            vaultID: "personal", kind: "timeline", count: 4, entries: Data("{}".utf8), syncedAt: start
        ))
        try context.save()
    }

    @Test func `a copy of version 3 opens with its vaults and dashboard intact and no people yet`() throws {
        try writeVersion3()
        let copy = OfflineCopy(directory: folder, isProtectedDataAvailable: { true })

        copy.open(owner: owner, now: start.addingTimeInterval(60))

        let context = try #require(copy.context)
        #expect(try context.fetch(FetchDescriptor<CachedVault>()).map(\.name) == ["Personal"])
        #expect(try context.fetch(FetchDescriptor<CachedDashboardSection>()).map(\.count) == [4])
        #expect(try context.fetchCount(FetchDescriptor<Freshness>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<CachedContact>()) == 0)
    }

    /// Writes a store as version 4 of the app did, then lets it go.
    private func writeVersion4() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let schema = Schema(versionedSchema: OfflineSchemaV4.self)
        let container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(schema: schema, url: folder.appending(path: OfflineCopy.storeName))
        )
        let context = ModelContext(container)
        context.insert(OfflineSchemaV1.CopyInfo(owner: owner, lastContactAt: start))
        context.insert(OfflineSchemaV1.Freshness(kind: "vaults", updatedAt: start))
        context.insert(OfflineSchemaV2.CachedVault(
            serverID: "personal", syncedAt: start, position: 0, name: "Personal", details: nil,
            colour: "#3f5fd0", isDefault: true, contactCount: 6
        ))
        context.insert(OfflineSchemaV3.CachedDashboardSection(
            vaultID: "personal", kind: "timeline", count: 4, entries: Data("{}".utf8), syncedAt: start
        ))
        context.insert(OfflineSchemaV4.CachedContact(
            ContactRow(
                id: "pam", name: "Pam Beesly", nickname: nil, isFavourite: false, isPartial: false, isMe: false,
                detail: nil, lastSpoke: nil, hasPhoto: false
            ),
            vaultID: "personal",
            at: start
        ))
        try context.save()
    }

    @Test func `a copy of version 4 opens with its vaults, dashboard and people intact and no contact page yet`() throws {
        try writeVersion4()
        let copy = OfflineCopy(directory: folder, isProtectedDataAvailable: { true })

        copy.open(owner: owner, now: start.addingTimeInterval(60))

        let context = try #require(copy.context)
        #expect(try context.fetch(FetchDescriptor<CachedVault>()).map(\.name) == ["Personal"])
        #expect(try context.fetch(FetchDescriptor<CachedDashboardSection>()).map(\.count) == [4])
        #expect(try context.fetch(FetchDescriptor<CachedContact>()).map(\.name) == ["Pam Beesly"])
        #expect(try context.fetchCount(FetchDescriptor<CachedContactPart>()) == 0)
    }

    /// Writes a store as version 5 of the app did, then lets it go.
    private func writeVersion5() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let schema = Schema(versionedSchema: OfflineSchemaV5.self)
        let container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(schema: schema, url: folder.appending(path: OfflineCopy.storeName))
        )
        let context = ModelContext(container)
        context.insert(OfflineSchemaV1.CopyInfo(owner: owner, lastContactAt: start))
        context.insert(OfflineSchemaV2.CachedVault(
            serverID: "personal", syncedAt: start, position: 0, name: "Personal", details: nil,
            colour: "#3f5fd0", isDefault: true, contactCount: 6
        ))
        context.insert(OfflineSchemaV5.CachedContactPart(
            vaultID: "personal", contactID: "pam", part: "contact", content: Data("{}".utf8), serverUpdatedAt: nil, syncedAt: start
        ))
        try context.save()
    }

    @Test func `a copy of version 5 opens with its vaults and contact pages intact and no profile yet`() throws {
        try writeVersion5()
        let copy = OfflineCopy(directory: folder, isProtectedDataAvailable: { true })

        copy.open(owner: owner, now: start.addingTimeInterval(60))

        let context = try #require(copy.context)
        #expect(try context.fetch(FetchDescriptor<CachedVault>()).map(\.name) == ["Personal"])
        #expect(try context.fetch(FetchDescriptor<CachedContactPart>()).map(\.contactID) == ["pam"])
        #expect(try context.fetchCount(FetchDescriptor<CachedProfile>()) == 0)
    }

    /// Writes a store as version 6 of the app did, then lets it go.
    private func writeVersion6() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let schema = Schema(versionedSchema: OfflineSchemaV6.self)
        let container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(schema: schema, url: folder.appending(path: OfflineCopy.storeName))
        )
        let context = ModelContext(container)
        context.insert(OfflineSchemaV1.CopyInfo(owner: owner, lastContactAt: start))
        context.insert(OfflineSchemaV6.CachedProfile(content: Data("{}".utf8), serverUpdatedAt: nil, syncedAt: start))
        try context.save()
    }

    @Test func `a copy of version 6 opens with its profile intact and no part of the logs yet`() throws {
        try writeVersion6()
        let copy = OfflineCopy(directory: folder, isProtectedDataAvailable: { true })

        copy.open(owner: owner, now: start.addingTimeInterval(60))

        let context = try #require(copy.context)
        #expect(try context.fetchCount(FetchDescriptor<CachedProfile>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<CachedAccountPart>()) == 0)
    }

    @Test func `a part of the logs is kept, read back and erased with the copy`() throws {
        let copy = OfflineCopy(directory: folder, isProtectedDataAvailable: { true })
        copy.open(owner: owner, now: start)
        let context = try #require(copy.context)
        context.insert(CachedAccountPart(part: "email:42", serverID: "42", content: Data("{}".utf8), syncedAt: start))
        copy.save()

        let kept = try context.fetch(FetchDescriptor<CachedAccountPart>())
        #expect(kept.map(\.part) == ["email:42"])
        #expect(kept.map(\.serverID) == ["42"])
        #expect(kept.map(\.syncState) == [.synced])
        #expect(kept.map(\.readAt) == [start])

        copy.erase()
        copy.open(owner: owner, now: start)
        #expect(try copy.context?.fetchCount(FetchDescriptor<CachedAccountPart>()) == 0)
    }
}
