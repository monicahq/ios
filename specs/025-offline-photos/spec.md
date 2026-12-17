# Feature Specification: Photos readable without a connection

**Feature Branch**: `2026-12-17-offline-photos`

**Created**: 2026-12-17

**Status**: Draft

**Input**: User description: "Implement what we've just done in Android (monicahq/android pull request 58, `specs/030-offline-photos`) but for iOS."

## Context

Every photo the app shows (faces of contacts, the signed-in person's own photo, the pictures held by
image fields of a contact's pages) is kept in memory only. So without a connection, and after the app
is closed and reopened, every face shows initials, even on a screen that otherwise reads from the
offline copy. This breaks the "readable offline" principle. The Android app fixes it in
`../android/specs/030-offline-photos`; this feature does the same on iOS, within the rules of the
iOS offline copy (`specs/004-offline-reading/contracts/offline-copy.md`).

This feature **reverses a rule** written in the constitution (Principle VIII, the "never keep a
photo" line of the offline copy contract) and in `specs/005-vaults-list-details` (R3, R4),
`specs/010-contact-page-fields` (R6) and `specs/024-relationship-photos` (User Story 2). Those
documents are updated in the same change.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Faces stay visible without a connection (Priority: P1)

Lorraine opens the app on the train, with no network. The contacts list, a vault's dashboard and a
contact's page show the people's photos, not only their initials, next to the notice "Not up to
date. Last updated…".

**Why this priority**: It is the whole request: a person looks someone up right before seeing them,
and a face is how they recognise them.

**Independent Test**: Open a contact list online so photos appear; switch the instance off (or
airplane mode) and reopen the app: the same photos show, with the stale notice.

**Acceptance Scenarios**:

1. **Given** a photo was shown online, **When** the app is closed, the connection lost and the same
   screen reopened, **Then** the photo shows, with the screen's stale notice.
2. **Given** a person never had their photo shown on this phone, **When** a screen shows them
   offline, **Then** their initials show, as today.
3. **Given** the photos of the contacts of a screen are already known to the phone, **When** the
   screen appears, **Then** they show from its first frame, with no flash of initials.
4. **Given** a photo was removed on the instance, **When** the instance answers that it is gone,
   **Then** the phone forgets it and the initials show.
5. **Given** a photo was received less than an hour ago, **When** it is needed again, **Then** it is
   not downloaded again; older, it is asked again, and the old one stays if the instance cannot be
   reached.

---

### User Story 2 - My own photo and the pictures of a contact's pages (Priority: P2)

The signed-in person's own photo (account button, Profile) and the pictures held by image fields of a
contact's pages stay visible without a connection, the same way.

**Why this priority**: The same gap, on fewer screens.

**Independent Test**: Open Profile and a contact page with an image field online, then offline: the
account button and Profile show the own photo; the page shows its pictures.

**Acceptance Scenarios**:

1. **Given** the person's photo was shown online, **When** the app is reopened offline, **Then** the
   account button and Profile show it.
2. **Given** an image field of a contact's page was shown online, **When** reopened offline, **Then**
   its pictures show.
3. **Given** a person without a photo, **When** offline, **Then** their initials show.

---

### User Story 3 - Photos obey the privacy rules of the copy (Priority: P1)

Photos are personal data. They live only in the offline copy: protected, never backed up, erased with
it.

**Why this priority**: Keeping them on the phone is acceptable only if they never outlive the session
that loaded them.

**Independent Test**: Show photos, end the session (log out, or 30 days without contact): no photo
remains and the next session starts with none.

**Acceptance Scenarios**:

1. **Given** photos are kept, **When** any session ends, **Then** all of them are erased before the
   welcome screen shows.
2. **Given** the app is signed out, or the copy belongs to another account, or saw no contact for 30
   days, **When** the app starts, **Then** no photo remains.
3. **Given** a backup or a transfer to a new iPhone, **When** it is made, **Then** no photo is in it.
4. **Given** a person signs in with another account, **When** a screen shows photos, **Then** none of
   the previous account's photos appears.

### Edge Cases

- Many photos: only the most recent 200 faces and the most recent 30 field pictures are kept, the
  oldest of each kind dropped first, so large pictures never push faces out.
- A photo that is not an image, or an address that is not the instance's, is never kept.
- The session ends while a photo is on its way: it is not kept for the next session.
- The instance cannot be reached while a photo older than an hour is asked: the old one stays shown.
- A copy that cannot be opened or written (protected data unavailable): photos show as without
  a copy, from memory for the screen's life; nothing fails.
- VoiceOver: photos stay decorative; nothing is read differently.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: A photo already shown MUST show again without a connection and after the app is
  reopened, on every screen that shows it, with that screen's stale notice.
- **FR-002**: A photo received less than an hour ago MUST NOT be downloaded again; an older one MUST be
  asked again, and the old one MUST stay if that fails.
- **FR-003**: A photo the instance says no longer exists MUST be dropped from the phone.
- **FR-004**: Photos MUST live in the offline copy only: protected, never backed up, per instance and
  account, erased at every session end and after 30 days without contact, by the single erasure that
  already covers the copy.
- **FR-005**: A screen MUST show the photos the phone already holds from its first frame, with no flash
  of initials.
- **FR-006**: The signed-in person's own photo and the pictures held by image fields of a contact's
  pages MUST be kept the same way.
- **FR-007**: Of faces, the most recent 200 MUST be kept; of field pictures, the most recent 30; the
  oldest of each kind dropped first.
- **FR-008**: The photo addresses the app used to drop MUST be kept in the copy so rows can ask for
  their photo offline-first.
- **FR-009**: A photo MUST be kept only when the instance answered with an image from its own address.
- **FR-010**: Previously stored copies MUST keep working after the update (the iOS store has shipped).
- **FR-011**: The constitution, the offline copy contract, `docs/architecture.md`, `docs/FEATURES.md`
  and the older specs that forbade photos in the copy MUST be updated to say what is now true.
- **FR-012**: Strings, accessibility and behaviour of every screen stay as they are; no new text.

### Key Entities

- **Photo**: the picture of a face or of a field, identified by its address on the instance, with its
  kind (face or field picture), its bytes as the instance served them, and the time it was received.
- **Photo address**: what rows of the copy (contacts, people, vaults, the person's own account) now
  keep, so that a row can find its photo.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: With no connection, 100% of the photos shown during the last online use (within the
  limits of FR-007) show again, on every screen that shows them.
- **SC-002**: A screen whose photos are known appears with them in its first frame in 100% of cases.
- **SC-003**: After any session end, 0 photos remain on the phone, and none is present in a backup.
- **SC-004**: A photo seen less than an hour ago causes 0 new downloads.

## Assumptions

- The Monica server is unchanged: photos are asked at the same addresses as today.
- The iOS store has shipped, so keeping photos adds a new schema version with a migration stage
  (unlike Android, which edited its unreleased version in place); the plan confirms this.
- The 1-hour lifetime, 200 faces and 30 field pictures are the Android values, kept for parity.
- Photos of related people (`specs/024-relationship-photos`) are faces like any other.
- Out of scope: offline writing, changing a photo from the phone, and a setting to turn it off.
