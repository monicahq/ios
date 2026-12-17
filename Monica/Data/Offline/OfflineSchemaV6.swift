// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import SwiftData

/// Version 6: the signed-in person's profile, one record per copy
/// (`specs/017-settings-menu-profile`, research R4). The models of version 5 are unchanged.
enum OfflineSchemaV6: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(6, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [
            OfflineSchemaV1.CopyInfo.self, OfflineSchemaV1.Freshness.self, OfflineSchemaV2.CachedVault.self,
            OfflineSchemaV3.CachedDashboardSection.self, OfflineSchemaV4.CachedContact.self,
            OfflineSchemaV5.CachedContactPart.self, CachedProfile.self,
        ]
    }

    /// The person as the instance last answered `/api/v1/me`, with the five sync fields every record
    /// carries. Replaced whole at each answer, so kept as JSON. Never the photo: photos are rows of their own
    /// (`OfflineSchemaV9.CachedPhoto`).
    @Model
    final class CachedProfile {
        @Attribute(.unique) var localID: UUID
        /// Always nil: the copy holds one profile, the session's.
        var serverID: String?
        var syncState: SyncState
        /// The person's `updated_at`.
        var serverUpdatedAt: Date?
        /// When the instance answered it: the profile's "Last updated".
        var syncedAt: Date
        /// The `Profile`, as JSON.
        var content: Data

        init(content: Data, serverUpdatedAt: Date?, syncedAt: Date) {
            localID = UUID()
            serverID = nil
            syncState = .synced
            self.serverUpdatedAt = serverUpdatedAt
            self.syncedAt = syncedAt
            self.content = content
        }
    }
}
