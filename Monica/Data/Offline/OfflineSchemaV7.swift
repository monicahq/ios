// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import SwiftData

/// Version 7: the parts of the account's Logs page, one record per part
/// (`specs/019-account-logs`, research R3). The models of version 6 are unchanged.
enum OfflineSchemaV7: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(7, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [
            OfflineSchemaV1.CopyInfo.self, OfflineSchemaV1.Freshness.self, OfflineSchemaV2.CachedVault.self,
            OfflineSchemaV3.CachedDashboardSection.self, OfflineSchemaV4.CachedContact.self,
            OfflineSchemaV5.CachedContactPart.self, OfflineSchemaV6.CachedProfile.self, CachedAccountPart.self,
        ]
    }

    /// One part of the Logs page as the instance last answered it: the first page of Activity
    /// (`activity`), the most recent emails (`emails`), or one email read with its copy
    /// (`email:<id>`). With the five sync fields every record carries; never edited and replaced
    /// whole, so kept as JSON.
    @Model
    final class CachedAccountPart {
        @Attribute(.unique) var localID: UUID
        /// The email's id for an `email:<id>` part; nil for the others.
        var serverID: String?
        var syncState: SyncState
        /// Always nil: the instance gives no modification time for these records.
        var serverUpdatedAt: Date?
        /// When the instance answered it: the part's "Last updated".
        var syncedAt: Date
        @Attribute(.unique) var part: String
        /// A `KeptActivity`, `KeptEmails` or `EmailSent`, as JSON.
        var content: Data
        /// When an email's copy was last shown: the least recently read goes first past the limit.
        var readAt: Date

        init(part: String, serverID: String?, content: Data, syncedAt: Date) {
            localID = UUID()
            self.serverID = serverID
            syncState = .synced
            serverUpdatedAt = nil
            self.syncedAt = syncedAt
            self.part = part
            self.content = content
            readAt = syncedAt
        }
    }
}
