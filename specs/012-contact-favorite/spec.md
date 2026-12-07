# Feature Specification: Mark a contact as a favourite from their page

**Feature Branch**: `2026-12-07-contact-favorite`

**Created**: 2026-12-07

**Status**: Draft

**Input**: User description: "Ajoute la possibilité de pouvoir marquer un contact en favori en cliquant
sur l'étoile située sur l'avatar dans la page de détails du contact."

**Builds on**: `specs/009-contact-view` (the contact's page, whose header shows the face with a star
badge, today only for a favourite and only for reading) and `specs/004-offline-reading` (the offline
copy). This is one of the first actions in the app that changes a contact on the instance.

**How the web app does it**: on a contact's page, the face always carries a small round star button
at its bottom trailing corner (`resources/views/app/vaults/contacts/_favourite.blade.php`). A
favourite shows a filled star on the favourite colour; anybody else shows an outlined star on the
page's background. Pressing it sends the new state ("favourite" true or false) to
`PUT /vaults/{vault}/contacts/{contact}/favourite`, then says "Marked as a favourite." or "No longer
a favourite.". Its label is "Add :name to favourites" / "Remove :name from favourites" (French:
"Ajouter :name aux favoris" / "Retirer :name des favoris"). The JSON API offers the same endpoint
(`routes/api.php`, documented in `resources/docs/api/06-contacts.php`): the body states the wanted
state rather than asking for a toggle, sending the current state changes nothing, and the answer is
the contact as it now reads. The favourite mark belongs to the contact, so everybody who can open the
vault sees it. No new endpoint is needed.

**Android**: the Android app's contact page (`../android/specs/009-contact-page`) shows the star for
reading only; it has no favourite toggle yet.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Mark or unmark a favourite with the star (Priority: P1)

On a contact's page, the face always carries the star button. I tap the outlined star of somebody I
see often: the star fills, and the contact is now a favourite in Monica, on the web too. Tapping the
filled star takes the mark off again.

**Why this priority**: it is the whole feature. Favourites are how people keep the handful of
contacts they open every week one step away, and until now the app could only show the mark, never
set it.

**Independent Test**: Open the page of a contact who is not a favourite, tap the outlined star: it
fills; reload the contact's page on the web: the contact is a favourite. Tap the filled star: it
becomes outlined, and the web shows the contact is no longer a favourite.

**Acceptance Scenarios**:

1. **Given** the page of Ross Geller, not a favourite, **When** it shows, **Then** the face carries
   an outlined star button at its bottom trailing corner.
2. **Given** that page, **When** I tap the outlined star, **Then** the button shows the change is
   under way, and once the instance confirms it, the star is filled on the favourite colour and Ross
   is a favourite on the instance.
3. **Given** the page of Chandler Bing, a favourite, **When** I tap the filled star, **Then** once the
   instance confirms it, the star is outlined and Chandler is no longer a favourite on the instance.
4. **Given** the change is under way, **When** I tap the star again, **Then** nothing more is sent
   until the first change is answered.
5. **Given** the instance confirmed a change, **When** I leave the page and come back, or relaunch the
   app offline, **Then** the star shows the new state.

---

### User Story 2 - The change fails, nothing is lost (Priority: P1)

The phone is offline, or the instance refuses or does not answer. I tap the star: it keeps the state
it had, and the page tells me in words why the change was not made.

**Why this priority**: the constitution requires every change to reach the instance first; a star
that looked changed but was not would mislead people about what Monica holds.

**Independent Test**: Put the phone in airplane mode on a contact's page (showing the offline copy),
tap the star: it stays as it was and a message says the instance cannot be reached. Back online, tap
again: the change is made.

**Acceptance Scenarios**:

1. **Given** the page shows the offline copy ("Not up to date"), **When** I tap the star, **Then** the
   app tries to reach the instance, the star keeps its state, and a message says the instance cannot
   be reached and the favourite was not changed.
2. **Given** I am online, **When** the instance answers with an error, **Then** the star keeps its
   state and a message says the favourite could not be changed.
3. **Given** the instance says the contact no longer exists (deleted, merged or moved meanwhile),
   **When** I tap the star, **Then** the page says the contact cannot be found, as it does when
   loading such a contact.
4. **Given** the session ended (renewal refused), **When** I tap the star, **Then** the app ends the
   session and shows the welcome screen, as for any other request.

---

### User Story 3 - Favourites are the same everywhere in the app (Priority: P2)

After I mark someone as a favourite on their page, the vault's Favourites section and the contact
list (its favourite marks and its Favourites filter) show them as a favourite too.

**Why this priority**: the mark is only useful if the places that list favourites agree with it; it
is second because those places already reload from the instance whenever they are shown online.

**Independent Test**: Mark Ross as a favourite on his page, go back to the contact list: his row
carries the favourite mark and he is in the Favourites filter; open the vault's dashboard: he is in
the Favourites section.

**Acceptance Scenarios**:

1. **Given** I marked Ross as a favourite, **When** I go back to the contact list online, **Then** his
   row shows the favourite mark and the Favourites filter lists him.
