# Feature Specification: Edit and Delete a Contact

**Feature Branch**: `2026-12-07-contact-edit`

**Created**: 2026-12-07

**Status**: Draft

**Input**: User description: "Je veux pouvoir éditer un contact comme le permet la version web. Quand on
est sur la fiche d'un contact, on a le bouton "edit" en haut et je veux qu'il soit fonctionnel.
Normalement, dans cet écran, on a aussi la possibilité, comme dans le web, d'effacer le contact en
question."

**Builds on**: `specs/009-contact-view` (the contact's page and its inactive Edit button),
`specs/012-contact-favorite` (the first write from a contact's page: what happens offline, after a
refusal, and how the offline copy follows a confirmed change), `specs/004-offline-reading`.

**Web app reference**: the "Edit contact" page, `resources/views/app/vaults/contacts/edit.blade.php`,
`app/ViewModels/Vaults/ContactEditViewModel.php`, `_demotion.blade.php`, the name editor
`resources/views/components/contact-name-editor/`, and `app/Policies/ContactPolicy.php` (who may be
deleted or made partial). Its subtitle: "What the template does not decide about :name." Its panels, in
order: Photo, Change the name (with Nickname and Name before marriage), Template, Keep :name as a partial
contact, Delete contact.

**API reference** (`resources/docs/api/06-contacts.php`, `11-templates.php`): change a name
(`PUT …/contacts/{contact}/name`), list and replace the ways a name is written
(`…/name-representations`), put and remove a picture (`POST`/`DELETE …/avatar`), preview and change the
template (`GET …/template-preview`, `PUT …/template`, `PUT …/template-version`), make a contact partial
(`PUT …/partial`), delete a contact (`DELETE …/contacts/{contact}`), and list templates
(`GET /templates`). Every one already exists: no Monica change is needed.

**Same feature on Android**: not built yet.

## Clarifications

### Session 2026-12-07

- Q: The web's Edit contact page has six panels (photo, name with its ways of writing, nickname and
  maiden name, template, partial, delete). Which ones does this feature cover? → A: The whole web page.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Change a contact's name (Priority: P1)

On a contact's page, I tap Edit. The "Edit contact" screen opens with the web's title and subtitle. Its
name part shows the name the contact is shown under, part by part: prefix, first name, middle name, last
name, suffix and how it reads (first name first or last name first), then Nickname and Name before
marriage. I change what I need and tap "Save the name". The screen closes and the contact's page shows the
new name; People, search and the dashboard show it too the next time they appear.

**Why this priority**: Fixing a name is the most common edit and what the Edit button promises first.

**Independent Test**: Open a contact, tap Edit, change the last name and the nickname, save: the page
shows the new name, People lists them under the new letter, and the web shows the same name.

**Acceptance Scenarios**:

1. **Given** a contact's page, **When** Edit is tapped, **Then** "Edit contact" opens with each name part,
   the nickname and the name before marriage filled with the contact's current values.
2. **Given** changed name parts, **When** "Save the name" is tapped, **Then** only what changed is sent,
   the screen closes once the instance confirms, and the page shows the name the instance answers.
3. **Given** the instance refuses a value (too long, for example), **When** it answers, **Then** the
   screen stays open with what was typed, and the field says why in the instance's words.
4. **Given** changes not saved, **When** Cancel is tapped or the screen is swiped down, **Then** the app
   asks whether to discard them; with nothing changed it just closes.
5. **Given** every part emptied, **When** saved, **Then** it is accepted, as the web accepts it (the
   contact then shows as "Unnamed contact" or whatever the instance falls back to).

---

### User Story 2 - Delete a contact (Priority: P1)

