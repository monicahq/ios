# Feature Specification: Settings Menu and Profile Screen

**Feature Branch**: `2026-12-08-contact-menu-profile`

**Created**: 2026-12-08

**Status**: Draft

**Input**: User description: "ajoute la possibilité d'avoir un menu dans l'app quand on clique sur le
contact, puis de faire le premier écran gestion du profil, comme le montre le design:
https://claude.ai/code/artifact/ae5f801a-0796-4df0-bfe4-3099ed9f46f9. Read the design's files from that
link. Match how it looks, using this codebase's own components and conventions."

"The contact" here is the round button with the signed-in person's initials, at the top left of the
list of vaults and of every vault screen (today labelled "Your account"). Today it opens the account
sheet (name, instance, log out) from `Monica/Account`.

**Design** (canvas "Monica mobile — Réglages et profil", iOS row):

- *iOS — Settings menu*: a panel slides in from the left over the current screen, which stays visible,
  dimmed, on the right; tapping it closes the menu. The panel shows the person's initials (large), their
  name and their email address, then the settings in four groups with an icon per item: **You**
  (Profile, Security and access, Preferences, Notifications, Logs, Export and import), **Contacts and
  types** (Contacts and more, Keep in touch, Templates, Value lists, Relationship types, Life event
  types), **Possessions** (Locations, Possession types, Possession tags, Possession conditions),
  **Account** (Billing). The open item is highlighted.
- *iOS — Profile*: a bar with the initials button on the left (opens the menu) and the title "Profile".
  Then: the person's photo or initials in a large circle, "Choose a photo" and "A square photo reads
  best. JPEG, PNG or WebP, up to 5 MB. Without one you keep your initials on a coloured background."; a
  **Details** group with "First name", "Last name" and "Save changes"; an **Email address** group with
  the address, "Change it and we will ask you to confirm the new one. We ask for a credential first." and
  "Save this address"; a **Delete your account** group with a destructive "Delete your account" button
  and "Everything you have put in Monica is deleted with it: every vault, every person in them, every
  note and every photograph. We keep no copy, so nothing can be recovered afterwards."
- *iOS — Delete your account*: a bottom sheet "Delete your account?", "Every vault, every person in
  them, every note and every photograph is deleted. We keep no copy, so nothing can be recovered
  afterwards.", a "Your password" field ("Enter it to confirm it is you."), "Delete my account" and
  "Cancel".

