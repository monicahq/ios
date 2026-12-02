# Feature Specification: People (the contacts of a vault)

**Feature Branch**: `2026-12-02-contacts-list`

**Created**: 2026-12-02

**Status**: Draft

**Input**: User description: "i want to show the People screen, ie the list of contacts, based on
this design. add all the buttons and chrome even if we have no design yet - just dont make them
work for now." (Claude Design project, page `People.dc.html`, frame "iOS · People").

**Builds on**: `specs/006-vault-dashboard` (the vault screen, its top bar and its floating tab bar,
where People is shown disabled today), `specs/004-offline-reading`
(the offline copy) and `specs/005-vaults-list-details` (faces and relative times).

**Design**: frame "iOS · People": a large "People" title, a rounded search field ("Search"), a
segmented control of three filters (Everybody, Favourites, Partial), then the people in rounded
cards, one card per first letter under that letter, each row with a face, the name, a star for a
favourite, "Me" beside the person's own contact, a second line, and when they last spoke on the
right ("2w", "1mo", "—"). A column of letters on the right edge jumps to a letter. Above, the vault's
floating top bar (account, vault switcher, a "More" button for sort and statistics). Below, the
floating tab bar with People selected, beside the round "Add somebody" button. Empty search: "No
Results, Check the spelling or try a new search."

**Web app reference**: `resources/views/app/vaults/contacts/index.blade.php`,
`app/ViewModels/Vaults/ContactsViewModel.php`, `app/Enums/ContactGroupingEnum.php`. API:
`GET /api/v1/vaults/{vault}/contacts` (`filter` = all, favourites or names-only; `query`; `sort` =
name, nickname, last-spoke or added; `direction`; `page`, `per_page` up to 100; each contact with
`is_favourite`, `is_partial`, `is_me`, `initials`, `avatar`, `last_interaction_at` and the vault's
list `columns`).

**Same feature on Android**: not built yet. The design draws both platforms from the same list.

## Clarifications

### Session 2026-12-02

- Q: The design's second line is the relationship to the person ("Ross's son"), which the contacts
  list of the API does not give. What does the second line show? → A: The vault's list columns, as
  the web's People screen shows them beside the name: the first value of the first column holding
  one, "last spoke" aside (it has its own place on the right).
- Q: The vault screen comes from the vault dashboard pull request #13, not in `main` when this branch
  was created. → A: #13 is merged; the branch was brought up to date with `main`.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - See everybody in a vault (Priority: P1)