At the bottom of "Edit contact", a "Delete contact" section says what happens ("They wait 30 days in the
trash of this vault, where they can be restored.") and offers "Delete the contact". Tapping it asks
"Delete :name?" with the web's warning and a destructive "Delete the contact" button. Once the instance
confirms, the edit screen and the contact's page close, I am back where I opened the contact from, and
the contact is no longer listed there.

**Why this priority**: Explicitly asked, and the only way to remove a duplicate or a mistake from the
phone.

**Independent Test**: Delete a contact from the app: it disappears from People, search and the dashboard,
and the web shows it in the vault's trash.

**Acceptance Scenarios**:

1. **Given** "Edit contact", **When** "Delete the contact" is tapped, **Then** a confirmation asks
   "Delete :name?", says "Their relationships, reminders and life events go with them to the trash of this
   vault, where they wait 30 days and can be restored.", and offers "Delete the contact" and Cancel.
2. **Given** the confirmation, **When** Cancel is chosen, **Then** nothing is sent and the screen stays.
3. **Given** the confirmation, **When** "Delete the contact" is chosen and the instance confirms,
   **Then** the edit screen and the page close, the screen below shows again without the contact, and the
   phone no longer keeps the contact's copy.
4. **Given** the contact that represents me, **When** "Edit contact" shows, **Then** "Delete the contact"
   is shown unavailable with the web's reason: "This is the contact that represents you, and it stays.
   Everything on the record is written from its point of view."
5. **Given** the contact was already deleted on the web, **When** deletion is confirmed, **Then** the app
   treats it as gone: it closes the page and no longer lists them.

---

### User Story 3 - Change or remove the photo (Priority: P2)

The Photo section shows the contact's face (photo or initials) and the web's help ("A square photo reads
best. JPEG, PNG or WebP, up to 5 MB. Without one, :name keeps their initials on a coloured background.").
I can choose a photo from my library or take one with the camera; it is sent at once and the face shows
it. When the contact has a photo, "Remove the photo" asks "Remove the photo of :name?" ("They are drawn
as their initials again.") and removes it.

**Why this priority**: A face is how people are recognised in lists, and a phone is where the photos are.

**Independent Test**: Choose a photo from the library: the face changes in the edit screen, on the page
and in People; remove it: initials come back everywhere.

**Acceptance Scenarios**:

1. **Given** the Photo section, **When** "Choose a photo" is used, **Then** the library or the camera
   opens, and the chosen picture is sent and shown once the instance confirms.
2. **Given** a picture larger than the instance accepts, **When** it is chosen, **Then** the app makes it
   fit (a square-friendly size in a format the instance takes) or, if it still cannot, says "The photo must
   be under 5 MB." without sending it.
3. **Given** a contact with a photo, **When** "Remove the photo" is confirmed, **Then** the initials show
   again on the edit screen, the page and the lists.
4. **Given** an account where uploads are off, or the vault's storage is full, **When** the Photo section
   shows or a photo is sent, **Then** the instance's reason is said ("Uploads are unavailable on this
   account for now." or the storage message), and removing an existing photo still works.
5. **Given** the photo library or camera permission is refused, **When** choosing a photo, **Then** the app
   says how to allow it in Settings, and the other source stays available.

---

### User Story 4 - Make a contact partial (Priority: P2)

For a full contact, a section titled "Keep :name as a partial contact" explains, in the web's words, who
it is for and what it does (leaves the list of people and the plan count, everything written stays, can
be undone). "Make a partial contact" asks for confirmation ("Make :name a partial contact?") with the
web's explanation, including where to find them afterwards. Once confirmed, the contact's page shows the
Partial badge.

**Why this priority**: It is on the web's edit page and keeps lists clean, but fewer people need it.

**Independent Test**: Make a colleague's partner partial: they leave People's Everybody list, show under
Partial, and their page shows the Partial badge.

**Acceptance Scenarios**:

1. **Given** a full contact, **When** "Edit contact" shows, **Then** the partial section shows with its
   lead and its three lines.
2. **Given** the confirmation, **When** it is accepted and the instance confirms, **Then** the page shows
   the Partial badge and People shows them under Partial only.
3. **Given** a partial contact, **When** "Edit contact" shows, **Then** the section is not shown (as on the
   web).
4. **Given** the contact that represents me, or an archived contact, **When** the section shows, **Then**
   its button is unavailable with the web's reason.

---

### User Story 5 - Change the template (Priority: P3)

When the account has contact templates to choose from, the Template section shows "Template used for
:name", the current template and version, and a menu of the active templates with their published
versions, the current one checked. Choosing another shows what would happen before anything changes: the
fields whose answers go to Unused answers, those that come back, the reminders that stop or restart, with
"No data will be lost." Then "Change template" applies it, or Cancel leaves it. "Read more" shows the
web's list of consequences.

**Why this priority**: Rare, and the web is the natural place to shape templates, but it is on the web's
edit page and the user asked for the whole page.

**Independent Test**: Switch a contact to another template: the preview lists the fields set aside, and
after "Change template" the page shows the new template's sections.

**Acceptance Scenarios**:

1. **Given** contact templates to choose from, **When** the menu opens, **Then** it lists every active
   template with its published versions, in the web's order, the current one checked.
2. **Given** another version chosen, **When** the preview shows, **Then** it lists what would be set aside,
   brought back, stopped and restarted, as the instance previews it; nothing has changed yet.
3. **Given** the preview, **When** "Change template" is tapped and the instance confirms, **Then** the
   page shows the contact on the new template.
4. **Given** the preview, **When** Cancel is tapped, **Then** nothing changes.
5. **Given** a version of the same template, **When** chosen, **Then** it moves the contact onto that
   version, with the same preview first.

---

### User Story 6 - Ways of writing the name (Priority: P3)

Under "Name", the screen lists every way the contact's name is written (for example 김민지, Kim Min-ji and
a pronunciation), with "Display name" on the one shown in lists. I can add a way of writing the name, edit
one (type, language, writing system, pronunciation system, full name or name parts), remove one, and
choose which one is the display name, with the web's rules and messages.

**Why this priority**: Essential for people whose names are written in several scripts, but most contacts
have one way of writing their name; User Story 1 already edits that one.

**Independent Test**: Add a katakana way of writing a name, save: the web lists both, and the display name
is unchanged.

**Acceptance Scenarios**:

1. **Given** a contact with two ways of writing their name, **When** "Edit contact" shows, **Then** both
   are listed, the display one marked "Display name".
2. **Given** a new way of writing, **When** it has neither a full name nor a name part, **Then** it cannot
   be added and says "Fill in the full name or at least one name part."
3. **Given** a pronunciation, **When** it is chosen as the display name, **Then** it is refused with "A
   pronunciation cannot be the name the contact is shown under."
4. **Given** the display name is removed, **When** asked, **Then** the app asks which name to show instead,
   with the web's wording; when only pronunciations would be left, removal is refused with the web's
   message.
5. **Given** a way of writing being edited, **When** "Save the name" is tapped, **Then** the app says
   "Finish the change to the name first, or cancel it." and saves nothing.

---

### Edge Cases

- **Offline or instance unreachable**: "Edit contact" opens from the copy kept on the phone with the "Not
  up to date" notice; every action that writes (save, photo, template, partial, delete) keeps what was
  typed or chosen and says the instance cannot be reached, with "Try again". Nothing is written on the
  phone alone and nothing is queued.
- **Session ended during an edit**: the app goes to the welcome screen as everywhere else; what was typed
  is lost, nothing is sent.
- **The contact changed on the web meanwhile**: what is saved is only what changed here, so the web's
  other changes stay; the page then shows the instance's answer.
- **The contact deleted on the web meanwhile**: any action answers "no longer exists"; the app closes the
  edit screen and the page, as for a deleted contact.
- **An older instance without one of these abilities** (for example ways of writing the name or the
  template preview): the section it needs is left out, as Recently viewed is on the dashboard; the rest
  works.
- **A tap repeated while an action is under way**: the action runs once; its button shows progress.
- **Very long names, largest text sizes**: fields wrap and the screen scrolls; nothing is cut.
- **The More options button** on the page stays inactive: it is not part of this feature.

## Requirements *(mandatory)*

### Functional Requirements

**Opening and closing**

- **FR-001**: The Edit button of a contact's page MUST become active and open the "Edit contact" screen for
  that contact, with the web's title and subtitle.
- **FR-002**: The screen MUST show the web's sections in the web's order: Photo, name (ways of writing, the
  display name's parts, Nickname, Name before marriage), Template, Keep as a partial contact, Delete
  contact. A section the web would not show for this contact (template with no choice, partial for a
  partial contact) MUST NOT show.
- **FR-003**: Leaving the screen with unsaved name changes MUST ask before discarding them.

**Name**

- **FR-004**: "Save the name" MUST send only the name parts, nickname, name before marriage and ways of
  writing that changed, and close the screen once the instance confirms.
- **FR-005**: A refusal MUST keep the screen open with what was typed and show the instance's reason by the
  field it concerns.
- **FR-006**: Adding, editing, removing a way of writing the name and choosing the display name MUST follow
  the web's rules and messages (US6).

**Photo**

- **FR-007**: The person MUST be able to choose a photo from the library or the camera, and to remove the
  current photo after confirming; each is sent at once.
- **FR-008**: A chosen photo MUST be sent in a format and size the instance accepts (JPEG, PNG or WebP, at
  most 5 MB); one that cannot be made to fit MUST be refused before sending with the web's message.

**Template**

- **FR-009**: Choosing another template or version MUST first show the instance's preview of its
  consequences, and change nothing until "Change template" is confirmed.

**Partial and delete**

- **FR-010**: Making a contact partial and deleting a contact MUST each ask for confirmation with the
  web's wording before anything is sent.
- **FR-011**: When the instance would refuse (the contact that represents me, an archived contact), the
  action MUST be shown unavailable with the web's reason, read by VoiceOver.
- **FR-012**: After a confirmed deletion, the app MUST close the edit screen and the contact's page, show
  the screen the contact was opened from without them, and erase the contact's offline copy.

**After every confirmed change**

- **FR-013**: The contact's page MUST show the instance's answer (name, photo, badges, template), and the
  offline copy MUST hold it, so it shows offline and after a relaunch.
- **FR-014**: People, search and the dashboard MUST show the change the next time they appear, from the
  instance, as they already do for any change made on the web.

**Failures and offline**

- **FR-015**: Every write MUST need the instance: offline or unreachable, it MUST keep what was typed or
  chosen, say why, and offer to try again. Nothing is written to the phone's copy before the instance
  confirms.
- **FR-016**: An action under way MUST show progress, ignore repeated taps, and leave the rest of the
  screen readable.

**Language and accessibility**

- **FR-017**: Every text MUST reuse the web's English wording and its French translation, in the String
  Catalog.
- **FR-018**: The screen MUST meet the constitution's accessibility rules: every field labelled, errors
  announced and tied to their field, confirmations reachable without gestures, unavailable actions read
  with their reason, layout usable at the largest text sizes.

### Key Entities

- **Contact name**: the display way of writing the name (prefix, first, middle, last, suffix, reads as),
  nickname, name before marriage.
- **Way of writing the name**: type (written or pronunciation), language, writing system, pronunciation
  system, full name or parts; one of them is the display name.
- **Photo**: the picture a contact is drawn as, or none (initials).
- **Template choice**: an active contact template and its published versions; the contact uses one.
- **Template change preview**: fields set aside, fields brought back, reminders stopped, reminders
  restarted.
- **Partial state**: whether the contact is partial; whether the instance allows changing it, and why not.
- **Deletion permission**: whether the contact may be deleted, and why not.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A person can fix a contact's name from the phone in under 30 seconds, from the contact's page
  to the page showing the new name.
- **SC-002**: Everything the web's "Edit contact" page lets a person change about a contact can be changed
  from the app, and the web shows the same result.
- **SC-003**: No edit is ever lost silently: in 100% of failures (offline, refusal, unreachable) what was
  typed is still on screen with the reason.
- **SC-004**: A deleted contact never shows again in the app after the deletion is confirmed, online or
  offline.
- **SC-005**: Every control of the screen can be used with VoiceOver alone and at the largest text size,
  and the screen passes the Accessibility Inspector audit.

## Assumptions

- The API already offers every action of the web page; no Monica change is needed. If planning finds an
  ability missing from an instance version the app supports, that section is left out on such instances
  (Edge Cases) rather than worked around.
- The edit screen is a separate screen over the contact's page (as the web's separate page), not an
  in-place editing mode of the page.
- Each section acts on its own, as on the web: "Save the name" saves the name; photo, template, partial and
  delete act at once after their confirmation.
- Editing the template's sections and fields (the "edit" link of each section on the web's contact page)
  is a separate feature; so are the More options menu, restoring a contact from the trash, and editing
  offline.
- Deleted contacts wait 30 days in the vault's trash on the instance; the app says so in the web's words
  but offers no restore in this feature.
- The camera and photo library are used only when the person chooses a photo, with iOS's permission prompts
  and the usual explanations in the String Catalog.
