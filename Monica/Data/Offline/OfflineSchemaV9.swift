// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import SwiftData

/// Version 9: the photos shown, one record each (`specs/025-offline-photos`, research R1). The models
/// of version 8 are unchanged.
enum OfflineSchemaV9: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(9, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [
            OfflineSchemaV1.CopyInfo.self, OfflineSchemaV1.Freshness.self, OfflineSchemaV2.CachedVault.self,
            OfflineSchemaV3.CachedDashboardSection.self, OfflineSchemaV4.CachedContact.self,
            OfflineSchemaV5.CachedContactPart.self, OfflineSchemaV6.CachedProfile.self, OfflineSchemaV7.CachedAccountPart.self,
            OfflineSchemaV8.CachedKnowledgeFolder.self, OfflineSchemaV8.CachedKnowledgeNote.self, CachedPhoto.self,
        ]
    }

    /// A photo as the instance served it, with the five sync fields every record carries. Never
    /// edited on the phone, so always synced and without a version of the instance's.
    @Model
    final class CachedPhoto {
        @Attribute(.unique) var localID: UUID
        /// The photo's address on the instance, one row per address.
        var serverID: String?
        var syncState: SyncState
        /// The photo endpoint gives no version: always nil.
        var serverUpdatedAt: Date?
        /// When the instance served it, by the phone's clock.
        var syncedAt: Date
        /// A `PhotoKind` raw value: `face` or `picture`.
        var kind: String
        /// The bytes as served.
        var content: Data

        init(address: String, kind: String, content: Data, syncedAt: Date) {
            localID = UUID()
            serverID = address
            syncState = .synced
            serverUpdatedAt = nil
            self.syncedAt = syncedAt
            self.kind = kind
            self.content = content
        }
    }
}
