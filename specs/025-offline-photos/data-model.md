# Data model: Photos readable without a connection

## `CachedPhoto` (offline copy, schema version 9)

The five sync fields every record carries, plus the picture. Added by a lightweight stage; versions 1
to 8 are unchanged.

| Property | Notes |
| --- | --- |
| `localID: UUID` | Unique identity on the phone |
| `serverID: String?` | The photo's address on the instance, as a string; unique by the refresh rule (`avatar(at:)` replaces the row of its address) |
| `syncState: SyncState` | Always `.synced`: photos are never edited on the phone |
| `serverUpdatedAt: Date?` | Always nil: the endpoint gives no version |
| `syncedAt: Date` | When the instance served it, phone clock. Fresh when younger than one hour |
| `kind: String` | `face` (latest 200 kept) or `picture` (latest 30 kept) |
| `content: Data` | The bytes as served (WebP, 96 px square for faces) |

Rules: only `status == 200` and `image/*` answers from an address under the instance's are kept; 404
deletes the row; of each kind only the latest by `syncedAt` stay; erased with the store (session end,
30 days, another owner); never read after the session that wrote it.

## Unchanged

`CachedContact`, `CachedProfile`, `CachedVault`, `CachedContactPart`: no photo address is added, they
already hold the ids and `hasPhoto` the addresses are derived from (research R2).
