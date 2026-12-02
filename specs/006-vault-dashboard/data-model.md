# Data Model: Vault Dashboard

## Domain values (`Monica/Data/Dashboard/Dashboard.swift`)

All `Hashable`, `Sendable`, `Codable` (the copy stores them as JSON, research R4).

### `DashboardSectionKind`

`enum: String { timeline, attention, favourites, recent }`, `CaseIterable`, in the screen's order.

### `DashboardSection`

| Field | Type | Rule |
|---|---|---|
| `kind` | `DashboardSectionKind` | |
| `count` | `Int` | `meta.total`; for `recent`, the number of entries kept |
| `entries` | `DashboardEntries` | the rows, at most 3 (5 fetched for `recent`, 3 shown) |

`hasMore`: `count > shown rows`. The link stays disabled until its target screen exists (FR-003).

### `DashboardEntries`

`enum { timeline([TimelineEntry]), attention([AttentionEntry]), people([PersonEntry]) }`.

### `Day`

`struct { year: Int, month: Int, day: Int }`, parsed from `Y-m-d`; `init?(_ string:)` refuses
anything else. `Comparable`. `init(date:calendar:)` for "today" and for timestamps.

### `TimelineEntry`: one life event

| Field | Type | From |
|---|---|---|
| `id` | `String` | `id` |
| `name` | `String` | `attributes.name` (title, or the type's name) |
| `day` | `Day` | `attributes.happened_on` |
| `precision` | `DatePrecision` (`day`, `month`, `year`, `decade`, `unknown`) | `attributes.date_precision`; unknown values → `.day` |
| `participants` | `[String]` | `attributes.participants[].name`, in order |

A row whose `happened_on` cannot be parsed is dropped, not shown with a wrong date.

### `AttentionEntry`: one reminder date

| Field | Type | From |
|---|---|---|
| `id` | `String` | `id`, or `reminder` + `date` when `id` is null (a date not generated yet) |
| `name` | `String` | `attributes.name` |
| `subject` | `Subject?` | `attributes.subject`: `.contact(id, name)`, `.other(name)` for a group or a record, nil when absent |
| `day` | `Day` | `attributes.date` |
| `category` | `Category` (`overdue`, `today`, `upcoming`) | `attributes.category`; null or unknown → derived from `day` vs today |

### `PersonEntry`: one contact (favourites, recently viewed)

| Field | Type | From |
|---|---|---|
| `id` | `String` | `id` |
| `name` | `String` | `attributes.name` |
| `viewedAt` | `Date?` | `attributes.last_consulted_at` (Unix seconds) |
| `hasPhoto` | `Bool` | `attributes.avatar != null`; never decides anything offline |

`face(vaultID:base:)` gives the `Face` drawn by `FaceView`: the photo address
`{base}/api/v1/vaults/{vault}/contacts/{id}/avatar` when `hasPhoto` and online, nil otherwise
(research R3). Recently viewed keeps only entries with `viewedAt != nil` (research R2).

## Offline copy: schema V3 (`Monica/Data/Offline/OfflineSchema.swift`)

`OfflineSchemaV3` = V2's models + `CachedDashboardSection`; lightweight stage V2 → V3; the
`OfflineSchema` alias moves to V3. V1 and V2 stay frozen.

### `CachedDashboardSection`

| Field | Type | Rule |
|---|---|---|
| `localID` | `UUID`, unique | identity on the phone |
| `serverID` | `String?` | always nil: a section has no id on the instance |
| `syncState` | `SyncState` | always `.synced` (read only) |
| `serverUpdatedAt` | `Date?` | always nil |
| `syncedAt` | `Date` | when the instance answered it: the "Last updated" of the section |
| `vaultID` | `String` | the vault's id |
| `kind` | `String` | `DashboardSectionKind.rawValue` |
| `count` | `Int` | |
| `entries` | `Data` | `JSONEncoder` of `DashboardEntries` |

Rules:

- **Key**: (`vaultID`, `kind`), enforced by the repository (fetch, then update or insert), since
  SwiftData's compound uniqueness is not needed for one writer.
- **Write**: a section answered replaces its row's `count`, `entries`, `syncedAt`. A section that
  failed or is `unavailable` leaves its row untouched.
- **Read**: entries that fail to decode (a copy from a later app version) make the row count as
  absent; nothing wrong is shown.
- **Delete**: every row of a vault when the instance answers 404 for it; every row at session end
  and after 30 days, by the existing erasure of the whole store.
- **No photo** is stored: `PersonEntry` keeps `hasPhoto` only, and offline faces are initials.

## Screen state (`Monica/Vaults/DashboardUiState.swift`)

```text
DashboardUiState
├── vault: VaultState          loading | loaded(Vault, staleSince) | notFound | failed(AuthError)
├── sections: [DashboardSectionKind: SectionState]
│      SectionState = loading | loaded(DashboardSection, staleSince: Date?) | failed(AuthError) | unavailable
├── folded: Set<DashboardSectionKind>   empty at each opening
└── vaults: [Vault]                     the vault menu, from the copy of the list
```

Derived values, all unit tested:

- `shownSections`: the kinds in order, without `unavailable` ones.
- `staleSince`: the oldest `staleSince` among the vault and the loaded sections, nil when all are
  fresh: the date of the single "Not up to date" notice.
- `isFolded(kind)`.

### Transitions

| Event | Effect |
|---|---|
| `load()` | each part: copy shown at once (stale date kept), else `loading`; then the instance's answer → `loaded(…, nil)`; failure → copy with `staleSince = syncedAt`, else `failed`; 422 on `recent` → `unavailable`; session ended → unchanged |
| vault 404 | `vault = .notFound`; the sections are not shown |
| `retry(kind)` | that section only, as in `load()` |
| `toggle(kind)` | inserts or removes `kind` in `folded` |
| `loadAvatars()` | photos for the faces shown, as `VaultsViewModel.loadAvatars()` (`avatars: [URL: Data]`) |
