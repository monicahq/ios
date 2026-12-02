import Foundation
import SwiftData

/// Every model of the offline copy, in one store: erasing the store erases them all, so no feature
/// erases its own (constitution, principle VIII). A store has shipped, so a change to a model adds
/// a new schema version (the latest is `OfflineSchema`) and a stage to `OfflineMigrationPlan`;
/// earlier versions stay here unchanged, for the migration to read stores written with them.
/// See `specs/004-offline-reading/data-model.md`, `specs/005-vaults-list-details/data-model.md` and
/// `specs/006-vault-dashboard/data-model.md`.
///
/// Version 1: the list of vaults (`specs/004-offline-reading`). Frozen.
enum OfflineSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(1, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [CopyInfo.self, Freshness.self, CachedVault.self]
    }

    /// The store's one row: which session it belongs to, and when the instance last answered.
    @Model
    final class CopyInfo {
        var owner: UUID
        /// Saved at most once an hour; more than 30 days old, the copy is erased.
        var lastContactAt: Date

        init(owner: UUID, lastContactAt: Date) {
            self.owner = owner
            self.lastContactAt = lastContactAt
        }
    }

    /// When the instance last answered a whole list. A list without this row has no copy.
    @Model
    final class Freshness {
        /// `vaults` today; later `contacts:<vault id>` and so on.
        @Attribute(.unique) var kind: String
        var updatedAt: Date

        init(kind: String, updatedAt: Date) {
            self.kind = kind
            self.updatedAt = updatedAt
        }
    }

    /// A vault as the instance last answered it, with the five sync fields every record carries.
    @Model
    final class CachedVault {
        /// Its identity on the phone, which a record created offline will have before the instance
        /// knows it.
        @Attribute(.unique) var localID: UUID
        /// The instance's id; nil only for a record created offline and not sent yet. Unique by the
        /// refresh rule rather than by the store, which would treat two nils as a clash.
        var serverID: String?
        var syncState: SyncState
        /// The instance's `updated_at`, to notice later that the instance changed a record edited
        /// offline.
        var serverUpdatedAt: Date?
        /// When this row last came from the instance.
        var syncedAt: Date
        /// Its index in the last list answered.
        var position: Int
        var name: String
        /// The vault's description (`description` is taken by `CustomStringConvertible`).
        var details: String?
        /// As the API sends it, so a colour the app does not know survives.
        var colour: String
        var isDefault: Bool
        var contactCount: Int

        init(
            serverID: String,
            serverUpdatedAt: Date? = nil,
            syncedAt: Date,
            position: Int,
            name: String,
            details: String?,
            colour: String,
            isDefault: Bool,
            contactCount: Int
        ) {
            localID = UUID()
            self.serverID = serverID
            syncState = .synced
            self.serverUpdatedAt = serverUpdatedAt
            self.syncedAt = syncedAt
            self.position = position
            self.name = name
            self.details = details
            self.colour = colour
            self.isDefault = isDefault
            self.contactCount = contactCount
        }
    }
}