**Web app reference** (Monica repo): the settings menu is `resources/views/app/settings/index.blade.php`
with the same groups and items; the profile page is
`resources/views/app/settings/account/profile/index.blade.php` (photo: "Choose a photo", "Remove the
photo", "The photo must be under 5 MB.", "Uploads are unavailable on this account for now."; email: "What
does this address do?" and its explanation; deletion: "Delete it for good", "Keep my account", and "Your
subscription stops the moment the account is gone. The days already paid for are not refunded, and your
invoices stay with Stripe."). French wording comes from `lang/fr_FR.json`.

**API reference** (`resources/docs/api/03-profile.php`, since **monicahq/monica#8163**, merged
2026-12-08):

- `GET /me`: `first_name`, `last_name`, `email`, `email_verified`, `name_order`, and now `has_photo`,
  `has_password`, `uploads_available`, `has_subscription`, and `links.photo` (the 96 px photo, or null).
- `PUT /me` changes `first_name` and `last_name` (each required, up to 255 characters).
- `GET /me/photo/{size}` returns the photo (WebP, square; 96 or 192); `POST /me/photo` uploads one
  (multipart field `photo`, jpeg/png/webp, at most 5 MB and 8192 px a side; 404 while uploads are not
  available; 422 under `photo` when it cannot be processed); `DELETE /me/photo` removes it.
- `PUT /me/email` takes `email` and the current `password`. A wrong password answers 422 under
  `password` ("That is not the right password."); an account without a password answers 422 under
  `password` ("Your account has no password. Do this from Monica on the web, where you can confirm it is
  you with a passkey."). The new address must be valid, lower case, up to 255 characters and unused; it
  is not confirmed yet (`email_verified` false, a confirmation message is sent to it).
- `DELETE /me` takes the current `password` and answers 204. It stops a running subscription (no refund)
  and ends every session and token, so any later call answers 401. Errors: 422 under `password` (wrong or
  none), 422 under `account` (Stripe unreachable or deletion failed; nothing deleted, it can be retried).
- `PUT /me/email` and `DELETE /me` share a limit of five requests per minute (429 beyond).

No other Monica change is needed for this feature.

**Same feature on Android**: none yet (the same canvas holds the Android design).

## Clarifications

### Session 2026-12-08

- Q: The design's photo, email change and account deletion had no API endpoint. What does this feature
  cover? → A: The whole design. The Monica API now has the endpoints (monicahq/monica#8163).
- Q: Only Profile gets a screen in this feature. How does the menu show the 16 other items? → A: All
  shown as in the design, greyed out and announced as not available yet.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Open the settings menu from the account button (Priority: P1)

The person taps the round button with their initials at the top left of the list of vaults or of a
vault screen. A menu slides in from the left showing who they are (photo or initials, name, email
address) and the settings of their account grouped as on the web. They tap Profile to open it, or tap
outside the menu to go back where they were. The ways out the account sheet gives today (the instance
they are connected to, log out) stay reachable from this menu.

**Why this priority**: it is the entry point for every settings screen to come; without it the Profile
screen cannot be reached.

**Independent Test**: from the list of vaults, tap the initials, see the menu with the person's name and
address and the groups, close it by tapping outside, open it again and log out from it.

**Acceptance Scenarios**:

1. **Given** the person is signed in on the list of vaults, **When** they tap the account button,
   **Then** the settings menu opens from the left with their photo or initials, name, email address and
   the four settings groups, and the screen behind stays visible, dimmed.
2. **Given** the menu is open, **When** they tap the dimmed screen, swipe the menu away or use the
   VoiceOver escape gesture, **Then** the menu closes and they are back where they were.
3. **Given** the menu is open, **When** they tap Profile, **Then** the Profile screen opens, and Profile
   shows as the current item when the menu is opened from it.
4. **Given** the menu is open, **When** they look at an item other than Profile, **Then** it is greyed
   out, cannot be tapped, and VoiceOver reads its name followed by "Not available yet".
5. **Given** the menu is open, **When** they choose to log out and confirm, **Then** they are logged out
   exactly as from today's account sheet.
6. **Given** the menu is open, **When** they tap the instance they are connected to, **Then** the
   instance sheet opens as it does today, with the same switch confirmation.

---

### User Story 2 - Read and change my name (Priority: P1)

On the Profile screen the person sees their first and last names in fields they can edit. They correct
their name and tap "Save changes"; the name is changed on the instance, then shown everywhere the app
shows it (the account button, the menu).

**Why this priority**: the most common profile change and the core of the first settings screen.

**Independent Test**: open Profile, change the first name, save, and see the new name in the menu and on
the web.

**Acceptance Scenarios**:

1. **Given** the Profile screen, **When** it opens, **Then** it shows the names, address and photo the
   instance last gave, at once, then refreshes them from the instance.
2. **Given** the person changed their first or last name, **When** they tap "Save changes", **Then** the
   app shows that it is saving, and once the instance confirms, shows the saved names, announces that
   they were saved, and updates the name and initials of the account button and the menu.
3. **Given** a name field is empty or longer than 255 characters, **When** they tap "Save changes",
   **Then** nothing is sent and the field says why, in words VoiceOver reads.
4. **Given** the instance refuses a name, **When** the answer comes back, **Then** the field it concerns
   shows the instance's reason and what the person typed is kept.
5. **Given** no connection, **When** they tap "Save changes", **Then** what they typed is kept and the
   screen says the instance cannot be reached.
6. **Given** nothing was changed, **When** the screen shows, **Then** "Save changes" cannot be used.

---

### User Story 3 - Choose or remove my photo (Priority: P2)

The person taps "Choose a photo", picks a picture from their library, and it replaces their initials on
the Profile screen, in the menu and on the account button. With a photo, they can also remove it to get
their initials back.

**Why this priority**: part of the design and the web profile page, but the app is usable without it.

**Independent Test**: choose a photo, see it in Profile, the menu and the account button; remove it and
see the initials again.

**Acceptance Scenarios**:

1. **Given** uploads are available, **When** the person taps "Choose a photo" and picks a picture,
   **Then** it is sent, shows progress, and once the instance confirms, their photo shows in Profile, in
   the menu and on the account button.
2. **Given** the picked picture is over 5 MB once prepared for sending, **When** they pick it, **Then**
   nothing is sent and the screen says "The photo must be under 5 MB."
3. **Given** the instance refuses the picture, **When** the answer comes back, **Then** its reason shows
   under the photo and the previous photo or initials stay.
4. **Given** the person has a photo, **When** they tap "Remove the photo" and confirm, **Then** the photo
   is removed and the initials show again everywhere.
5. **Given** uploads are not available on the account, **When** Profile shows, **Then** "Choose a photo"
   is not offered and the screen says "Uploads are unavailable on this account for now."; removing an
   existing photo stays possible.

---

### User Story 4 - Change my email address (Priority: P2)

The person types a new address and taps "Save this address". The app asks for their current password,
then sends both. The instance changes the address and sends a confirmation message to it.

**Why this priority**: sensitive but rare; part of the design.

**Independent Test**: change the address with the right password, see the new address in Profile and the
menu, and get the confirmation message in its inbox.

**Acceptance Scenarios**:

1. **Given** the person changed the address, **When** they tap "Save this address", **Then** the app asks
   for their current password before sending anything.
2. **Given** the right password, **When** the instance confirms, **Then** the new address shows in
   Profile and the menu, and the screen says that a message was sent to confirm it.
3. **Given** a wrong password, **When** the answer comes back, **Then** the password prompt says "That is
   not the right password." and the typed address is kept.
4. **Given** the address is not valid, in use, or too long, **When** the instance refuses it, **Then** its
   reason shows on the address field.
5. **Given** the account has no password, **When** Profile shows, **Then** the address is read only and
   the screen says the change is done from Monica on the web, with the instance's wording.
6. **Given** too many attempts in a minute, **When** the instance refuses, **Then** the screen says to
   wait a moment before trying again.

---

### User Story 5 - Delete my account (Priority: P2)

The person taps "Delete your account". A sheet warns that everything is deleted for good and asks for
their password. With "Delete my account" and the right password, the account is deleted and the app
returns to the welcome screen with nothing of the account left on the phone.

**Why this priority**: required by app store rules for apps with sign-up, but rare.

**Independent Test**: on a throwaway account, delete it with the right password and check the welcome
screen shows and the account no longer exists on the instance.

**Acceptance Scenarios**:

1. **Given** Profile, **When** the person taps "Delete your account", **Then** a sheet opens with the
   design's warning, the password field and "Delete my account" and "Cancel"; when the account has a
   running subscription, the sheet also says it stops and is not refunded, with the web's wording.
2. **Given** the sheet, **When** they tap "Cancel" or swipe it down, **Then** nothing is deleted.
3. **Given** the right password, **When** they tap "Delete my account", **Then** the app shows progress,
   and once the instance confirms, the session ends, the offline copy and the stored credentials are
   erased, and the welcome screen shows.
4. **Given** a wrong password, **When** the answer comes back, **Then** the sheet says "That is not the
   right password." and stays open.
5. **Given** the instance cannot delete the account now (payment provider unreachable, deletion failed),
   **When** the answer comes back, **Then** the sheet shows the instance's reason and the person can try
   again; nothing was deleted.
6. **Given** the account has no password, **When** Profile shows, **Then** "Delete your account" says
   this is done from Monica on the web, with the instance's wording, instead of opening the sheet.
7. **Given** no connection, **When** they tap "Delete my account", **Then** the sheet says the instance
   cannot be reached and nothing changes.

---

### User Story 6 - Read my profile without a connection (Priority: P2)

Offline, the menu and the Profile screen still show the person's name and address as the instance last
gave them, with "Not up to date. Last updated…".

**Why this priority**: constitution Principle VIII; the screen shows instance data.

**Independent Test**: open Profile once online, go offline, reopen the app, open the menu and Profile.

**Acceptance Scenarios**:

1. **Given** the profile was read once, **When** the person opens Profile offline, **Then** the names
   and address show at once with the "Not up to date" notice and when they were last updated; the
   initials stand in for the photo, since photos are never kept on the phone (as for contacts).
2. **Given** offline, **When** they try any change, **Then** it is refused with the "cannot be reached"
   message and what they typed stays.
3. **Given** the session ends (log-out, instance switch, account deleted, session ended by the instance,
   expiry), **When** the welcome screen shows, **Then** no copy of the profile remains.

---

### Edge Cases

- No first or last name with letters (no initials): the account button and the menu show a person symbol,
  as today.
- A very long name or address: it wraps or truncates in the menu without hiding the groups; the whole
  value stays readable by VoiceOver.
- The name was changed on the web while the app was open: opening Profile refreshes it; fields the person
  is editing are not overwritten by the refresh.
- Leaving Profile with unsaved changes drops them, as the web page does.
- The session is refused while saving (401 after renewal fails): the session ends as elsewhere.
- A replaced photo can take up to an hour to show elsewhere (the instance lets it be cached); the app
  shows the new photo at once after its own upload.
- The password typed for the email change or deletion is never kept after the request, in memory longer
  than needed, on disk or in logs.
- Large Dynamic Type sizes: the menu and Profile scroll; every item stays readable and 44 pt tappable.
- Reduce Motion: the menu appears without sliding.
- `name_order` family first: the menu and the account button show the name in that order; the fields
  stay "First name" then "Last name" as on the web.

## Requirements *(mandatory)*

### Functional Requirements

**Settings menu**

- **FR-001**: Tapping the account button on the list of vaults and on every vault screen MUST open the
  settings menu instead of today's account sheet.
- **FR-002**: The menu MUST slide in from the left edge, cover most of the width and leave the current
  screen visible and dimmed on the right, as in the design; tapping the dimmed area, swiping the menu
  toward the left edge, or the VoiceOver escape gesture MUST close it.
- **FR-003**: The top of the menu MUST show the person's photo (or initials, or the person symbol), name
  in their name order, and email address.
- **FR-004**: The menu MUST list the settings in the web's four groups and order, with the web's words
  and an icon each: You (Profile, Security and access, Preferences, Notifications, Logs, Export and
  import); Contacts and types (Contacts and more, Keep in touch, Templates, Value lists, Relationship
  types, Life event types); Possessions (Locations, Possession types, Possession tags, Possession
  conditions); Account (Billing). Each group title MUST be a heading for VoiceOver.
- **FR-005**: The item of the screen currently open MUST be highlighted and announced as selected.
- **FR-006**: Items with no screen in the app yet (every item but Profile in this feature) MUST be shown
  greyed out, not tappable, and announced as not available yet.
- **FR-007**: The menu MUST keep what today's account sheet offers: the instance the person is connected
  to (opening the instance sheet, with the same switch confirmation) and "Log out" with its confirmation.
- **FR-008**: The account sheet is replaced by the menu; no screen keeps opening it.

**Profile: names**

- **FR-009**: Profile MUST open from the menu, with the title "Profile" and the account button on the left
  of its bar reopening the menu; from Profile the person MUST be able to get back to their vaults.
- **FR-010**: Profile MUST show a **Details** group with "First name" and "Last name" filled with the
  person's names and a "Save changes" button, usable only when a name differs from the saved one.
- **FR-011**: Before sending, the app MUST check that neither name is empty nor longer than 255
  characters, and say which field is wrong.
- **FR-012**: On success the app MUST show the instance's answer, announce that it was saved, and update
  the name and initials shown by the account button, the menu and the session.

**Profile: photo**

- **FR-013**: Profile MUST show the person's photo, or their initials on a coloured background without
  one, with "Choose a photo" and the design's guidance text.
- **FR-014**: "Choose a photo" MUST open the system photo picker; the picture MUST be prepared as a
  supported image under 5 MB before it is sent, or refused with "The photo must be under 5 MB.".
- **FR-015**: With a photo, Profile MUST offer "Remove the photo", which asks for confirmation ("Remove it
  for good?") before removing it.
- **FR-016**: When the account's uploads are not available, "Choose a photo" MUST NOT be offered and the
  screen MUST say "Uploads are unavailable on this account for now.".
- **FR-017**: A new or removed photo MUST show at once in Profile, the menu and the account button.

**Profile: email address**

- **FR-018**: Profile MUST show an **Email address** group with the address in an editable field, the
  design's help text, and "Save this address", usable only when the address differs from the saved one.
- **FR-019**: "Save this address" MUST ask for the current password before sending; the password MUST NOT
  be kept after the request.
- **FR-020**: After a change, Profile and the menu MUST show the new address and say that a confirmation
  message was sent to it.
- **FR-021**: When the account has no password, the address MUST be read only and the screen MUST say the
  change is done from Monica on the web.

**Profile: account deletion**

- **FR-022**: Profile MUST show a **Delete your account** group with the design's warning and a
  destructive "Delete your account" button opening the confirmation sheet of the design.
- **FR-023**: The sheet MUST ask for the current password and delete only with "Delete my account" and a
  password typed; with a running subscription it MUST also say that it stops without refund.
- **FR-024**: Once the instance confirms the deletion, the app MUST end the session through the existing
  single session-end path, erasing the offline copy and credentials, and show the welcome screen.
- **FR-025**: When the account has no password, "Delete your account" MUST say this is done from Monica on
  the web instead of opening the sheet.

**All changes**

- **FR-026**: Every refusal MUST show the instance's reason next to what it concerns, keeping what was
  typed; an unreachable instance MUST keep what was typed and say so; too many attempts MUST say to wait.
- **FR-027**: No change MUST be applied on the phone before the instance confirms it.

**Offline, privacy and session**

- **FR-028**: The profile shown by the menu and by Profile MUST come at once from what the instance last
  answered, then be refreshed; offline it MUST show "Not up to date. Last updated…" (Principle VIII).
- **FR-029**: The kept profile MUST be erased with every other offline data at every session
  end and after 30 days without contact, by the existing single erasure point.

**Accessibility and languages**

- **FR-030**: The menu, Profile and the deletion sheet MUST meet WCAG 2.2 AA on mobile: every control
  labelled, the dimmed area announced as "Close the menu", focus moved into the menu when it opens and
  back to the account button when it closes, errors announced, 44 pt targets, Dynamic Type, Reduce
  Motion, contrast.
- **FR-031**: Every text MUST be in the String Catalog in English and French, reusing the web's wording
  and its French translation when it has one.

### Key Entities

- **Person (the signed-in user)**: first name, last name, email address, whether the address is
  confirmed, name order, whether they have a photo (and where to read it), whether they have a password,
  whether uploads are available, whether a subscription is running. Kept on the phone as the last
  answer, with when it was read.
- **Settings item**: a group, a title, an icon, and whether the app has its screen yet.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: From any vault screen, a person reaches the Profile screen in two taps.
- **SC-002**: A person corrects their name and sees it in the menu in under 30 seconds, with one save.
- **SC-003**: A person puts up a photo and sees it on the account button in under 30 seconds.
- **SC-004**: Offline, the menu and Profile show the person's name and address within one second of
  opening, with the not-up-to-date notice.
- **SC-005**: After an account deletion, nothing of that account remains on the phone and the welcome
  screen shows, every time.
- **SC-006**: Every state of the menu, Profile and the deletion sheet (loading, shown, offline copy,
  saving, saved, refused, unreachable, invalid, no password, uploads unavailable) is covered by unit
  tests and a preview.
- **SC-007**: A VoiceOver user opens the menu, reaches Profile, changes their name and closes the menu
  without sighted help; the Accessibility Inspector audit reports no issue on any of the three screens.
- **SC-008**: Log out and instance switching still work from the menu exactly as before.

## Assumptions

- "Clicking the contact" means tapping the account button with the person's initials; the menu replaces
  the account sheet rather than sitting beside it.
- The design's left panel is built with the app's own components and colours (as earlier screens did
  with the same design system); its group and item words are the web's.
- Only Profile gets a screen in this feature; the other menu items are later features.
- The name and address the session already keeps from `/me` are the starting point of the offline copy.
- A picture picked from the library is resized and compressed on the phone so it fits the 5 MB limit
  whenever possible; the instance crops it square.
- The email change asks for the password in a prompt on Profile; the account deletion asks for it in the
  deletion sheet, as in the design.
- Leaving Profile with unsaved changes drops them without asking, as the web page does.
