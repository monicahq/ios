// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import SwiftData

/// Version 5: the parts of the contacts' pages opened, one record per part
/// (`specs/009-contact-view`). The models of version 4 are unchanged.
enum OfflineSchemaV5: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(5, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [
            OfflineSchemaV1.CopyInfo.self, OfflineSchemaV1.Freshness.self, OfflineSchemaV2.CachedVault.self,
            OfflineSchemaV3.CachedDashboardSection.self, OfflineSchemaV4.CachedContact.self, CachedContactPart.self,
        ]
    }

    /// One part of a contact's page as the instance last answered it, with the five sync fields
    /// every record carries. Never edited here and replaced whole, so kept as JSON
    /// (`specs/009-contact-view/research.md`, R6).
    @Model
    final class CachedContactPart {
        @Attribute(.unique) var localID: UUID
        /// Always nil: a part has no id on the instance.
        var serverID: String?
        var syncState: SyncState
        /// The contact's `updated_at` for the `contact` part; nil for the others, which the instance
        /// computes.
        var serverUpdatedAt: Date?
        /// When the instance answered it: the part's "Last updated".
        var syncedAt: Date
        var vaultID: String
        var contactID: String
        /// A `ContactPart`.
        var part: String
        /// The part's `ContactPartContent`, as JSON.
        var content: Data

        init(vaultID: String, contactID: String, part: String, content: Data, serverUpdatedAt: Date?, syncedAt: Date) {
            localID = UUID()
            serverID = nil
            syncState = .synced
            self.serverUpdatedAt = serverUpdatedAt
            self.syncedAt = syncedAt
            self.vaultID = vaultID
            self.contactID = contactID
            self.part = part
            self.content = content
        }
    }
}
