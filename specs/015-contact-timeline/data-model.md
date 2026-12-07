# Data Model: A Contact's Whole Timeline

Types are plain Swift values (`Hashable`, `Codable`, `Sendable` where kept). See research R1–R8.

## Existing, changed

**`ContactTimeline`** (`Monica/Data/ContactPage/ContactPage.swift`), the contact page's block:

| Field | Change |
|-------|--------|
| `upcoming: Int` | new: the contact's upcoming life events, from the slices; decodes as 0 when absent (older copies) |
| `hasMore` | now `total > events.count \|\| upcoming > 0` |

**`TimelineEvent`**: unchanged, shared by both screens.

**`VaultsDestination`** (`Monica/Vaults/VaultRoute.swift`): new case `timeline(ContactDestination)`.
`removingContact(_:)` removes `.contact(c)` and `.timeline(c)`; new `openingTimeline(_:)` appends
`.timeline(c)` unless it is already last.

## New

**`TimelineSlice`**: what the API calls a slice. `upcoming`, `past`, `year(Int)`; `queryValue`
(`"upcoming"`, `"past"`, `"2024"`); decodes from the slices answer, unknown values dropped.

**`TimelineCounts`**: from `GET …/life-event-slices?contact=`.

| Field | Meaning |
|-------|---------|
| `upcoming: Int` | `count` of `upcoming` (0 when absent) |
| `past: Int` | `count` of `past` |
| `years: [Int: Int]` | `count` of each year slice |

**`SliceProgress`**: how far one slice is loaded.

| Field | Meaning |
|-------|---------|
| `pagesLoaded: Int` | pages asked and merged |
| `isComplete: Bool` | a short page came back, or rows asked reached `meta.total` |

**`WholeTimeline`** (`Monica/Data/ContactPage/WholeTimeline.swift`), what the screen shows and the
copy keeps (first load only):

| Field | Meaning |
|-------|---------|
| `counts: TimelineCounts` | heading counts |
| `upcoming: [TimelineEvent]` | nearest first |
| `past: [TimelineEvent]` | newest first |
| `upcomingProgress`, `pastProgress: SliceProgress` | paging |

Derived, pure and tested:

- `next: (slice: TimelineSlice, page: Int)?`: upcoming's next page while it is not complete, else
  past's, else nil.
- `isEmpty`: no row in either list and both complete.
- `sections: [TimelineSection]`: an `Upcoming` section when `upcoming` is not empty, then one section per
  year of `past` (newest first), undated rows last; each with its count (`counts.upcoming`,
  `counts.years[year]`, or the rows' count when the instance gave none, e.g. undated).
- `merging(_ page: [TimelineEvent], of slice: TimelineSlice, total: Int) -> WholeTimeline`: appends the
  rows whose id is not shown yet, counts the page, marks the slice complete (R2). A past page merged
  while upcoming is not complete is dropped (its progress unchanged).
- `static first(counts:upcoming:past:)`: the first load, built with `merging`.

**`TimelineSection`**: `id` (`upcoming` or the year, or `undated`), `kind: .upcoming | .year(Int?)`,
`count: Int`, `events: [TimelineEvent]`.

## Screen state

**`ContactTimelineUiState`** (`Monica/ContactPage/ContactTimeline/ContactTimelineUiState.swift`):

| Field | Meaning |
|-------|---------|
| `name: String?` | the contact's name, from the kept `.contact` part; nil when none was kept |
| `timeline: PartState<WholeTimeline>` | reuses the page's `PartState`: `loading`, `loaded(_, staleSince:)`, `failed(AuthError)`, `notFound` |
| `more: MoreState` | `idle`, `loading`, `failed(AuthError)` |
| `arrived: Int?` | rows the last page added, for the VoiceOver announcement; cleared once announced |
| `arrivedFirstID: String?` | the first of them, which takes VoiceOver's focus; cleared with `arrived` |

Derived: `footer`: `none` (complete or not loaded), `loading` (more exist, idle or loading),
`failed(message)`.

## State transitions (`ContactTimelineViewModel`)

| Event | From | To |
|-------|------|----|
| `load()` | any | copy shown at once (`loaded(copy, staleSince: kept one)`) or `loading`; then the three requests (R1): success → `loaded(first, nil)`, copy replaced; network/other error → `loaded(copy, staleSince: syncedAt)` or `failed(error)`; 404 → `notFound`, copy of the contact forgotten; session ended/expired/cancelled → unchanged |
| `refresh()` (pull) | loaded | same as `load()`; `more` back to `idle`; an older page answer is ignored |
| `loadMore()` | loaded, `next != nil`, `more != .loading` | `more = .loading` → success: `merging`, `more = .idle`, `arrived = n`; failure: `more = .failed(error)`; 404 → `notFound` |
| `loadMore()` | otherwise | nothing |
| `tryAgainMore()` | `more = .failed` | as `loadMore()` |
| `announced()` | `arrived != nil` | `arrived = nil` |

Offline, a later page fails with the network error, so the footer says the next entries could not be
loaded and offers "Try again" (spec, User Story 3).
