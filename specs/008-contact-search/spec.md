# Feature Specification: Contact Search

**Feature Branch**: `2026-12-02-contact-search`

**Created**: 2026-12-02

**Status**: Draft

**Input**: User description: "check what has been done on https://github.com/monicahq/android/pull/17
for android, and do the same for ios, while respecting the ios design language and principles"

**Builds on**: `specs/006-vault-dashboard` (the vault's top bar, where the search button is shown
disabled today), `specs/007-contacts-list` (faces, rows, People's search field and its offline copy)
and `specs/004-offline-reading` (the offline copy and the "Not up to date" notice). This feature turns
the dashboard's search button on.

**Same feature on Android**: `../android/specs/008-contact-search` (monicahq/android#17, merged). The
behaviour is the same; what differs is how iOS shows it (see "How it looks on iOS" below).

**Web app reference**: `resources/views/app/vaults/search/index.blade.php` and `_row.blade.php`,
`app/ViewModels/Vaults/SearchViewModel.php`, `app/Actions/SearchRecords.php`, the shell's "Search
this vault" button. API: `GET /api/v1/vaults/{vault}/search` with `query`, `scope` (vault, account),
`group`, `page`, `per_page` (`resources/docs/api/21-search.php`). No change to the Monica API.

**How it differs from People's search field**: People's field narrows the list by name and nickname
only. The vault search looks for every word typed in names, in the values written on a contact, and
in the names of the people linked to them ("Schrute Farms" finds Dwight through his employer). It is
the same search as the web's Search page.

**How it looks on iOS**: there is no design for this screen. It follows the iPhone's own search
screens (Contacts, Mail, Settings) rather than Android's layout:

- It is pushed from the dashboard like any vault screen: the system back button and the edge swipe
  return to it. Neither the vault switcher nor the floating tab bar shows on it.
- Its title is "Search", large, and the system search bar sits under it, already active with the
  keyboard up, with its own clear button and the keyboard's blue "Search" key.
- "This vault" and "Every vault" are a segmented control right under the search field, like Mail's
  "All Mailboxes / Current Mailbox" scope bar, but shown at all times (the system scope bar hides
  when the search is cancelled), so the choice is always visible.
- Results are a plain inset-grouped list, rows looking like People's rows (face, name, second line).
- "Nothing found" and "Nothing searched yet" are the system's empty-content screen (a magnifying
  glass, a title and a line of text), as iOS shows "No Results".
- Offline, the existing "Not up to date" notice style of People shows above the results.

## Clarifications

### Session 2026-12-02

- Q: Offline, what does the search screen do? → A: (carried over from the Android spec's
  clarification) It searches the copy of People already kept on the phone (names and second lines of
  the people loaded), says the results are partial and since when, and asks the instance again once
  back online. Nothing more is stored for search.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Find a contact from anything written on them (Priority: P1)

From a vault's dashboard, the person taps the search button (magnifying glass) in the top bar. The
Search screen slides in, its search bar active with the keyboard up and the placeholder "A name, a
word, a detail". Under the scope control, before anything is typed, the screen shows "Nothing searched
yet" with the line "Finds people by their name, what is written on them, and the people linked to
them." (the web's line also names life events and other records, which this screen does not list).
The person types "farms". After a short pause in typing, the instance is
asked and the people found are listed, best match first, under a line such as "1 result for “farms”
in this vault". Each row shows the contact's face (initials), the name and, when the words were found
elsewhere than in the name, where: the label of the value and its text ("Employer · Schrute Farms"),
or only the label for a link or a sensitive value. The words typed are shown in bold in the name and
the text. An archived contact carries an "Archived" tag.

**Why this priority**: Finding someone from a detail (a company, a city, a pet's name, a partner) is
what people use Monica's search for; People's field only knows names.

**Independent Test**: In a vault where Dwight Schrute's employer is "Schrute Farms", search "farms":
one result, Dwight, with "Employer · Schrute Farms", "Farms" in bold; search "dwight": Dwight, with
no second line.

**Acceptance Scenarios**:

1. **Given** a vault's dashboard, **When** the search button is tapped, **Then** the Search screen of
   that vault is pushed, its search bar active with the keyboard up, "This vault" chosen, and
   "Nothing searched yet" shown.
2. **Given** the Search screen, **When** the person types and pauses, **Then** the instance is asked
   once for the text typed, and only the answer to the latest text is shown.
3. **Given** one or no letter or digit typed, **When** typing pauses, **Then** nothing is asked and the
   screen says "Type at least two letters or digits to search."
4. **Given** a search that finds people, **When** the answer comes, **Then** the count line says how
   many people were found, for which words, and in which scope, with the web's wording.
5. **Given** a contact found through a value, **When** its row shows, **Then** it shows the value's
   label and text with the words in bold; through a link or a sensitive value, only the label.
6. **Given** a search that finds nobody, **When** the answer comes, **Then** the empty-content screen
   says "Nothing matches “…”" and "Try another spelling, or search every vault."
7. **Given** more people found than one page, **When** the person scrolls near the end, **Then** the
   next people load below, without repeating or skipping anybody.
8. **Given** the Search screen, **When** the field is cleared, **Then** the results go away and
   "Nothing searched yet" shows again.
9. **Given** the Search screen, **When** the back button is tapped or the person swipes from the left
   edge, **Then** the dashboard shows again.
10. **Given** results, **When** the person scrolls the list, **Then** the keyboard goes away so the
    whole list can be read.

---

### User Story 2 - Search offline, and when the instance cannot answer (Priority: P2)

Offline, the screen searches the people already kept on the phone by People (their names and second
lines, such as email and phone) instead of the instance. A notice above the results says it is
offline, that only the names and details of the people kept on this iPhone are searched, and since
when that copy dates. The rows look the same, without "where it was found" lines for values the copy
does not hold. Back online, Try Again (or a new text) asks the instance and the notice goes away.
When the instance says its search engine cannot be reached, the screen shows the web's "Search is
unavailable right now" and "The search engine of this instance cannot be reached. Everything else
works, and what you save now will be found once it is back." Any other error says what happened and
offers Try Again.

**Why this priority**: Monica is where people look someone up right before seeing them, often without
network; and the search engine is a separate service on the instance. The person must find what the
phone knows, and must know when the answer is partial rather than believe nobody matches.

**Independent Test**: Open People in vault "Work" online, then turn on Airplane Mode. Search "pam":
Pam Beesly shows under the offline notice with the copy's date. Search "farms": nothing, with the
offline notice and the hint that only names and kept details are searched. Back online, Try Again
shows Dwight. With the instance answering "unavailable", the web's notice shows.

**Acceptance Scenarios**:

1. **Given** no connection and a copy of People for the vault, **When** a search is asked, **Then**
   the people of the copy whose name or second line holds every word typed are listed, by name, under
   the offline notice with the copy's date.
2. **Given** no connection and an offline search that finds nobody, **When** the answer comes,
   **Then** the screen says nothing matches among the people kept on this iPhone, not that nobody in
   the vault matches, and offers Try Again.
3. **Given** no connection and no copy of People for the vault, **When** a search is asked, **Then**
   the screen says searching needs a connection and offers Try Again; the text stays in the field.
4. **Given** offline results, **When** the connection comes back and Try Again is tapped (or the text
   changes), **Then** the instance is asked and its answer replaces the offline results and notice.
5. **Given** the instance's search engine is down, **When** a search is asked, **Then** the web's
   "Search is unavailable right now" notice shows, with its explanation.
6. **Given** a page that fails while scrolling, **When** the error comes, **Then** the people already
   shown stay and a Try Again row at the end loads that page again.
7. **Given** the session ends while searching, **When** the instance refuses the token, **Then** the
   app leaves for the welcome screen as everywhere else.

---

### User Story 3 - Search every vault (Priority: P3)

The segmented control under the field offers "This vault" and "Every vault", as on the web. With "Every
vault", the people found in any vault of the account are listed, each with its vault's name, and the
count line says "in every vault". The empty message then says "Try another spelling or a shorter
word."

**Why this priority**: Someone who keeps family and work in two vaults does not always remember where
a person is; the web offers it, but searching the current vault covers most uses.

**Independent Test**: With Pam in vault "Family" and the search opened from vault "Work", search "pam":
nothing in this vault; choose "Every vault": Pam, with "Family" shown on her row.

**Acceptance Scenarios**:

1. **Given** the Search screen, **When** it opens, **Then** "This vault" is chosen.
2. **Given** a search, **When** "Every vault" is chosen, **Then** the same text is searched again
   across the account, and each row shows its vault's name.
3. **Given** "Every vault" finds nobody, **When** the answer comes, **Then** the hint says "Try
   another spelling or a shorter word."

---

### Edge Cases

- **Typing letter by letter**: one request after the person stops typing, not one per letter; an
  answer to an older text never replaces the answer to the newer one.
- **The keyboard's Search key**: asks at once, without waiting for the pause, and hides the keyboard.
- **Cancel / clear**: the search bar's clear button empties the field and shows "Nothing searched
  yet"; the screen keeps its search bar (there is no separate Cancel that closes the screen; back does).
- **Spaces only, or one letter and punctuation**: treated as too short; nothing is asked.
- **Text over 255 characters**: the field stops accepting characters at 255.
- **Rotation, the app going to the background and coming back**: the text, the scope and the results
  stay. After the system ended the app in the background, it reopens on the list of vaults, as every
  screen of the app does today (no screen restores its place yet).
- **Too many requests**: when the instance refuses for too many requests, the generic error with
  Try Again shows.
- **Instance temporarily unavailable** (HTTP 503 outside search, maintenance): every screen, not only
  search, says the instance is unavailable for a moment rather than "unexpected answer".
- **Life events and other kinds of record**: the instance can find them, but this feature lists people
  only (see Assumptions).
- **The same contact found by several words**: shown once, as the instance answers.
- **Offline, a person kept under several filters** (Everybody and Favourites): listed once.
- **Offline with "Every vault"**: the copies of every vault kept on the phone are searched; vaults
  never opened on People are not, and the notice says so.
- **Offline matching**: every word typed must appear in the name or the second line, in any order,
  ignoring case and accents; typing mistakes are not tolerated as the instance tolerates them.
- **Connection lost while scrolling online results**: the people shown stay; the page that failed
  offers Try Again. The screen does not switch to offline results by itself.
- **A contact with no name** (partial contact): shown with the name the instance gives.
- **VoiceOver**: each row is read as one element (name, "Archived", the vault, where the words were
  found); the count line and the states (too short, nothing found, offline, unavailable) are announced
  when they change; the scope is read as a segmented control with the chosen segment selected.
- **Largest accessibility text sizes**: rows and the count line wrap, the scope control stays usable (its
  segments may grow taller), nothing is cut.

## Requirements *(mandatory)*

### Functional Requirements

**Opening**

- **FR-001**: The dashboard's search button MUST be enabled and push the Search screen of the current
  vault; the back button and the edge swipe MUST return to the dashboard.
- **FR-002**: The screen MUST open with the search bar active and the keyboard shown, "This vault"
  chosen, and the "Nothing searched yet" state. The vault's floating top bar and tab bar MUST NOT show
  on it.

**Searching**

- **FR-003**: The text MUST be sent to the instance after a short pause in typing, or at once with the
  keyboard's Search key; only the answer to the latest text and scope MUST be shown.
- **FR-004**: A text holding fewer than two letters or digits MUST NOT be sent; the screen MUST say
  "Type at least two letters or digits to search."
- **FR-005**: Results MUST be the people the instance finds, in its order (best match first), loading
  further pages as the person scrolls.
- **FR-006**: The count line MUST say how many people were found, for which words, and where ("in this
  vault" or "in every vault"), with the web's wording and plurals.
- **FR-007**: When nobody is found, the screen MUST say "Nothing matches “…”" with the hint matching
  the scope, as on the web, in the system's empty-content style.
- **FR-008**: Clearing the field MUST remove the results and show "Nothing searched yet".
- **FR-009**: The text, scope and results MUST survive rotation and the app going to the background.
  After the system ends the app, it reopens where every screen does today (the list of vaults).
- **FR-009a**: Scrolling the results MUST hide the keyboard.

**Rows**

- **FR-010**: Each row MUST show the face (initials, as on People), the name, an "Archived" tag for an
  archived contact, and with "Every vault" the vault's name.
- **FR-011**: When the instance says the words were found in a value, the row MUST show its label and
  text; for a link or a sensitive value, the label only; when found in the name, nothing more.
- **FR-012**: The words typed MUST be shown in bold in the name and the text, ignoring case and accents
  as the instance does; bold MUST NOT be the only way the row says why it was found (the label says it).
- **FR-013**: Rows MUST NOT open anything until the contact screen exists; they are not announced as
  buttons and show no disclosure chevron.

**Scope**

- **FR-014**: "This vault" and "Every vault" MUST be a segmented control under the search field,
  always visible; changing it MUST ask again for the current text.

**Offline and errors**

- **FR-015**: Online, search MUST be answered by the instance; its answers MUST NOT be kept on the
  phone (the named exception of Principle VIII for searches answered by the server).
- **FR-015a**: Offline, the screen MUST search the copy of People already kept on the phone for the
  chosen scope: a person matches when every word typed appears in their name or second line, ignoring
  case and accents. Results MUST be listed once each, by name, under a notice saying the search is
  offline, covers only the names and details of the people kept on this iPhone, and since when the
  oldest copy used dates. Nothing new MUST be stored for search.
- **FR-015b**: Offline with no copy for the scope, the screen MUST say searching needs a connection,
  keep the text, and offer Try Again. Offline with no match, it MUST say nothing matches among the
  people kept on this iPhone, never that nobody matches.
- **FR-015c**: Try Again, a new text or a new scope MUST ask the instance first and fall back to the
  copy only when the instance cannot be reached.
- **FR-016**: When the instance says its search engine cannot be reached, the screen MUST show the
  web's "Search is unavailable right now" notice and explanation.
- **FR-017**: Any other error MUST say what happened, using the app's existing error wording, and
  offer Try Again; a page that fails while scrolling MUST keep the people already shown.
- **FR-017a**: An instance answering that it is temporarily unavailable (HTTP 503) MUST be told as such
  on every screen of the app, not as an unexpected answer.
- **FR-018**: A session the instance ends MUST lead to the welcome screen as everywhere else.

**Accessibility and language**

- **FR-019**: The search field MUST be read with the label "Search for" and the hint "A name, a word, a
  detail"; the scope MUST be read as a segmented control with the chosen segment selected; each
  row MUST be one VoiceOver element; the count line and state messages MUST be announced when they
  change; the screen's title carries the header trait.
- **FR-020**: Every target MUST be at least 44 by 44 pt; text, including bold words, meets 4.5:1
  contrast and controls 3:1, in light, dark and Increase Contrast; the screen MUST stay usable at the
  largest accessibility text size; any animation respects Reduce Motion; Full Keyboard Access and
  Voice Control reach the field, the scope, Try Again and back.
- **FR-021**: Every new text MUST exist in English and French, reusing the web's wording and its
  `fr_FR.json` translations ("Rechercher", "Un nom, un mot, un détail", "Ce coffre", "Tous les
  coffres", "Aucune recherche pour l’instant", "La recherche est indisponible pour le moment",
  ":count résultat pour « :query » dans ce coffre"...).

### Key Entities

- **Search**: the text typed, the scope (this vault or every vault), and the vault it was opened from.
- **Person found**: a contact the instance found: its identifier, name, vault (identifier and name),
  whether it is archived, and where the words were found (a label and an optional text, or nothing
  when found in the name).
- **Results**: the people found so far, their total, whether another page exists, and whether they
  come from the instance or from the phone's copy (with the copy's date).
- **Copy of People** (existing, from `specs/007-contacts-list`): per vault and filter, the people last
  loaded with their names and second lines; read only by the offline search.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: From a vault's dashboard, a person finds a contact from a detail that is not their name
  (an employer, a city) in under 10 seconds.
- **SC-002**: Typing a word of 8 letters at a normal pace asks the instance at most twice.
- **SC-003**: Every result the web's Search page lists under People for the same text and scope is
  listed by the app, in the same order.
- **SC-004**: Offline, a person kept on the phone is found by name in under 10 seconds, and 100% of
  offline results carry the notice saying they are partial and since when; offline or with the
  search engine down, no search ever ends on the online "Nothing matches" message.
- **SC-005**: Every state of the screen passes the Accessibility Inspector audit and reads as
  described with VoiceOver, at the largest accessibility text size, in English and French, in light
  and dark.
- **SC-006**: No text appears in English when the phone is in French.

## Assumptions

- "Contacts" means people: the app lists the People group of the vault search only. Entities and life
  events, which the instance can also find, wait for their own screens.
- The search is the web's vault search, not People's name filter, which stays as it is.
- The screen follows the iPhone's standard search screens (see "How it looks on iOS"); Android's
  layout (round field, back arrow, chips) is not copied.
- Faces show initials on a neutral colour: the search answer gives neither photo nor colour, and
  fetching each contact for them is not worth the extra requests.
- The pause before searching is the same as People's; pages hold 25 people, the instance's default.
- Rows do not open the contact until the contact screen is specified (the same rule as People's rows).
- Searching does not change anything on the instance and does not count as consulting a contact.
- The offline search reads only the existing copy of People; it follows that copy's rules (encrypted,
  per instance and account, erased at session end and after 30 days). People's own search field is
  not changed by this feature.
- The offline notice and its messages are new texts with no web equivalent, written in English and
  French, and match Android's wording where it exists.
