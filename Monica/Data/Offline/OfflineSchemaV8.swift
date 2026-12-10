// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import SwiftData

/// Version 8: the folders and notes of each vault's Knowledge, one record each
/// (`specs/020-knowledge-folders-notes`, research R3). The models of version 7 are unchanged.
enum OfflineSchemaV8: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(8, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [
            OfflineSchemaV1.CopyInfo.self, OfflineSchemaV1.Freshness.self, OfflineSchemaV2.CachedVault.self,
            OfflineSchemaV3.CachedDashboardSection.self, OfflineSchemaV4.CachedContact.self,
            OfflineSchemaV5.CachedContactPart.self, OfflineSchemaV6.CachedProfile.self, OfflineSchemaV7.CachedAccountPart.self,
            CachedKnowledgeFolder.self, CachedKnowledgeNote.self,
        ]
    }

    /// A folder of a vault's Knowledge as the instance last answered it, with the five sync fields
    /// every record carries. A record, not a JSON part: folders are what the person will rename and
    /// add next.
    @Model
    final class CachedKnowledgeFolder {
        @Attribute(.unique) var localID: UUID
        var serverID: String?
        var syncState: SyncState
        var serverUpdatedAt: Date?
        var syncedAt: Date
        var vaultID: String
        /// Its index in the last answer.
        var position: Int
        var name: String
        /// Its lists' ids and titles (`[KnowledgeEntry]`) as JSON: lists are not records of the app yet.
        var lists: Data

        init(serverID: String, vaultID: String, position: Int, name: String, lists: Data, syncedAt: Date) {
            localID = UUID()
            self.serverID = serverID
            syncState = .synced
            serverUpdatedAt = nil
            self.syncedAt = syncedAt
            self.vaultID = vaultID
            self.position = position
            self.name = name
            self.lists = lists
        }
    }

    /// A note of a vault's Knowledge as the instance last answered it, with the five sync fields
    /// every record carries. Its text is kept once the note was read on its own.
    @Model
    final class CachedKnowledgeNote {
        @Attribute(.unique) var localID: UUID
        var serverID: String?
        var syncState: SyncState
        /// The note's `updated_at`.
        var serverUpdatedAt: Date?
        var syncedAt: Date
        var vaultID: String
        var folderID: String
        var title: String
        var createdAt: Date
        /// Set when the note was read on its own.
        var folderName: String?
        /// Its Markdown, set when the note was read on its own; kept when the list refreshes the row.
        var body: String?
        /// When its text was last read: the note screen's "Last updated"; nil when never read.
        var bodySyncedAt: Date?

        init(serverID: String, vaultID: String, folderID: String, title: String, createdAt: Date, serverUpdatedAt: Date?, syncedAt: Date) {
            localID = UUID()
            self.serverID = serverID
            syncState = .synced
            self.serverUpdatedAt = serverUpdatedAt
            self.syncedAt = syncedAt
            self.vaultID = vaultID
            self.folderID = folderID
            self.title = title
            self.createdAt = createdAt
        }
    }
}
