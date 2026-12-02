# Data Model: People (the contacts of a vault)

## Domain values (`Monica/Data/Contacts/Contact.swift`)

### `ContactFilter`

Which people the list shows, as the web's three groupings.

| Case | API `filter` | Shown as |
|---|---|---|
| `all` | `all` | Everybody |
| `favourites` | `favourites` | Favourites |
| `partial` | `names-only` | Partial |

### `ContactRow`

One person of the list: `Hashable`, `Codable`, `Sendable`, `Identifiable`.

| Field | Type | From the API | Rule |
|---|---|---|---|
| `id` | `String` | `id` | the instance's id |
| `name` | `String` | `attributes.name` | "Unnamed contact" when empty (as the web) |
| `nickname` | `String?` | `attributes.nickname` | searched offline |
| `isFavourite` | `Bool` | `attributes.is_favourite` | star |
| `isPartial` | `Bool` | `attributes.is_partial` | second line starts "Partial contact" |
| `isMe` | `Bool` | `attributes.is_me` | "Me", no last spoke |
| `detail` | `String?` | `columns` | `secondLine(columns:)`: first value of the first column holding one, `last-spoke` left out (research R3); the copy keeps it raw, and the screen adds the partial prefix and "Unnamed contact" |
| `lastSpoke` | `Day?` | `attributes.last_interaction_at` | its UTC day; nil when never |
| `hasPhoto` | `Bool` | `attributes.avatar != nil` | only the presence, never an address nor bytes |

Derived: `face(vaultID:base:) -> Face` (as `PersonEntry`), `indexLetter` (research R5).

### `ContactPage`

What one request answers: `rows: [ContactRow]`, `total: Int` (`meta.total`), `page: Int`.

## Decoding (`Monica/Data/Contacts/ContactResource.swift`)

`ContactResource` and `ContactAttributes` move here from `Data/Dashboard/Dashboard.swift` (two
consumers now) and gain optional `nickname`, `is_favourite`, `is_partial`, `is_me`,
`last_interaction_at` and the resource's `columns: [Column]` (`source: String`,
`values: [String]`). Every new field is optional when decoding, so the dashboard's rows and fakes keep
decoding. A row that cannot be read is dropped (the existing `Lossy`, moved beside it with
`DashboardPage`, renamed `ApiPage`).

## Offline copy: schema V4 (`Monica/Data/Offline/OfflineSchema.swift`)

`OfflineSchemaV4` = V3's models + `CachedContact`; lightweight stage V3 → V4; `OfflineSchema` aliases
V4.

### `CachedContact` (`@Model`)

| Property | Type | Notes |
|---|---|---|
| `localID` | `UUID` | `@Attribute(.unique)`, identity on the phone |
| `serverID` | `String?` | the contact's id |
| `syncState` | `SyncState` | always `.synced` from this feature |
| `serverUpdatedAt` | `Date?` | `attributes.updated_at` |
| `syncedAt` | `Date` | when this row last came from the instance |
| `vaultID` | `String` | the vault it lives in |
| `name`, `nickname`, `isFavourite`, `isPartial`, `isMe`, `detail`, `hasPhoto` | as `ContactRow` | |
| `lastSpokeYear`, `lastSpokeMonth`, `lastSpokeDay` | `Int?` | the `Day`, or all nil |
| `allPosition`, `favouritePosition`, `partialPosition` | `Int?` | its index in each filter's list; nil when not in it |

### Freshness

`Freshness.kind = "contacts:<vault id>:<filter>"` (`all`, `favourites`, `partial`): when that filter's
page 1 was last answered, which is the list's "last updated".

### Refresh rules (`ContactRepository`)

1. **Page 1 of a filter, no query**: `reconcile(existing: every row of the vault, incoming: page
   ids)`. A contact is one row whatever filters hold it: `update` rows get the answer's values,
   `insert` rows are created, a row with a change waiting keeps its values; all of them get positions
   0…n-1 in this filter. Rows of this filter not in the page lose this filter's position, and a
   synced row with no position left is deleted. The filter's `Freshness` is set to now.
2. **Page n > 1, no query**: the same values and positions `(n-1)·100 + i` for the page's rows; a
   row of that filter already at one of those positions but not in the page loses the position.
3. **Any page with a query**: nothing is written (search answers are not kept, research R6).
4. **404 for the vault on People**: every `CachedContact` of the vault and its three `Freshness` rows
   are deleted. The dashboard's own 404 forgets only its sections; the people go at People's next
   404, or with the whole copy at the session's end.
5. **Erasure**: the whole store, by `SessionManager` and `OfflineCopy` (unchanged).

`cachedContacts(vaultID:filter:) -> Cached<[ContactRow]>?`: the rows holding the filter's position,
in position order, with its `Freshness` date; nil without `Freshness`.

## View state (`Monica/People/PeopleUiState.swift`)

```text
PeopleUiState
├── vault: VaultState                 # from the copy (top bar); .notFound after a 404
├── vaults: [Vault]                   # the vault menu
├── filter: ContactFilter = .all
├── query: String = ""
├── list: ListState
│   ├── .loading                      # no copy yet, first page on its way
│   ├── .loaded(rows, total, staleSince: Date?)
│   └── .failed(AuthError)            # no copy and no answer: message + Try again
├── isLoadingMore: Bool
├── pageFailed: AuthError?            # a later page failed: "Try again" row
├── photoBase: String?
└── avatars: [URL: Data]
```

Derived, each unit tested:

- `groups: [LetterGroup]` (`id`, `letter`, `rows`): consecutive rows sharing `indexLetter`.
- `letters: [String]`: each group's letter, once, in order.
- `empty: EmptyState?`: `.nobody` ("Nobody here yet") for an empty answer without a query,
  `.noResults` ("No Results") with one; nil otherwise.
- `hasMore: Bool`: `rows.count < total`, no page failed.
- `staleSince: Date?`: the list's, for `StaleNoticeView`.
- `face(of: ContactRow) -> Face`: with its photo's address only when the list is the instance's answer.

### Events (`PeopleViewModel`)

| Event | Effect |
|---|---|
| `load()` | vault + vaults from the copy; the filter's copy at once; page 1 |
| `select(_ filter:)` | filter set; its copy (narrowed by the query offline) at once; page 1 |
| `setQuery(_:)` | query set; after the pause, page 1 with the query; latest answer only |
| `loadMore()` | next page when `hasMore` and none on its way |
| `retryPage()` | the failed page again |
| `tryAgain()` | `load()` again after `.failed` |
| `loadAvatar(for row:)` | the row's photo, once, when it appears |

Session ends (`sessionEnded`, `sessionExpired`, `cancelled`) change nothing: the root view leaves.

### `VaultTab` (`Monica/Vaults/VaultRoute.swift`)

`dashboard`, `people`: the tab shown by `VaultRoute`. `VaultDestination` gains `tab` (default
`dashboard`): a vault opened from the list starts on Dashboard; one chosen in the vault menu starts on
the tab the person was on.
