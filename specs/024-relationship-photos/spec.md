# Feature Specification: Photos of related people in the relationships of a contact

**Feature Branch**: `2026-12-14-relationship-photos`

**Created**: 2026-12-14

**Status**: Draft

**Input**: User description: "Do the same thing as Android spec 029 (relationship photos), but for iOS": when a contact has a partner, a parent, a child or a friend who has a profile photo, the Relationships tab and the Immediate family block show that photo instead of the initials.

## Context

On the contact page, the line of each linked person (Relationships tab, Immediate family block of
the Overview) draws a round face with the person's initials, even when the person has a profile
photo. The Android app had the same gap and fixes it in `../android/specs/029-relationship-photos`.
The cause is on the server: the relationships answer of the API named each linked person without
their photo or their colour. Monica pull request
[monicahq/monica#8262](https://github.com/monicahq/monica/pull/8262) adds `avatar_colour` and `avatar`
(`{id, url}` or null, as a contact has) to `contact_a` and `contact_b`. This feature uses them. It
needs a Monica server that has that change; before it, the app keeps showing initials.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - See the photo of a related person (Priority: P1)

Lorraine has a profile photo. Regis has Lorraine as partner. A person opens Regis's page and goes to
the Relationships tab: Lorraine's line shows her photo in the round face, in place of her initials.
The same photo shows in the Immediate family block of the Overview tab.

**Why this priority**: It is the whole request. People recognise a face faster than two letters, and
the contact's own page and the lists already show photos, so initials here look like a defect.

**Independent Test**: Against a server with the Monica change, give Lorraine a photo, link her to
Regis as partner, open Regis: the Relationships tab and the Overview show Lorraine's photo.

**Acceptance Scenarios**:

1. **Given** Regis has Lorraine as partner and Lorraine has a photo, **When** the Relationships tab of
   Regis is opened, **Then** Lorraine's line shows her photo in its round face.
2. **Given** the same contacts, **When** the Immediate family block of the Overview is looked at,
   **Then** Lorraine's photo is shown there too.
3. **Given** a related person without a photo, **When** the tab opens, **Then** the line shows their
   initials on their own face colour, as today.
4. **Given** somebody known only by name (partial, no page of their own), **When** the tab opens,
   **Then** the line shows initials, as today.
5. **Given** several related people, some with a photo and some without, **When** the tab opens,
   **Then** each line shows its own photo or initials; names and roles appear first and photos arrive
   without moving the list.
6. **Given** a photo cannot be fetched, **When** the tab is shown, **Then** the line keeps the
   initials and nothing else breaks.

---

### User Story 2 - Photos stay off the offline copy (Priority: P2)

> Superseded by `specs/025-offline-photos`: photos, those of related people included, are now kept in the offline copy, and only there.

Photos of related people follow the rules of every other photo in the app: they are not stored in the
offline copy and are only held in memory while shown.

**Why this priority**: The offline copy must stay free of photos (project rule), so this constrains
User Story 1.

**Independent Test**: Read Regis's relationships online, go offline, reopen the page: the lines show
initials, never a photo, and the screen says it is not up to date.

**Acceptance Scenarios**:

1. **Given** the relationships were read online, **When** the page is reopened without a connection,
   **Then** the lines show initials and the page says it is not up to date.
2. **Given** the session ends and the copy is erased, **When** the phone is inspected, **Then** no
   photo address or photo of a related person remains.

### Edge Cases

- The photo of Lorraine is changed or removed while Regis's page is open: the next reload shows the
  new photo or the initials.
- The same person appears on two lines (two relationship types): the photo is fetched once and shown
  on both.
- A server without the Monica change: the lines show initials and no error appears.
- A person is deleted or in another vault: no photo, nothing else changes.
- VoiceOver: the photo is decorative; each line is still read as name, role and "partial" as today.
- Larger text sizes and dark mode: the face keeps its size and the line its layout.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The app MUST read, for each person of a relationship, the avatar colour and whether the
  person has a photo, from the relationships answer of the Monica API.
- **FR-002**: The app MUST show the photo of a related person in the round face of their line in the
  Relationships tab, when there is one.
- **FR-003**: The app MUST show the same photo wherever it lists the related people of a contact (the
  Immediate family block of the Overview).
- **FR-004**: A related person without a photo, a partial contact, a photo that failed to load, or a
  server that does not send the information MUST show initials on the person's face colour, with no
  error message.
- **FR-005**: Photos MUST load without blocking or reordering the list, and the same photo MUST be
  fetched only once per screen.
- **FR-006**: Photos of related people MUST NOT be written to the offline copy nor to any storage;
  the offline copy shows initials and says it is not up to date.
- **FR-007**: Each line MUST be announced and operated as today (name, role, "partial" mention, tap
  to open the page); the photo adds no spoken text.
- **FR-008**: Every state (photo, no photo, partial, failed fetch, offline copy, older server) MUST be
  covered by unit tests of the repository and the view model.

### Key Entities

- **Related person**: somebody linked to a contact; has a name, a role, a "partial" mark, and now a
  face colour and an optional photo.
- **Photo**: the profile picture of a contact, fetched on demand, held in memory only while shown.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: In 100% of the cases where a related person has a photo and the server sends it, the
  Relationships tab and the Immediate family block show it once received.
- **SC-002**: In 100% of the cases without a photo (none, partial, failed, offline copy, older server)
  the line shows initials and no error is displayed.
- **SC-003**: Names and roles appear before any photo: the list is not slower to show than today.
- **SC-004**: No photo or photo address of a related person is found in the offline copy after reading
  a contact online.
- **SC-005**: The accessibility review finds no new issue: lines are announced exactly as before.

## Assumptions

- The Monica change (pull request #8262) is merged and deployed to the instance before this ships;
  until then the app shows initials, which is today's behaviour.
- The photo of a person is read at the same authenticated address already used for contact photos, so
  no new permission or endpoint is needed.
- The Overview block and the Relationships tab use the same line, so one change covers both.
- Adding a relationship from the app stays out of scope.
- The feature adds no stored data, so the offline rules (Principle 8 of the constitution) hold as is.
- The Android equivalent is `../android/specs/029-relationship-photos`; wording and behaviour match.
