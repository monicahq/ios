# Feature Specification: A Contact's Whole Timeline

**Feature Branch**: `2026-12-07-contact-timeline`

**Created**: 2026-12-07

**Status**: Draft

**Input**: User description: "Quand on est sur la page d'un contact, on voit les premiers éléments de la
timeline. J'aimerais que quand on clique sur « Voir toute la timeline », on arrive sur une page dédiée
qui montre toute la timeline. Il faut pouvoir paginer cette timeline."

**Builds on**: `specs/009-contact-view` (the contact's page, its Timeline block showing the five most
recent life events, and the inactive "See the whole timeline" button), `specs/004-offline-reading`
(the offline copy and "Not up to date. Last updated…").

**Web app reference**: the contact's Timeline section,
`resources/views/app/vaults/contacts/_timeline-section.blade.php` and `_timeline.blade.php`, driven by
`app/ViewModels/Vaults/ContactTimelineBlock.php`: the contact's life events, newest first, grouped by
year, each year headed by the year and how many entries it holds in all ("2009 · 2 entries"); 30 at a
time with a "Load more" link; when empty, "Nothing on :name's timeline yet" and "Life events, things you
did together and changes to :name's relationships land here, newest first."

**API reference** (`resources/docs/api/22-life-events.php`): list a vault's life events narrowed to one
contact (`GET /vaults/{vault}/life-events?contact=`), with `slice` (`upcoming`, `past` or a year),
`page` and `per_page` (1 to 100), answering a page and `meta.total`; and count the life events of each
slice for one contact (`GET /vaults/{vault}/life-event-slices?contact=`). Both already exist: no Monica
change is needed.

**Same feature on Android**: not built yet.

## Clarifications

### Session 2026-12-07

- Q: The contact's page block shows only past life events, while the web's timeline mixes future ones
  at the top under their year. Should the whole timeline show upcoming life events? → A: Yes, in an
  "Upcoming" section at the top, nearest first, followed by the past grouped by year.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Read a contact's whole timeline (Priority: P1)

On a contact's page, the Timeline block shows the most recent life events and, when there are more,
"See the whole timeline". I tap it. A dedicated screen opens, titled with the contact's name and
"Timeline", showing the contact's life events newest first, grouped by year, each year headed by the
year and how many life events it holds in all. Life events dated today or later come first, in an
"Upcoming" section, nearest first. Each row reads exactly as on the contact's page: icon,
title, date, place, note, and who else was there ("With Jack, Erica, Monica"). I go back and land on the
contact's page where I left it.

**Why this priority**: The button is shown today but does nothing; reading the whole story of a
relationship is the reason the timeline exists.

**Independent Test**: For a contact with 12 life events over four years, open the contact's page, tap
"See the whole timeline": the screen lists all 12, newest first, under four year headings with their
counts, and Back returns to the contact's page.

**Acceptance Scenarios**:

1. **Given** a contact with more life events than the Timeline block shows, **When** "See the whole
   timeline" is tapped, **Then** the whole-timeline screen opens for that contact.
2. **Given** the whole-timeline screen, **Then** life events are newest first, grouped by year, newest
   year first, each year headed by the year and the number of the contact's life events that year holds
   in all, even before every one of them is loaded.
3. **Given** a life event, **Then** its row shows the same information, in the same words, as the
   contact's page shows for it.
4. **Given** a life event dated only by month or by year, **Then** its date reads at that precision, as
   on the contact's page; a life event with no readable date comes last.
5. **Given** a contact with life events dated today or later, **Then** they come first under an
   "Upcoming" heading with their count, nearest first, before the past years.
6. **Given** a contact with no upcoming life events and no more past ones than the Timeline block
   shows, **Then** "See the whole timeline" is not shown, as today.

---

### User Story 2 - Page through a long timeline (Priority: P1)

A contact I have known for years has hundreds of life events. The screen opens with the first page
quickly, then, as I scroll near the end of what is loaded, the next page loads and appends below,
until the oldest life event. While a page loads, a progress indicator shows at the bottom; when there is
nothing more, the list simply ends.

**Why this priority**: Explicitly asked for; without paging a long timeline would be slow to open or
cut short.

**Independent Test**: For a contact with 75 life events, open the whole timeline: the first 30 show,
scrolling to the end loads 30 more, then the last 15, then nothing more is asked; a year split across
two pages keeps a single heading with its full count.

**Acceptance Scenarios**:

1. **Given** a contact with more life events than one page holds, **When** the screen opens, **Then**
   only the first page is shown and asked for.
2. **Given** the end of the loaded life events is reached, **When** more exist, **Then** the next page is
   asked for once, a progress indicator shows at the bottom while it loads, and its life events are
   appended in order.
3. **Given** a year whose life events span two pages, **Then** it shows one heading, not two, and its
   count stays the year's full count.
4. **Given** the last page is loaded, **Then** no more pages are asked for.
5. **Given** a next page fails to load (no connection, instance error), **Then** the loaded life events
   stay, and the bottom of the list says the next ones could not be loaded with a "Try again" button
   that asks for that page again.
6. **Given** VoiceOver, **Then** moving past the last loaded row loads the next page in the same way,
   and the arrival of new rows is announced.

---

### User Story 3 - Read the timeline offline and keep it fresh (Priority: P2)

I open a contact's whole timeline in the subway. The screen shows at once what the phone kept from my
last visit, with "Not up to date. Last updated…", and stays readable. Back online, opening it again shows
the latest timeline. Pulling down refreshes it from the first page.

**Why this priority**: The constitution requires every screen with instance data to be readable offline;
it builds on User Story 1.

**Independent Test**: Open a contact's whole timeline online, go offline, reopen it: the first page
shows at once with the "Not up to date" notice; scrolling to the end says the next ones could not be
loaded.