From a vault, a person taps the People tab and sees the vault's people in the order the instance
answers (by name, as the web's People screen), grouped under their first letter, one rounded card
per letter. Each row shows the face (photo, else initials), the name, a star when the person is a
favourite, "Me" beside the person's own contact, a second line, and how long ago they last spoke
("2w", "1mo", "1y"), or "—" when never. More people load as the person scrolls.

**Why this priority**: It is the screen itself: the list of the people a vault holds, the most used
screen of Monica after the dashboard.

**Independent Test**: With a vault of 150 contacts on the web, open People in the app: every contact
listed on the web's People screen (Everybody) appears, in the same order, under the right letters,
with the same favourites and the same "last spoke".

**Acceptance Scenarios**:

1. **Given** a vault's dashboard, **When** the People tab is tapped, **Then** the People screen shows
   with People selected in the tab bar and the title "People".
2. **Given** a vault of 150 people, **When** the person scrolls to the end of the loaded rows, **Then**
   the next people load and append, until everybody the instance lists is shown.
3. **Given** consecutive people whose names start with the same letter, **When** shown, **Then** they
   sit in one card under that letter; a new letter starts a new card.
4. **Given** a favourite, **When** its row shows, **Then** a star follows the name, and VoiceOver reads
   "Favourite".
5. **Given** the person's own contact, **When** its row shows, **Then** "Me" follows the name and no
   "last spoke" is shown.
6. **Given** a contact never spoken to, **When** its row shows, **Then** the right side shows "—",
   read as "Never" by VoiceOver.
7. **Given** a vault holding nobody, **When** People shows, **Then** it says "Nobody here yet".

---

### User Story 2 - Find somebody (Priority: P1)

The person types in the search field. The list narrows to the people whose name or nickname
matches, as the web's search does. Clearing the field shows everybody again.

**Why this priority**: With more than a screenful of people, finding one is why the screen is opened.

**Independent Test**: Type "elo" in a French account holding "Élodie": she is listed, as on the web.
Type a name nobody has: "No Results" shows.

**Acceptance Scenarios**:

1. **Given** the list, **When** "ross" is typed, **Then** only the people the instance finds for "ross"
   show, grouped by letter as before.
2. **Given** a search with no result, **When** the instance answers nothing, **Then** "No Results" and
   "Check the spelling or try a new search." show.
3. **Given** a search, **When** the field is cleared or cancelled, **Then** the full list shows again.
4. **Given** the person types quickly, **When** several letters arrive, **Then** only the last search's
   answer is shown, never an older one arriving late.

---

### User Story 3 - Narrow to favourites or partial contacts (Priority: P2)

Under the search field, a segmented control offers Everybody, Favourites and Partial, as the web's
three filters (Everybody, Favourites, Partial contacts). Choosing one shows only those people;
search narrows within it.

**Why this priority**: The web offers these three groupings and partial contacts appear nowhere else.

**Independent Test**: Choose Favourites: only favourites show, the same as the web's Favourites
filter. Choose Partial: only partial contacts show, each with "Partial contact" on its second line.

**Acceptance Scenarios**:

1. **Given** Everybody selected, **When** Favourites is chosen, **Then** only the favourites show.
2. **Given** Partial chosen, **When** shown, **Then** only partial contacts show, as the web's "Partial
   contacts" filter lists them; Everybody never lists them, as on the web.
3. **Given** a filter and a search, **When** both are set, **Then** the list holds people matching both.
4. **Given** VoiceOver, **When** the control is focused, **Then** each option reads its name and
   whether it is selected.
5. **Given** a filter with nobody in it, **When** chosen, **Then** it says "Nobody here yet".

---

### User Story 4 - Jump to a letter (Priority: P2)

A column of the letters present in the list sits on the right edge. Tapping or sliding over a letter
scrolls to its card.

**Why this priority**: It is how iOS lists of people are browsed, and the design draws it.

**Independent Test**: In a list from A to W, tap "R": the R card is at the top of the screen.

**Acceptance Scenarios**:

1. **Given** the list, **When** shown, **Then** the index lists only the letters of the loaded people.
2. **Given** the index, **When** a letter is tapped, **Then** the list scrolls to that letter's card.
3. **Given** VoiceOver, **When** the index is focused, **Then** it can be adjusted letter by letter
   (swipe up and down), with no gesture-only action.

---

### User Story 5 - The People screen's chrome, as it will be (Priority: P3)

The screen carries every control of the design even where the feature behind it does not exist yet:
the account button, the vault switcher and the tab bar work as on the dashboard (Dashboard and
People selectable); the "More" button (sort and statistics), "Add somebody", the Things and
Knowledge tabs, and tapping a person are shown and do nothing yet.

**Why this priority**: It gives the screen its final shape so later features slot in, without adding
capability today.

**Independent Test**: Tap Dashboard in the tab bar: the dashboard shows; tap People: the list shows
again, scrolled where it was. VoiceOver reads More, Add somebody, Things and Knowledge as dimmed.

**Acceptance Scenarios**:

1. **Given** People, **When** Dashboard is tapped, **Then** the dashboard shows, and People brings the
   list back.
2. **Given** People, **When** the vault switcher picks another vault, **Then** that vault's People
   screen shows.
3. **Given** the More button, Add somebody, Things and Knowledge, **When** shown, **Then** they are
   disabled, perceivable as such without colour alone and read as dimmed.
4. **Given** a person's row, **When** tapped, **Then** nothing happens yet (the contact page does not
   exist in the app), and the row is not announced as a button.
5. **Given** the dashboard, **When** it shows, **Then** its People tab is no longer disabled.

