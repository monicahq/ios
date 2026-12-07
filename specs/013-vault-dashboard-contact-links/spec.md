# Feature Specification: Open a Contact From the Vault Dashboard

**Feature Branch**: `2026-12-07-vault-dashboard-contact-links`

**Created**: 2026-12-07

**Status**: Draft

**Input**: User description: "Dans l'écran d'accueil d'un vault, je veux qu'on puisse cliquer sur les
contacts dans la liste Favorite people et Recently viewed."

**Builds on**: `specs/006-vault-dashboard` (the dashboard and its Favourite people and Recently viewed
sections, whose rows do nothing today) and `specs/009-contact-view` (the contact's page, already opened
from People and from search).

**Web app reference**: `resources/views/app/vaults/show.blade.php`: on the web dashboard, every row of
Favourite people and Recently viewed is a link to the contact's page. Opening a contact's page through
the API (`GET /api/v1/vaults/{vault}/contacts/{contact}`) records the visit, as the web page does
(`RecordContactVisit`), which is what Recently viewed is sorted by.

**Same feature on Android**: not built yet; the Android dashboard spec (`specs/006-vault-detail`)
leaves the rows inert, as iOS does today.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Open a favourite from the dashboard (Priority: P1)

On a vault's dashboard, a person taps one of the people listed under Favourite people. That person's
page opens, exactly as it does from People or from search. Back returns to the dashboard, where it was
left.

**Why this priority**: Favourites are the people someone wants "one step away", as the web says. A
favourite that cannot be opened from the dashboard defeats the purpose of the section.

**Independent Test**: With a vault holding favourites, open its dashboard and tap the first favourite:
their page shows with their name; go back: the dashboard shows again, scrolled where it was, with the
same sections folded.

**Acceptance Scenarios**:

1. **Given** the dashboard lists favourites, **When** a favourite's row is tapped, **Then** that
   contact's page opens, in this vault.
2. **Given** a contact's page opened from the dashboard, **When** the person goes back, **Then** the
   dashboard shows again with its scroll position and folded sections unchanged.
3. **Given** VoiceOver, **When** a favourite's row is focused, **Then** it reads the person's name and
   "button", and activating it opens their page.
4. **Given** Favourite people is folded, **When** the dashboard shows, **Then** no favourite can be
   opened until it is unfolded.

---

### User Story 2 - Go back to somebody I just looked at (Priority: P1)

On a vault's dashboard, a person taps one of the people listed under Recently viewed. That person's page
opens. Coming back to the dashboard, Recently viewed reflects the visit: the person just opened is at
the top, said viewed "Today".

**Why this priority**: Recently viewed exists to get back to someone quickly; it only helps if its rows
lead somewhere. Equal to User Story 1: the two sections are the same kind of list.

**Independent Test**: With a vault where two contacts were opened before, tap the second one under
Recently viewed: their page shows; go back: they are now first, "Today".

**Acceptance Scenarios**:

1. **Given** the dashboard lists recently viewed people, **When** a row is tapped, **Then** that
   contact's page opens, in this vault.
2. **Given** a contact opened from any place in the app (dashboard, People, search, another contact's
   page), **When** the person comes back to the dashboard online, **Then** Recently viewed shows that
   contact first, viewed "Today", once the instance has recorded the visit.
3. **Given** VoiceOver, **When** a recently viewed row is focused, **Then** it reads the person's name,
   when they were viewed, and "button".

---

### User Story 3 - Open a contact from the offline dashboard (Priority: P2)

Offline, the dashboard shows its last copy. Tapping a favourite or a recently viewed person opens their
page the way it opens offline from People: their own last copy when the phone keeps one, otherwise
the existing connection error with "Try again".

**Why this priority**: The constitution requires every screen to stay readable offline, and a
person looking up somebody right before meeting them may have no connection.

**Independent Test**: Open a contact's page online, go offline, relaunch, open the vault: tap that
contact under Recently viewed: their page shows, said not up to date.

**Acceptance Scenarios**:

1. **Given** the offline dashboard and a contact whose page has a kept copy, **When** their row is
   tapped, **Then** their page shows from the copy, with the "Not up to date" notice.
2. **Given** the offline dashboard and a contact whose page was never kept, **When** their row is
   tapped, **Then** their page shows the connection error with "Try again", as from People.
3. **Given** the dashboard offline, **When** the person comes back from a contact's page, **Then** the
   dashboard keeps showing its copy; Recently viewed is not reordered by the phone itself.

---

### Edge Cases

- **A contact deleted or moved since the dashboard was loaded** (on the web): tapping their row opens a
  page that says the contact no longer exists, as a deleted contact opened from People does; coming
  back, the dashboard reloads and no longer lists them.
- **A contact listed in both sections** (a favourite also recently viewed): both rows open the same
  page.
- **A row tapped twice quickly**: the page opens once.
- **The dashboard still loading or a section failed**: there is no row to tap; nothing changes.
- **A section's "All favourites" link**: stays disabled, as today; this feature only makes the people
  rows open.
- **Large text sizes**: the whole row, face included, stays one tappable element at least 44 pt tall.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Every row of Favourite people on the vault's dashboard MUST open that contact's page in
  the same vault.
- **FR-002**: Every row of Recently viewed on the vault's dashboard MUST open that contact's page in
  the same vault.
- **FR-003**: The contact's page opened from the dashboard MUST be the same page, with the same
  behaviour, as when opened from People or search (tabs, back, links to related contacts, offline copy).
- **FR-004**: Going back from that page MUST return to the dashboard with its scroll position and
  folded sections unchanged.
- **FR-005**: When the dashboard shows again after a contact's page, online, it MUST ask the instance
  again, so Recently viewed shows what the instance records, the contact just opened first. The app MUST
  NOT reorder Recently viewed itself.
- **FR-006**: Each tappable row MUST be one accessible element announced as a button, reading the
  person's name and, for Recently viewed, when they were viewed; it MUST be at least 44 by 44 pt and
  offer the same action to Voice Control, Switch Control and Full Keyboard Access.
- **FR-007**: A row MUST show that it can be tapped the way iOS lists do (pressed state, and a sign that
  it leads further), without relying on colour alone.
- **FR-008**: Rows of Timeline and Needs your attention, and the "All favourites" link, MUST keep their
  current behaviour.

### Key Entities

- **Dashboard person**: a contact listed in Favourite people or Recently viewed, known by its id, name
  and, for Recently viewed, when it was last viewed. Its id is what opens the contact's page.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: From a vault's dashboard, a person reaches any listed favourite or recently viewed
  contact's page in one tap, instead of going through People or search.
- **SC-002**: 100% of the rows listed under Favourite people and Recently viewed open the page of the
  contact they name.
- **SC-003**: After opening a contact and coming back online, that contact is first in Recently viewed
  every time the instance has recorded the visit.
- **SC-004**: Every row can be found and opened with VoiceOver alone, and the screen passes the
  Accessibility Inspector audit with no new issue.

## Assumptions

- Only Favourite people and Recently viewed become tappable, as asked. Rows of Needs your attention
  that name a contact are a possible follow-up, not part of this feature.
- The contact's page, its offline copy and its navigation already exist (`specs/009-contact-view`);
  this feature only links the dashboard rows to it, as People already does.
- The instance records a visit when the app opens a contact's page through the API; that recording is
  queued on the server, so it may land a moment after the person comes back. The app does not wait for
  it nor fake it.
- The dashboard already asks the instance again each time it shows; this feature relies on it and
  makes it a requirement.
- No change to the Monica API is needed.
