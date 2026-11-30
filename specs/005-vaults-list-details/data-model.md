# Data Model: Vault Card Details

## Vault (extended, `Data/Vaults/Vault.swift`)

| Field | Type | New | Source | Notes |
|---|---|---|---|---|
| `id`, `name`, `description`, `colour`, `isDefault`, `contactCount`, `updatedAt` | | no | unchanged | |
| `lastVisitedAt` | `Date?` | yes | `last_visited_at` (Unix seconds) | Nil when never opened or not said |
| `faces` | `[Face]?` | yes | `faces` | 0 to 4, in the instance's order; **nil = older instance**, which draws today's card |
| `upcomingReminderCount` | `Int?` | yes | `upcoming_reminder_count` | Nil = not said: footer left out |

Derived when drawn, never stored (`Vaults/VaultCard.swift`):

- `moreFaces = contactCount - 4` when positive ("and N more").
- The opened line, from `lastVisitedAt` and now.
- The spoken label.

## Face (new, `Data/Vaults/Vault.swift`)

| Field | Type | Source | Notes |
|---|---|---|---|
| `id` | `String` | `faces[].id` | The contact's UUID |
| `name` | `String` | `faces[].name` | Displayed name; initials come from it (`personInitials`) |
| `avatarURL` | `URL?` | `faces[].avatar_url` | Absolute API address; **not kept in the offline copy** |

`Hashable`, `Sendable`, like `Vault`.

## Avatar cache (new, `Data/Contacts/AvatarRepository.swift`)

In memory only. Entry: address → (bytes, fetched at).

| Rule | Value |
|---|---|
| Valid for | 1 hour after it was fetched |
| Size | At most 200 entries; the oldest is dropped first |
| Owner | Emptied when the session owner changes or there is no session |
| Not kept | 404, refusal, failure, a `Content-Type` that is not `image/*` |

## VaultsUiState (extended, `Vaults/VaultsUiState.swift`)

| Field | Type | Notes |
|---|---|---|
| `avatars` | `[URL: Data]` | Filled as photos arrive; a face absent from it shows initials |
| `faceAddresses` | `[URL]` (derived) | The `avatarURL`s of the faces of the loaded list, in order, without duplicates |

## VaultCard (new, `Vaults/VaultCard.swift`)

| Field | Type | Notes |
|---|---|---|
| `openedLine` | `String?` | Nil without `faces` (older instance) |
| `faces` | `[Face]` | Up to 4; empty without `faces` |
| `moreFaces` | `Int?` | `contactCount - 4` when positive and `faces` is present |
| `isNobodyYet` | `Bool` | `faces` present and empty |
| `showsContactsLine` | `Bool` | True only without `faces` (today's card) |
| `datesThisMonth` | `Int?` | Shown only with `faces` present and a count said |
| `spokenLabel` | `String` | `name, opened line, Default vault, N contacts, N dates this month`, skipping what is not shown |

## Offline copy: `OfflineSchemaV2` (version 1 → 2)

`CachedVault` gains:

| Property | Type | Notes |
|---|---|---|
| `lastVisitedAt` | `Date?` | |
| `upcomingReminderCount` | `Int?` | |
| `faces` | `[CachedFace]?` | `Codable` struct `{ id: String, name: String }`, no address |

- `OfflineMigrationPlan`: schemas `[V1, V2]`, one lightweight stage V1 → V2. `CopyInfo` and
  `Freshness` are unchanged and reused from V1; V1's `CachedVault` stays frozen in the file.
- Rows written before the upgrade read back with the three properties nil: today's card until the
  next answer.
- Read back, faces have `avatarURL = nil`, so no photo is requested from the copy.
- The five sync fields and `reconcile` are unchanged; `refresh(with:)` and the initializer copy the
  three new values.
- Erasure: unchanged; the whole store goes (offline contract, guarantee of erasure in one place).