2. **Given** I took the mark off Chandler, **When** I open the vault's dashboard online, **Then** the
   Favourites section no longer lists him and its count is one less.
3. **Given** I changed a favourite, **When** a list is next shown offline, **Then** it shows the state
   of its last answer from the instance; it may be older than the change, and it says so with the
   existing "Not up to date" notice.

---

### Edge Cases

- **Contact changed on the web meanwhile**: the request states the wanted state, never a toggle, so
  the result is what the star showed the person tapping it. The page then shows the contact as the
  instance answered it.
- **Already in the wanted state** (marked on the web while the page was open with an old copy): the
  instance accepts and changes nothing; the star shows the state answered.
- **Partial, archived contact, or the contact representing me**: the star works as for anybody else;
  the instance accepts the mark for all of them.
- **Leaving the page while the change is under way**: the change still completes on the instance if
  it was sent; the next time the page is shown, it shows the instance's state.
- **Rapid taps**: one change at a time (scenario 1.4); a tap after the answer sends the new state.
- **Large text sizes**: the star button keeps a fixed size relative to the face (as today, the face is
  capped in size) and keeps a touch target of at least 44 by 44 points.

## Requirements *(mandatory)*

### Functional Requirements

**The star**

- **FR-001**: The face in a contact's page header MUST always carry a star button at its bottom
  trailing corner: filled on the favourite colour for a favourite, outlined on the page's background
  otherwise, both meeting the contrast rules.
- **FR-002**: Tapping the star MUST ask the instance to set the opposite of the state shown, stating
  the wanted state (favourite or not), never asking for a toggle.
- **FR-003**: While a change is under way, the button MUST show it (a progress state) and MUST NOT
  send another change.
- **FR-004**: The star MUST change only once the instance confirms the change, and MUST then show the
  contact as the instance answered it.

**Failures**

- **FR-005**: When the change fails, the star MUST keep its previous state and the page MUST say in
  words why: instance unreachable, contact not found, or change refused. The message goes away on its
  own or when dismissed, and never hides the page's content.
- **FR-006**: A session the instance ended MUST be handled as for every other request: the session
  ends and the welcome screen shows.

**Offline copy and other screens**

- **FR-007**: After a confirmed change, the offline copy of the contact MUST hold the new state, so the
  page shows it offline and after a relaunch.
- **FR-008**: The vault's Favourites section and the contact list MUST show the new state the next
  time they are shown with an answer from the instance; offline they show their last copy with the
  existing "Not up to date" notice.
- **FR-009**: Changing a favourite is an action that writes: it is the constitution's named exception
  to reading offline. It is never queued to be sent later; offline, it fails as in FR-005.

**Wording and accessibility**

- **FR-010**: The star button MUST be a single VoiceOver element announced as a button with the
  web's wording: "Add Ross Geller to favourites" when not a favourite, "Remove Chandler Bing from
  favourites" when a favourite, plus a selected state when a favourite. The face itself keeps its
  label (the name, and "favourite" for a favourite).
- **FR-011**: After a confirmed change, VoiceOver MUST announce the result with the web's wording:
  "Marked as a favourite." or "No longer a favourite."; a failure message is announced too.
- **FR-012**: Every new text MUST be in the String Catalog in English and French, reusing the web
  app's wording ("Ajouter … aux favoris", "Retirer … des favoris", "Cette personne est dans vos
  favoris.", "Cette personne n’est plus dans vos favoris.").
- **FR-013**: The star's change MUST respect Reduce Motion (no animated transition when it is on).

### Key Entities

- **Contact**: gains nothing new; its existing favourite mark becomes changeable from the app. The
  instance's answer (the contact as it now reads) replaces the copy on the phone.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: From a contact's page, marking or unmarking a favourite takes one tap.
- **SC-002**: Online, the star shows the confirmed state within 2 seconds of the tap on a normal
  connection, with visible progress until then.
- **SC-003**: In 100% of failed attempts (offline, error, unknown contact), the star keeps its previous
  state and a message in words says why.
- **SC-004**: A change made in the app is visible on the web app at its next reload, and the app never
  shows a favourite state the instance did not confirm.
- **SC-005**: A VoiceOver user can find the star, hear what it will do, change it and hear the result
  without sighted help.

## Assumptions

- The vault permission is not checked: like the web app, the instance lets anybody who can open the
  contact change the mark, and refuses otherwise (handled as "change refused").
- No confirmation dialog: the change is reversible with one more tap, as on the web.
- No haptic or visual banner beyond the star itself and the failure message; the star's change is the
  confirmation, as on the web, and VoiceOver hears the confirmation text.
- Marking favourites from the contact list (swipe actions) or from the dashboard is out of scope; only
  the star on the contact's page.
- The other screens do not change their copy at the moment of the tap; they pick up the change from
  the instance the next time they load (FR-008).
- Uses the existing endpoint `PUT /api/v1/vaults/{vault}/contacts/{contact}/favourite`; no Monica API
  change is needed.