---

### User Story 6 - Read the list offline (Priority: P2)

Offline, People shows the people the instance last answered for this vault and filter, with the
existing "Not up to date. Last updated…" notice. Online, it shows the copy at once, then the
instance's answer.

**Why this priority**: The constitution requires it, and finding a name or a face before meeting
somebody is a typical offline need.

**Independent Test**: Open People online, scroll to the end, go offline, relaunch: the same people
show with the notice; searching "ross" still finds Ross.

**Acceptance Scenarios**:

1. **Given** People was loaded online, **When** opened offline, **Then** the last answered people show
   with the notice saying since when.
2. **Given** no copy for this vault, **When** opened offline, **Then** the connection error shows with
   "Try again", as on the dashboard.
3. **Given** offline, **When** the person searches, **Then** the copy narrows to names and nicknames
   containing the text, ignoring case and accents.
4. **Given** offline, **When** "last spoke" is shown, **Then** it is computed against now.
5. **Given** the session ends, **When** the welcome screen shows, **Then** the People copy is erased
   with the rest of the offline copy.

---

### Edge Cases

- **A contact without a name**: the row shows "Unnamed contact", as the web does, under "#".
- **Names starting with a digit, a symbol or an accent**: digits and symbols go under "#"; an
  accented letter goes under its base letter (É under E), so the index stays A–Z then #.
- **An account that files people by family name**: the instance's order is kept; a letter card holds
  consecutive people sharing a first letter, so a letter may appear more than once rather than
  re-sorting the instance's answer.
- **A page that fails while scrolling**: the rows already shown stay; a "Try again" row ends the list.
- **The second line empty** (no value to show): the row shows the name alone, centred.
- **Very long names**: the name truncates on one line at default sizes and wraps at accessibility
  sizes; the star and "Me" stay visible.
- **Largest text sizes**: rows grow, the letter index stays usable or hides behind the search, every
  target stays at least 44 by 44 pt, and the last row clears the floating tab bar.
- **Light, dark and Increase Contrast**: text over the floating bars keeps 4.5:1 contrast.
- **Switching filters quickly**: only the latest filter's answer is shown.

## Requirements *(mandatory)*

### Functional Requirements

**Screen**

- **FR-001**: The People tab of a vault MUST show the People screen, titled "People" in large type,
  with People selected in the tab bar.
- **FR-002**: The screen MUST list the vault's people in the order the instance answers (by name),
  loading them page by page as the person scrolls, until all are shown.
- **FR-003**: Consecutive people sharing a first letter MUST be shown in one rounded card under that
  letter; names starting otherwise go under "#".