**Acceptance Scenarios**:

1. **Given** the whole timeline was opened before, **When** it is opened again, **Then** the kept life
   events show at once while the instance is asked for the current ones, which replace them when they
   arrive.
2. **Given** no connection, **Then** the kept life events stay shown with "Not up to date. Last
   updated…" and the time of the last successful load.
3. **Given** the timeline was never opened and there is no connection, **Then** the screen says it
   cannot be shown now, with "Try again".
4. **Given** the screen is pulled down, **Then** the timeline is asked again from the first page and
   replaces what was shown.
5. **Given** the session ends or the contact is deleted, **Then** the kept timeline is erased with the
   rest of the offline copy.

---

### Edge Cases

- The contact has no life events (the screen was reached while the block still showed some, then they
  were deleted on the web): the screen shows the web's empty state, "Nothing on :name's timeline yet".
- A life event is added or deleted on the web while pages are being loaded: no row shows twice, and a
  pull-to-refresh shows the timeline as it now is.
- The contact is deleted or moved out of reach on the instance while the screen is open: loading
  answers "not found"; the screen says this contact no longer exists, and the kept copy is forgotten.
- The session expires while paging: the app follows its usual session-ended behaviour.
- A participant in a life event is in another vault or has no record of their own: named, as on the
  contact's page, and never opened.
- Many upcoming life events (more than a page): the Upcoming section pages like the rest, and the past
  years start once it is complete.
- A life event dated today counts as upcoming, as on the instance ("today" is the account owner's).
- Very long titles, notes or lists of participants wrap, at every Dynamic Type size, without cutting
  text.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: "See the whole timeline" on a contact's page MUST become active and open the
  whole-timeline screen for that contact; it MUST be shown only when the contact has more past life
  events than the block shows, or any upcoming one.
- **FR-002**: The screen MUST show first an "Upcoming" section with the contact's life events dated
  today or later, nearest first, then the past ones newest first, grouped by year (newest year first),
  with undated ones last, each row showing the same information and wording as the contact's
  page Timeline block.
- **FR-003**: The Upcoming heading and each year heading MUST show the section's name and how many of the contact's life events that year
  holds in all, with the same wording and plural rules as the contact's page ("2009 · 2 entries").
- **FR-004**: The screen MUST load life events one page at a time (30 per page, as on the web) and ask
  for the next page automatically when the person reaches the end of the loaded ones, while more exist.
- **FR-005**: A page MUST be asked for at most once at a time; reaching the end again while a page loads
  MUST NOT ask for it twice, and no life event MUST be shown twice.
- **FR-006**: When a next page fails, the loaded rows MUST stay and the end of the list MUST offer
  "Try again" for that page; when the first load fails with nothing kept, the screen MUST say why and
  offer "Try again".
- **FR-007**: The screen MUST show the offline copy of the timeline at once, follow it with the
  instance's answer, and show "Not up to date. Last updated…" when the answer cannot be had, as every
  other screen does.
- **FR-008**: The offline copy MUST keep the first page of each opened contact's timeline, with the
  year counts, and MUST be erased with the rest of the copy (session end, contact deleted, 30 days
  without contact).
- **FR-009**: Pull to refresh MUST ask for the timeline again from the first page and replace what is
  shown.
- **FR-010**: The screen MUST be read only: adding, editing and deleting life events, and the group
  joins and departures the web also shows, are out of scope.
- **FR-011**: When the contact no longer exists on the instance, the screen MUST say so and the kept
  timeline MUST be forgotten.
- **FR-012**: Every text MUST be in English and French, reusing the web app's wording where it exists.
- **FR-013**: The screen MUST meet the app's accessibility rules: year headings are headings, each row
  reads as one element in a natural order, the progress indicator and "Try again" are announced, the
  arrival of a new page is announced to VoiceOver, it works at every Dynamic Type size and with Reduce
  Motion.

### Key Entities

- **Contact's whole timeline**: for one contact of one vault, the life events loaded so far, the year
  counts, whether more exist, and when it was last updated from the instance.
- **Life event (row)**: title, date and its precision, place, note, icon, the other people who took part
  — the same as on the contact's page.
- **Section count**: "Upcoming" or a year, and how many of the contact's life events it holds in all.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: From a contact's page, a person reaches the whole timeline in one tap.
- **SC-002**: The first page shows in under 1 second when kept on the phone, and under 2 seconds on a
  normal connection otherwise.
- **SC-003**: For a contact with 500 life events, a person can scroll from the newest to the oldest
  without tapping anything and without a pause longer than 2 seconds on a normal connection.
- **SC-004**: Every life event of the contact that the web shows on their timeline appears exactly once,
  in the same order, and every year count matches the web's.
- **SC-005**: Offline, a timeline opened before is readable at once, 100% of the time.
- **SC-006**: VoiceOver users can read every row and reach the oldest life event, with no unlabelled
  element.

## Assumptions

- Page size is 30, as on the web; the instance allows up to 100.
- The Upcoming and year counts come from the instance, not from the rows loaded so far, so a heading never changes as
  pages arrive.
- Pages load automatically on scroll (the mobile counterpart of the web's "Load more"); "Try again" is
  the only button, shown after a failure.
- Only the first page is kept offline: offline, the person reads the most recent life events and is told
  the next ones cannot be loaded. Keeping every page offline can come later if needed.
- The contact's page Timeline block keeps working as today; only its "See the whole timeline" button
  changes.
- Group joins and departures, which the web shows on the timeline behind a feature flag, are not served
  by the life events API and are left out.
- Opening a life event on its own screen, or a participant's page from a row, is out of scope: rows
  behave as on the contact's page.
- The vault dashboard's own "See the whole timeline" (the vault's timeline) is a separate feature.
