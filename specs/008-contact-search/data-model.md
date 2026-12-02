# Data Model: Contact Search

Nothing is added to the offline copy: no model, no schema version (research R4). Everything below
lives in memory.

## Domain values (`Monica/Data/Search/Search.swift`)

### `SearchScope`

`enum SearchScope: String, CaseIterable, Sendable { case vault, account }`. The raw value is the
API's `scope`. Starts at `.vault` (FR-002).

### `PersonFound`

One person the search found. `Hashable, Sendable, Identifiable`.

| Field | Type | From the API | Notes |
|---|---|---|---|
| `id` | `String` | `results[].id` | the contact's id |
| `name` | `String` | `results[].name` | as the instance writes it; may be empty for a partial contact |
| `vaultID` | `String` | `results[].vault.id` | |
| `vaultName` | `String` | `results[].vault.name` | offline: the cached vault's name, else empty |
| `isArchived` | `Bool` | `results[].archived` | offline: always false (the copy does not say) |
| `matched` | `Match?` | `results[].matched` | nil when found in the name; always nil offline |

`Match`: `label: String`, `excerpt: String?` (nil for a link or a sensitive value).

### `SearchPage`

What one request answers: `people: [PersonFound]`, `total: Int`, `nextPage: Int?`. An empty `data`
gives `SearchPage(people: [], total: 0, nextPage: nil)`.

### `KeptPerson` (`Monica/Data/Contacts/Contact.swift`)

What `ContactRepository.keptPeople(vaultID:)` gives for the offline search: `vaultID: String` and
`row: ContactRow` (name, nickname, detail). Returned as `Cached<[KeptPerson]>` whose `updatedAt` is
the oldest `Freshness` of the lists read; nil when no list of the scope was ever kept.

## Decoding (`Monica/Data/Search/SearchResource.swift`)

`SearchAnswer: Decodable { data: [Group] }`, `Group { group, total, next_page, results: [Result] }`,
`Result { type, id, name, vault { id, name }, archived, matched? { label, excerpt? } }`. Only the
group `people` is read; results whose `type` is not `contact` are skipped; unknown fields ignored.
A result missing `id` or `name` fails the decoding as every other resource does (`unexpectedAnswer`).

## View state (`Monica/Search/SearchUiState.swift`)

```text
SearchUiState
├── vaultID: String                 the vault the screen was opened from
├── query: String                   as typed, at most 255 characters
├── scope: SearchScope              .vault at first
├── phase: SearchPhase
├── isSearching: Bool               a request for the current text is on its way (rows stay)
├── isLoadingMore: Bool             a later page is on its way
└── pageFailed: AuthError?          the last later page failed; the list ends with Try Again

SearchPhase
├── idle                            nothing typed: "Nothing searched yet"
├── tooShort                        fewer than two letters or digits
├── searching                       first answer awaited, nothing to show yet
├── found(people, total, nextPage)  the instance's answer, pages appended
├── nothing                         the instance found nobody
├── offline(people, since: Date)    the copy's matches (may be empty), with the copy's date
├── needsConnection                 offline, and no copy for the scope
├── unavailable                     503: the search engine is down
└── failed(AuthError)               any other error
```

Derived values (pure, unit tested):

- `words`: `searchWords(query)`, used for bold.
- `hasMore`: `found` with a `nextPage`, no `pageFailed`, not loading.
- `showsVault`: `scope == .account`.
- `countLine: String?`: for `found`, `search_count_vault`/`search_count_account` with `total` and the
  trimmed query.
- `nothingHint`: `search_nothing_hint_vault` or `_account` by scope.
- `announcement: String?`: the text VoiceOver says for the phase (research R14).

## Transitions (`SearchViewModel`)

| Event | From | To |
|---|---|---|
| `setQuery(text)` | any | text capped at 255; empty → `idle`; too short → `tooShort`; else after the pause `ask()` |
| `searchNow()` (Search key) | any | cancels the pause; `ask()` at once if long enough |
| `select(scope)` | any | same text asked again at once (if long enough) |
| `tryAgain()` | `failed`, `unavailable`, `needsConnection`, `offline` | `ask()` |
| `ask()` | no rows shown | `searching`; rows shown → `isSearching = true`, rows kept |
| answer 200 | | `found` (people non-empty) or `nothing` |
| 422 | | `tooShort` |
| 503 (`.unavailable`) | | `unavailable` |
| `unreachable` / `timeout` | | `keptPeople`: nil → `needsConnection`; else `offline(matches, since)` |
| other `.failed(e)`, `.notFound`, `.invalid` | | `failed(e)` (`.unexpectedAnswer` for the last two) |
| `sessionEnded` / `sessionExpired` / `cancelled` | | unchanged: the root shows the welcome screen |
| `loadMore()` | `found` with `nextPage` | page appended, ids already listed dropped; failure → `pageFailed` |
| `retryPage()` | `pageFailed` | `loadMore()` again |

Every answer is checked against the `generation` it was asked for; an older one is dropped (FR-003).

## Validation rules

- Sent only when `isLongEnough(query)` (≥ 2 letters or digits, FR-004); trimmed; at most 255.
- Offline match: every word of `searchWords(query)` in the name, nickname or detail, case and
  accents ignored (FR-015a); each contact once; sorted by name.