/// Version 2: each vault also keeps when it was opened, its faces and its dates this month
/// (`specs/005-vaults-list-details`). Rows of version 1 read back with them nil.
enum OfflineSchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(2, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [OfflineSchemaV1.CopyInfo.self, OfflineSchemaV1.Freshness.self, CachedVault.self]
    }

    /// One face of a vault, without its photo's address: no photo is kept on the phone.
    struct CachedFace: Codable, Hashable {
        var id: String
        var name: String
    }

    /// A vault as the instance last answered it, with the five sync fields every record carries.
    @Model
    final class CachedVault {
        /// Its identity on the phone, which a record created offline will have before the instance
        /// knows it.
        @Attribute(.unique) var localID: UUID
        /// The instance's id; nil only for a record created offline and not sent yet. Unique by the
        /// refresh rule rather than by the store, which would treat two nils as a clash.
        var serverID: String?
        var syncState: SyncState
        /// The instance's `updated_at`, to notice later that the instance changed a record edited
        /// offline.
        var serverUpdatedAt: Date?
        /// When this row last came from the instance.
        var syncedAt: Date
        /// Its index in the last list answered.
        var position: Int
        var name: String
        /// The vault's description (`description` is taken by `CustomStringConvertible`).
        var details: String?
        /// As the API sends it, so a colour the app does not know survives.
        var colour: String
        var isDefault: Bool
        var contactCount: Int
        /// When the person last opened it on the web.
        var lastVisitedAt: Date?
        /// Nil when the instance did not say, or for a row kept before version 2.
        var faces: [CachedFace]?
        var upcomingReminderCount: Int?

        init(
            serverID: String,
            serverUpdatedAt: Date? = nil,
            syncedAt: Date,
            position: Int,
            name: String,
            details: String?,
            colour: String,
            isDefault: Bool,
            contactCount: Int,
            lastVisitedAt: Date? = nil,
            faces: [CachedFace]? = nil,
            upcomingReminderCount: Int? = nil
        ) {
            localID = UUID()
            self.serverID = serverID
            syncState = .synced
            self.serverUpdatedAt = serverUpdatedAt
            self.syncedAt = syncedAt
            self.position = position
            self.name = name
            self.details = details
            self.colour = colour
            self.isDefault = isDefault
            self.contactCount = contactCount
            self.lastVisitedAt = lastVisitedAt
            self.faces = faces
            self.upcomingReminderCount = upcomingReminderCount
        }
    }
}

/// Version 3: the dashboard of each vault, one row per section (`specs/006-vault-dashboard`). The
/// models of version 2 are unchanged.
enum OfflineSchemaV3: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(3, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [OfflineSchemaV1.CopyInfo.self, OfflineSchemaV1.Freshness.self, OfflineSchemaV2.CachedVault.self, CachedDashboardSection.self]
    }

    /// One section of one vault's dashboard as the instance last answered it, with the five sync
    /// fields every record carries. Its rows are server-computed (the three latest, the next seven
    /// days) and never edited here, so they are kept as JSON rather than as records of their own
    /// (`specs/006-vault-dashboard/research.md`, R4).
    @Model
    final class CachedDashboardSection {
        @Attribute(.unique) var localID: UUID
        /// Always nil: a section has no id on the instance.
        var serverID: String?
        var syncState: SyncState
        /// Always nil: the instance gives a section no modification time.
        var serverUpdatedAt: Date?
        /// When the instance answered it: the section's "Last updated".
        var syncedAt: Date
        var vaultID: String
        /// A `DashboardSectionKind`.
        var kind: String
        var count: Int
        /// The section's `DashboardEntries`, as JSON.
        var entries: Data

        init(vaultID: String, kind: String, count: Int, entries: Data, syncedAt: Date) {
            localID = UUID()
            serverID = nil
            syncState = .synced
            serverUpdatedAt = nil
            self.syncedAt = syncedAt
            self.vaultID = vaultID
            self.kind = kind
            self.count = count
            self.entries = entries
        }
    }
}

/// The current version of the offline copy.
typealias OfflineSchema = OfflineSchemaV3
typealias CopyInfo = OfflineSchemaV1.CopyInfo
typealias Freshness = OfflineSchemaV1.Freshness
typealias CachedVault = OfflineSchemaV2.CachedVault
typealias CachedFace = OfflineSchemaV2.CachedFace
typealias CachedDashboardSection = OfflineSchemaV3.CachedDashboardSection

/// How a store of an older schema becomes the current one.
enum OfflineMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [OfflineSchemaV1.self, OfflineSchemaV2.self, OfflineSchemaV3.self]
    }

    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: OfflineSchemaV1.self, toVersion: OfflineSchemaV2.self),
            .lightweight(fromVersion: OfflineSchemaV2.self, toVersion: OfflineSchemaV3.self),
        ]
    }
}
