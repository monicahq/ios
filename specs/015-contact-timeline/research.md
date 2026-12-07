# Research: A Contact's Whole Timeline

All decisions below come from the spec, the Monica API docs (`resources/docs/api/22-life-events.php`),
the web's `ContactTimelineBlock` and the app's existing contact page (`specs/009-contact-view`). No open
question remains.

## R1. Which requests build the screen

**Decision**: Three requests, sent together at each (re)load:

1. `GET /vaults/{v}/life-event-slices?contact={c}`: the count of the contact's life events in each
   slice (`upcoming`, `past`, each past year), read from `data[].count` (not `total`, which ignores the
   contact).
2. `GET /vaults/{v}/life-events?contact={c}&slice=upcoming&per_page=30&page=1`: nearest first.
3. `GET /vaults/{v}/life-events?contact={c}&slice=past&per_page=30&page=1`: newest first.

Later pages ask `slice=upcoming` until it is complete, then `slice=past`, one page at a time.

**Rationale**: The slices give the full count of every heading before its rows are loaded (FR-003), in
one request whatever the number of years. The two slices of the list are exactly the two parts of the
screen and come in the order each part needs (upcoming nearest first, past newest first), so nothing is
sorted on the phone. Asking the first page of both at once fills the screen in one round trip in the
common case (few or no upcoming events).

**Alternatives considered**: one list without `slice` (newest first, like the web): upcoming events
would come furthest first and the counts per year would still need the slices. Asking each year's slice
in turn: one request per year, many tiny pages for a sparse timeline.

## R2. Paging rules

**Decision**: 30 per page (the web's `ContactTimelineBlock::PER_PAGE`). A slice is complete when a page
comes back with fewer than 30 rows, or when the rows asked so far reach that page's `meta.total`. While
`upcoming` is not complete, the first past page is not shown: it is dropped and asked again once upcoming
ends (rare: more than 30 upcoming events). A row whose id is already shown is skipped (FR-005). Only one
page request runs at a time; a refresh started meanwhile wins, and an older page answer is ignored
(a load counter).

**Rationale**: Page numbers, not "rows shown", decide the next page, so skipping a duplicate never
re-asks a page. `meta.total` of each page is fresher than the slices' count, so completeness follows it.

**Alternatives considered**: cursor paging: not offered by the API.

## R3. Asking for the next page

**Decision**: The last element of the list is a footer: while more exist, a `ProgressView` whose
`.task` calls `loadMore()`; after a failure, the message and "Try again"; when complete, nothing. The
view model ignores `loadMore()` while a page is loading or when nothing is left.

**Rationale**: The footer appears when the person (or VoiceOver moving past the last row, which scrolls
it on screen) reaches the end, the mobile counterpart of the web's "Load more" with no extra tap
(spec, User Story 2). `.task` is cancelled if the footer leaves the screen, and the guard makes repeated
appearances harmless.

**Alternatives considered**: a "Load more" button like the web: one extra tap per 30 rows, against the
spec's automatic paging; prefetching a few rows before the end: not needed at 30 rows per page.

## R4. Offline copy

**Decision**: The result of the first load (slices' counts, first upcoming page, first past page, what
is next) is kept as one `CachedContactPart` row with `part = "wholeTimeline"`, its JSON a
`WholeTimeline`, `syncedAt` the time of the answer. Later pages are never kept. On opening, the row
shows at once with `staleSince` once the instance cannot be reached (same rules as `ContactViewModel`).

**Rationale**: No schema change: the table already keys rows by vault, contact and a part name.
`ContactPageRepository.forget(vaultID:contactID:)` deletes every row of the contact, so a deleted
contact loses its timeline too; session end and the 30-day limit erase the whole store (`OfflineCopy`).
`"wholeTimeline"` is not a `ContactPart` case, so the contact page, which loads `ContactPart.allCases`,
does not load it.

**Alternatives considered**: a `ContactPart.wholeTimeline` case: the contact page would load it with its
six parts and every exhaustive `switch` on parts would gain a dead branch. Keeping every page loaded:
unbounded copy for a few readers, left for later (spec, Assumptions).

## R5. Where the code lives

**Decision**: The requests and the copy go in `ContactPageRepository` (new "Whole timeline" section), the
single source of truth for a contact's page, which already owns the copy rows, `forget` and the request
helpers. The merging rules (R2) are pure functions on `WholeTimeline` in
`Monica/Data/ContactPage/WholeTimeline.swift`. A new `ContactTimelineViewModel` drives a new stateless
`ContactTimelineScreen` in `Monica/ContactPage/ContactTimeline/`.

**Rationale**: Principle I: no new repository for the same data, no new abstraction; the rules are pure
and unit tested on their own (Principle IV).

## R6. "See the whole timeline" also when only upcoming events exist

**Decision**: The contact page's timeline part also asks the slices (in parallel with its five past
rows, as the reminders part does with its two requests) and keeps `upcoming` (the upcoming count) in
`ContactTimeline`. `hasMore` becomes `total > events.count || upcoming > 0`. The new field decodes as 0
when absent, so copies kept by the previous version still read.

**Rationale**: FR-001. The block itself still shows only past events, unchanged.

**Alternatives considered**: `slice=upcoming&per_page=1` for its `meta.total`: same cost, but the slices
answer is the one the whole timeline reads too.

## R7. Navigation and title

**Decision**: `VaultsDestination` gains `.timeline(ContactDestination)`; the overview's button calls
`onOpenTimeline`, which appends it (once, like `opening(_:)`). `removingContact` also removes the
contact's timeline. The screen uses the standard navigation bar (back button, swipe back): its principal
item shows "Timeline" with the contact's name below it, read as one header; the name comes from the
contact's kept `.contact` part. The vault tab bar is drawn at the bottom like on the contact's page.

**Rationale**: Standard back behaviour (HIG) rather than the contact page's custom top bar; the same tab
bar keeps the vault one tap away, as on the page it comes from.

## R8. Dates in the Upcoming section

**Decision**: Rows of the Upcoming section show the full date at its precision (day, month or year with
the year), since their heading carries no year; rows under a year keep the contact page's short date.
`TimelineRowView` gains a `showsYear` flag; `timelineDay` gains the matching variant.

## R9. Wording (web's English and French, `lang/fr_FR.json`)

| Use | English | French |
|-----|---------|--------|
| Title | Timeline | Chronologie |
| Upcoming heading | Upcoming | À venir |
| Heading count | existing `contact_timeline_entries` ("2 entries") | existing |
| Empty title | Nothing on :name's timeline yet | Rien dans la chronologie de :name pour l’instant |
| Empty line | Life events, things you did together and changes to :name's relationships land here, newest first. | Les événements de vie, ce que vous avez fait ensemble et les changements dans les relations de :name apparaissent ici, du plus récent au plus ancien. |
| Try again | existing `contact_try_again` | existing |
| Next page failed (new, app) | The next entries could not be loaded. | Les entrées suivantes n’ont pas pu être chargées. |
| Page arrived, VoiceOver (new, app) | %lld more entries loaded | %lld entrées de plus chargées |
| Loading (new, app) | Loading the timeline | Chargement de la chronologie |