- **FR-004**: Each row MUST show the face (photo when there is one, initials otherwise, following the
  dashboard's rules), the name, a star for a favourite, "Me" for the person's own contact, a second
  line, and how long ago they last spoke in short form, or "—" when never and nothing for "Me".
- **FR-005**: The second line MUST show the first value of the first of the vault's list columns that
  holds one for this person, in the columns' order and written as the instance writes it, leaving
  out the "last spoke" column; nothing when none holds a value. A partial contact's second line MUST
  start with "Partial contact" ("Partial contact · …").
- **FR-006**: The app MUST compute neither the list, nor its order, nor who is a favourite, partial
  or "Me"; it only groups the instance's order by letter and words relative times.

**Search and filters**

- **FR-007**: The search field MUST narrow the list to the people the instance finds for the text
  (names and nicknames), within the chosen filter, showing only the answer to the latest text.
- **FR-008**: The segmented control MUST offer Everybody, Favourites and Partial, matching the web's
  filters (all, favourites, names-only), Everybody selected when the screen opens.
- **FR-009**: An empty answer MUST say "Nobody here yet" without a search, and "No Results" with
  "Check the spelling or try a new search." with one.

**Letter index**

- **FR-010**: A letter index MUST list the letters of the loaded people and scroll to a letter's card
  when tapped or slid over, adjustable letter by letter with VoiceOver.

**Chrome**

- **FR-011**: The top bar MUST be the vault's (account, vault switcher), with a "More" button for sort
  and statistics in place of the dashboard's search button.
- **FR-012**: The tab bar MUST let the person move between Dashboard and People; the dashboard's People
  tab MUST become enabled.
- **FR-013**: "More", "Add somebody", Things, Knowledge and tapping a person MUST be inert: the buttons
  shown disabled, perceivable without colour alone and announced as dimmed; rows not announced as
  buttons. No control leads to an empty or placeholder screen.

**Offline**

- **FR-014**: The offline copy MUST keep, per vault and filter, the people last answered (name,
  nickname, initials, favourite, partial, "Me", second line, last spoke, sync fields; never photos),
  and the screen MUST show it at once, then the instance's answer, and offline the "Not up to date"
  notice with since when.
- **FR-015**: Offline, search MUST narrow the copy to names and nicknames containing the text, ignoring
  case and accents.
- **FR-016**: The copy MUST be erased with the rest of the offline copy at every session end and after
  30 days without contact, by the existing erasure.

**Accessibility and language**

- **FR-017**: "People" carries the header trait and each letter is a heading; each row is one VoiceOver
  element reading the name, "Favourite" or "Me", the second line and when they last spoke ("Last
  spoke 2 weeks ago", "Never"); faces are not read separately; the reading order follows the screen.
- **FR-018**: Every target MUST be at least 44 by 44 pt; text meets 4.5:1 contrast in light, dark and
  Increase Contrast; everything stays usable at the largest accessibility text size; scrolling to a
  letter respects Reduce Motion.
- **FR-019**: Every new text MUST exist in English and French, reusing the web's wording and its French:
  People (Personnes), Everybody (Tout le monde), Favourites (Favoris), Partial (Partiels), Partial
  contact (Contact partiel), Search names and nicknames (Rechercher un nom ou un surnom), Nobody here
  yet (Personne ici pour le moment), Unnamed contact (Contact sans nom), Favourite (Favori), Last spoke
  (Dernier échange), Add somebody (Ajouter quelqu'un), Statistics (Statistiques), and iOS's own "No
  Results" wording.

### Key Entities *(include if feature involves data)*

- **People list**: the people of one vault for one filter and search, in the instance's order, how
  many there are in all, and when it was last answered.
- **Person row**: one contact: identifier, name, nickname, initials, photo address (never kept
  offline), favourite, partial, "Me", the second line's text, and when they last spoke.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: For every test vault and filter, the people listed and their order match the web's People
  screen at the same moment.
- **SC-002**: With a copy on the phone, People shows rows in under half a second after tapping the tab;
  without one, the first rows show within 2 seconds in 95% of cases online.
- **SC-003**: A search result shows within 1 second of the last keystroke in 95% of cases online.
- **SC-004**: Any person of a 500-person vault is reachable in at most two actions (a letter, then a
  scroll, or a search).
- **SC-005**: Offline, 100% of the people loaded online are listed from the copy and findable by name.
- **SC-006**: Every state (full, searching, no result, empty filter, offline, page failed) passes the
  Accessibility Inspector audit in light and dark and at the largest accessibility text size, and
  reads as described with VoiceOver.
- **SC-007**: No text appears in English when the phone is in French.

## Assumptions

- The People screen lives in the vault screen of `006-vault-dashboard`.
- The second line's columns are the ones the vault chose on the web ("Customise view"), or the
  instance's defaults until somebody chooses; the app does not change them.
- The web is the reference for what is listed and in which order; the design for how it looks. The
  design's Android-only parts (people count beside the title, "Sorted by name" row) are left out on
  iOS, as the design's iOS frame leaves them out.
- "Last spoke" is the instance's `last_interaction_at`, worded short in the row ("2w", "1mo") and in
  full for VoiceOver.
- Sorting, statistics, adding somebody, the contact page, categories, the vault's chosen columns
  editor ("Customise view"), selection and bulk actions come in later features.
- The list is fetched 100 people per page, the API's largest page.
- The offline search is a plain substring match; online, the instance's search wins.
