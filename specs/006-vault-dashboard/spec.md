# Feature Specification: Vault Dashboard

**Feature Branch**: `2026-12-02-vault-dashboard`

**Created**: 2026-12-02

**Status**: Draft

**Input**: User description: "implement the detail of a vault as in this design for ios" (Claude
Design project, page `Vault Android.dc.html`, frame "iOS · Vault sections (v2)").

**Builds on**: `specs/003-vaults-list` (opening a vault from the list, the placeholder vault screen
this feature replaces), `specs/004-offline-reading` (the offline copy) and
`specs/005-vaults-list-details` (faces, photos and relative times).

**Design**: frame "iOS · Vault sections (v2)": a large "Dashboard" title, then one rounded card per
section, each with a tinted icon, its title, a count and a chevron that folds it, three rows, and a
"See all" link. Above, floating round buttons: account, the vault's name opening a menu of vaults
("All my vaults" at the bottom), search. Below, a floating bar of four tabs (Dashboard, People,
Things, Knowledge) beside a round "Add contact" button.

**Web app reference**: `resources/views/app/vaults/show.blade.php`,
`app/ViewModels/Vaults/VaultDashboardViewModel.php`, `VaultDashboardAttention.php`,
`DashboardTimelineBlock.php`. API: `GET /api/v1/vaults/{vault}/life-events`,
`GET /api/v1/vaults/{vault}/reminder-occurrences`, `GET /api/v1/vaults/{vault}/contacts`
(`filter=favourites`, `sort=last-viewed`, added by Monica PR #8114), and the contact photo endpoint
already used by the vaults list.

**Same feature on Android**: not built yet. The design draws both platforms from the same sections.

## Clarifications

### Session 2026-12-02

- Q: The design shows both a "Reminders" section and a "Needs your attention" section with rows such
  as "No contact in the last six months". On the web, "Needs your attention" is the reminders. Which
  sections? → A: Follow the web: Timeline, Needs your attention (the reminder dates overdue, today and
  in the next seven days), Favourite people, Recently viewed. The design's look is kept.
- Q: Recently viewed needs the contacts sorted by when they were last opened, which the API could not
  do. → A: Monica now sorts contacts by `last-viewed` (PR #8114). Recently viewed is in this feature.
- Q: The bottom bar, search and "Add contact" lead to screens that do not exist yet. Include them? →
  A: Full chrome as in the design; the controls of features that do not exist yet are shown disabled.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - See what is happening in a vault (Priority: P1)

A person opens a vault from the list and lands on its dashboard, titled "Dashboard". Four sections
follow, in the web's order: Timeline, Needs your attention, Favourite people, Recently viewed. Each
section shows its title, how many items it holds, and its first rows:

- **Timeline**: the three latest life events before today, the most recent first, each with its name,
  who was there ("With Phoebe Buffay, Richard Burke") and how long ago it happened ("4 days ago").
  The count is every life event before today.
- **Needs your attention**: the reminder dates that are overdue, due today, or in the next seven
  days, as the web dashboard lists them, each with the reminder's name, the contact it is about and
  when it falls ("in 8 days", "today", "3 days ago"). The count is all of them.
- **Favourite people**: the vault's favourites, in name order, with their face and name. The count is
  all of them.
- **Recently viewed**: the last five people whose page was opened, the latest first, with their face,
  name and when ("Today", "Yesterday", "3 days ago"). People never opened are not listed. The
  count is how many are listed.

**Why this priority**: This is what the screen is for: it is what a person sees every time they open
a vault, and the first real content of a vault in the app.

**Independent Test**: With a vault holding life events, reminders due this week, favourites and
contacts opened on the web, open the vault in the app: the four sections show the same items and
counts as the web dashboard of that vault at the same moment.

**Acceptance Scenarios**:

1. **Given** a vault with five past life events, **When** the dashboard shows, **Then** Timeline counts
   5 and lists the three most recent, each with its name, participants and how long ago.
2. **Given** a vault with one overdue reminder date, one today and one in four days, **When** the
   dashboard shows, **Then** Needs your attention counts 3 and lists them overdue first, then today,
   then upcoming, as the web does.
3. **Given** a vault with twelve favourites, **When** the dashboard shows, **Then** Favourite people
   counts 12 and lists the first three in name order, and "All favourites" follows.
4. **Given** contacts opened on the web two hours ago and yesterday, **When** the dashboard shows,
   **Then** Recently viewed lists them latest first, saying "Today" and "Yesterday".
5. **Given** a section that holds more items than it shows, **When** it is shown, **Then** a link
   follows its rows ("See the whole timeline", "All reminders", "All favourites"), shown disabled
   while the screen it leads to does not exist in the app.
6. **Given** a section with nothing in it, **When** it is shown, **Then** it says so in the web's
   words ("Nobody here yet", "Nobody opened yet", "Nothing here yet") instead of rows.
7. **Given** a face whose contact has a photo, **When** the row shows, **Then** the photo appears;
   otherwise the contact's initials, as on the vault cards.

---

### User Story 2 - Fold the sections I do not need (Priority: P2)

Each section header is a button that folds and unfolds the section. Folded, only its header shows,
with the count, and the chevron points to the side; unfolded, the chevron points down. Every section
starts unfolded.

**Why this priority**: The design makes the dashboard a stack of sections a person can skim; folding
keeps the one they care about in view on a small screen.

**Independent Test**: Fold Favourite people: only its header and count remain; unfold it: its rows
come back. VoiceOver says the header is a button and whether it is expanded or collapsed.

**Acceptance Scenarios**:

1. **Given** an unfolded section, **When** its header is tapped, **Then** its rows and link hide, its
   count stays, and the chevron turns.
2. **Given** a folded section, **When** its header is tapped, **Then** its rows show again.
3. **Given** VoiceOver, **When** a header is focused, **Then** it reads the title, the count, "button"
   and the expanded or collapsed state, and folding is reachable without a gesture.
4. **Given** Reduce Motion, **When** a section folds, **Then** it changes without a sliding animation.

---

### User Story 3 - Move between vaults from the dashboard (Priority: P2)

The top of the screen shows, as floating round buttons: the account button (the person's initials,
opening the account sheet as on the vaults list), the vault's tile and name with a chevron, and a
search button. Tapping the vault's name opens a menu of the person's vaults, each with its name,
the number of contacts ("25 contacts · Default") and its tile, a checkmark on the current one, and
"All my vaults" at the bottom.

**Why this priority**: People with several vaults switch often; going back to the list each time is
the one thing the design adds on top of the web's dashboard.

**Independent Test**: With three vaults, open one, tap its name: the menu lists the three with the
current one checked; choose another: its dashboard shows; choose "All my vaults": the vaults list
shows.

**Acceptance Scenarios**:

1. **Given** the dashboard of a vault, **When** the vault's name is tapped, **Then** a menu lists every
   vault in the vaults list's order, the current one checked.
2. **Given** the menu, **When** another vault is chosen, **Then** that vault's dashboard shows.
3. **Given** the menu, **When** "All my vaults" is chosen, **Then** the vaults list shows.
4. **Given** the account button, **When** it is tapped, **Then** the account sheet opens, as from the
   vaults list.
5. **Given** the search button, **When** it is shown, **Then** it is disabled, and VoiceOver says
   "Search, dimmed", until search exists in the app.

---

### User Story 4 - The vault's tabs, as they will be (Priority: P3)

At the bottom, a floating bar shows four tabs, Dashboard, People, Things and Knowledge, with
Dashboard selected, and a round "Add contact" button beside it. Only Dashboard works for now:
People, Things, Knowledge and Add contact are shown disabled until those features exist.

**Why this priority**: It gives the vault the shape it will keep, so later features slot in without
redrawing the screen, but it adds no capability today.

**Independent Test**: The bar shows four tabs, Dashboard selected; VoiceOver reads each tab with its
selected or dimmed state; tapping a disabled tab or the add button does nothing.

**Acceptance Scenarios**:

1. **Given** the dashboard, **When** it shows, **Then** the tab bar shows Dashboard selected and People,
   Things, Knowledge dimmed, and the Add contact button dimmed.
2. **Given** VoiceOver, **When** the bar is read, **Then** each tab says its name, "tab", and "selected"
   or "dimmed"; the add button says "Add contact, dimmed".
3. **Given** the bar floats over the sections, **When** the dashboard is scrolled to the end, **Then**
   the last section is fully visible above the bar.

---

### User Story 5 - Read the dashboard offline (Priority: P2)

Offline, the dashboard shows what the instance last answered for this vault, with the existing "Not
up to date. Last updated…" notice. Online, it shows the copy at once, then the instance's answer.

**Why this priority**: The constitution requires it, and the dashboard is what a person checks right
before seeing someone ("whose birthday is it this week?").

**Independent Test**: Open a vault's dashboard online, go offline, relaunch: the four sections show
the same rows and counts, with the notice saying since when.

**Acceptance Scenarios**:

1. **Given** the dashboard was loaded online, **When** it is opened offline, **Then** each section shows
   its last rows and counts, and the screen says it is not up to date and since when.
2. **Given** no copy of this vault's dashboard, **When** it is opened offline, **Then** the connection
   error shows with "Try again", as the vault screen does today.
3. **Given** the copy shown, **When** a relative time is shown ("4 days ago", "in 8 days"), **Then** it
   is computed against now, not frozen at the time of the copy.
4. **Given** a face had a photo, **When** shown offline, **Then** it shows the contact's initials.
5. **Given** the session ends, **When** the welcome screen shows, **Then** the dashboard's copy has been
   erased with the rest of the offline copy.

---

### Edge Cases

- **A section that fails while the others answer** (one request refused or timed out): the other
  sections show; that one shows its last copy said not up to date, or a short error with "Try again"
  when it has none. One failing section never blanks the screen.
- **The vault deleted since it was opened** (on the web): the screen says the vault no longer exists
  and offers to go back to the list, as today.
- **A life event with no participant listed** (all of them partial or deleted): the row shows its name
  without the "With…" line.
- **A life event whose day is only known to the month or year**: "how long ago" uses what is known
  ("in March 2024"), never an invented day.
- **Many participants**: the "With…" line wraps to at most two lines and ends with an ellipsis.
- **A reminder date about a group or a record rather than a contact**: the row names what it is about
  and shows the reminder icon instead of a face.
- **A vault with no "me" contact, no life event, no reminder**: the sections show their empty states;
  the screen is still useful (switcher, tabs).
- **A contact opened only in the app**: the app records no visit (no contact screen yet), so it does
  not appear in Recently viewed until opened on the web or read through the API.
- **An older instance without `sort=last-viewed`**: Recently viewed is left out rather than shown in a
  wrong order.
- **The vault menu with one vault**: it lists that vault, checked, and "All my vaults".
- **Largest text sizes**: titles and rows wrap, counts stay beside their titles or move under them,
  the floating bars keep their 44 pt targets, and every section stays reachable by scrolling.
- **Light and dark, Increase Contrast**: the floating glass bars keep 4.5:1 text contrast over any
  content scrolled under them.

## Requirements *(mandatory)*

### Functional Requirements

**Screen**

- **FR-001**: Opening a vault MUST show its dashboard, replacing today's placeholder vault screen,
  titled "Dashboard" in large type.
- **FR-002**: The dashboard MUST show four sections in this order: Timeline, Needs your attention,
  Favourite people, Recently viewed, each with a tinted icon, its title, its count and a fold control.
- **FR-003**: Each section MUST show at most three rows, then a link to the whole list when it holds
  more. Links to screens the app does not have yet MUST be shown disabled.
- **FR-004**: Each section with nothing in it MUST say so with the web's empty-state wording.

**Sections**

- **FR-005**: Timeline MUST list the latest life events before today, the most recent first, with the
  life event's name, its participants and how long ago it happened, and count every life event before
  today, as the instance answers them.
- **FR-006**: Needs your attention MUST list the vault's reminder dates that are overdue, due today
  and due in the next seven days, as the instance answers them (the same dates as the web dashboard),
  in that order, with the reminder's name, whom it is about and when it falls, and count them all.
- **FR-007**: Favourite people MUST list the vault's favourites as the instance answers them, with
  face and name, and count them all.
- **FR-008**: Recently viewed MUST list up to five people of the vault the instance reports as viewed,
  latest first, with face, name and the day they were viewed ("Today", "Yesterday", "3 days ago"),
  and MUST NOT list people never viewed.
- **FR-009**: The app MUST compute none of these lists or counts itself; it only chooses how many
  rows to show and words relative times.
- **FR-010**: Faces MUST follow the vault cards' rules: photo with the existing session when there is
  one, initials otherwise, a generic shape when no initials can be drawn; photos never kept on disk.

**Folding**

- **FR-011**: Each section header MUST fold and unfold its section, keep its count visible when folded,
  and expose its expanded state to assistive technologies. Every section starts unfolded each time the
  dashboard opens.

**Vault switcher and account**

- **FR-012**: The top bar MUST show the account button (opening the existing account sheet), the
  current vault's tile and name opening the vault menu, and a search button.
- **FR-013**: The vault menu MUST list every vault in the vaults list's order with its name, its
  number of contacts, "Default" for the default vault, its tile and a checkmark on the current one,
  then "All my vaults", which returns to the vaults list. Choosing a vault MUST show its dashboard.
- **FR-014**: The vault menu MUST work offline from the copy of the vaults list.

**Tabs**

- **FR-015**: A floating tab bar MUST show Dashboard (selected), People, Things and Knowledge, and a
  round "Add contact" button beside it.
- **FR-016**: Search, People, Things, Knowledge and Add contact MUST be shown disabled, perceivable as
  such without colour alone and announced as dimmed, until their features exist. No control leads to
  an empty or placeholder screen.

**Offline**

- **FR-017**: The offline copy MUST keep, per vault, each section's rows and counts as last answered,
  with the sync fields every record carries, and the dashboard MUST show it at once, then the
  instance's answer, and offline the "Not up to date" notice with since when.
- **FR-018**: Each section MUST be updated and kept on its own: a section the instance answered
  replaces its copy even when another section failed.
- **FR-019**: Relative times MUST be computed against now when shown, including from the copy.
- **FR-020**: The dashboard's copy MUST be erased with the rest of the offline copy at every session
  end and after 30 days without contact, by the existing erasure.

**Accessibility and language**

- **FR-021**: Headings carry the header trait; each row is one VoiceOver element reading its title,
  its second line and its time; faces and icons are not read separately; the reading order follows
  the screen, top bar first and tab bar last.
- **FR-022**: Every target, floating buttons and tabs included, MUST be at least 44 by 44 pt; folding
  respects Reduce Motion; text meets 4.5:1 contrast over the floating bars' blurred backgrounds, in
  light, dark and Increase Contrast; everything stays usable at the largest accessibility text size.
- **FR-023**: Every new text MUST exist in English and French, reusing the web's wording and French
  translations: Dashboard (Tableau de bord), Timeline (Chronologie), Needs your attention (À traiter),
  Favourite people (Personnes favorites), Recently viewed (Consultés récemment), All reminders (Tous
  les rappels), All favourites (Tous les favoris), Nobody here yet (Personne ici pour le moment),
  Nobody opened yet (Aucune page ouverte pour le moment), Today (Aujourd'hui), Yesterday (Hier),
  Your vaults (Vos coffres), Search (Rechercher), People (Personnes), Things (Objets), Knowledge
  (Connaissances), with plural forms for counts.

### Key Entities *(include if feature involves data)*

- **Vault dashboard**: the dashboard of one vault: its four sections and when each was last answered.
- **Timeline entry**: one life event: identifier, name, type, day and how precisely it is known,
  participants' names.
- **Attention entry**: one reminder date: identifier, reminder's name, what it is about (contact name
  and identifier, or group), its day, and whether it is overdue, today or upcoming.
- **Person entry**: one contact in Favourite people or Recently viewed: identifier, name, photo address
  (never kept offline) and, for Recently viewed, when it was viewed.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: For every test vault, the items and counts of the four sections match the web dashboard
  of the same vault at the same moment.
- **SC-002**: With a copy on the phone, the dashboard shows content in under half a second after
  tapping a vault; without one, all sections show within 2 seconds in 95% of cases online.
- **SC-003**: Switching to another vault through the menu takes two taps from any dashboard.
- **SC-004**: Offline, 100% of the sections shown online show the same rows and counts from the copy,
  with relative times still correct.
- **SC-005**: Every state (full, empty sections, folded, menu open, offline, one section failed) passes
  the Accessibility Inspector audit in light and dark and at the largest accessibility text size, and
  reads as described with VoiceOver.
- **SC-006**: No text appears in English when the phone is in French.

## Assumptions

- The web dashboard is the reference for what each section holds; the design is the reference for how
  it looks. Where they differ (the design's separate Reminders section and its "no contact in six
  months" rows), the web wins (see Clarifications).
- Rows are not tappable yet: contact pages, life event pages and the reminders list do not exist in the
  app. Rows become links when those screens arrive, in their own features.
- Timeline shows life events before today, as the web dashboard's "past" view, not upcoming ones; the
  count is every life event before today (the instance's "past" slice).
- "Viewed" means what the instance records: a page opened on the web, or a contact read through the
  API or an assistant. The app records nothing itself until it has a contact screen.
- Fold states are not remembered between visits; every section opens unfolded.
- The vault menu reuses the vaults list and its offline copy; it adds no request of its own.
- The instance in use includes Monica PR #8114 (`sort=last-viewed`); older instances leave Recently
  viewed out.
- The design's "Add life event" action of the web dashboard is not part of this feature.
