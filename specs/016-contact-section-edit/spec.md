# Feature Specification: Edit a Section of a Contact's Page

**Feature Branch**: `2026-12-07-contact-section-edit`

**Created**: 2026-12-07

**Status**: Draft

**Input**: User description: "Je veux qu'on puisse maintenant éditer chaque section dans chaque onglet de
chaque contact. Il faut un bouton d'édition avec le stylo dans chaque header. Quand on clique dessus, on
doit afficher l'édition des champs de la section correspondant au type du champ en question. Cette
édition doit se faire dans un composant propre à ce design system et OS, propre à iOS."

**Builds on**: `specs/009-contact-view` (the template page tabs), `specs/010-contact-page-fields` (each
field type drawn on the page, write controls shown inactive per its FR-015), `specs/014-contact-edit`
(the first edit screen: how a write behaves offline and after a refusal, how the offline copy follows a
confirmed change, the photo picker), `specs/004-offline-reading`.

**Web app reference** (Monica repo): `resources/views/app/vaults/contacts/_section.blade.php`. Each
section of a contact's page has an "Edit" button in its header. While editing, the header reads
"Editing" and the panel becomes a form: the error of the whole section on top, one input per field, then
"Saving writes :section only.", "Cancel" and "Save this section". The inputs of the 22 types are in
`resources/views/components/field-input.blade.php`, the reminder under a date in
`field-reminder.blade.php`, the rows of a repeating field in `field-repetitions.blade.php`. A section is
editable when one of its fields takes a value (`ContactViewModel::isEditable`).

**API reference** (`resources/docs/api/06-contacts.php`):

- `PUT vaults/{vault}/contacts/{contact}/sections/{section}` ("Save a section of a contact") writes every
  field of one section in one call. A field left out keeps its value; a field sent as null is emptied. It
  takes `fields`, `labels`, `label_wordings`, `year_is_unknown`, `month_is_unknown`, `new_choices`,
  `reminders`, repeating fields as rows with their ids, and files as multipart form data (a `POST` with
  `_method=PUT`; a file sent empty is removed). It answers the contact, or 422 with the reason on the field
  it concerns.
- `GET vaults/{vault}/contacts/{contact}/pages` gives each field's `input` (the value in the shape the
  save takes back) and, since **monicahq/monica#8160** (merged 2026-12-07), what each field offers:
  `offer.items` (the choices of a select, radio or multiselect, and the labels of an email, phone or
  address, with `is_active` and `takes_wording`), `takes_new_choices`, `min`/`max` of a number,
  `accepted_mime_types`, `max_file_size` and `uploads_available` of a file or image, `relation` (a contact,
  or a record of a given kind), `rows_min`/`rows_max` and the row's `fields` of a repeater,
  `takes_reminder`, `year_may_be_unknown`, and `reminder_input` (an active reminder's settings in the
  shape the save takes). `offer` is null for layout elements, an avatar and a hidden field.
- `GET countries` (an address's country) and `GET vaults/{vault}/search` (the record of a relation).

No Monica change is needed for this feature.

**Same feature on Android**: `../android/specs/016-contact-section-edit` (monicahq/android#29, merged),
built on the same API. iOS follows the same scope, with iOS's own components.

## Clarifications

### Session 2026-12-07

- Q: The API could not receive files. What does the editor do for file, image and avatar fields? → A: The
  API now takes them (monicahq/monica#8160, as built for Android in monicahq/android#29): file and image
  fields are replaced and removed in the editor, sent with the save. The avatar shows read only, since
  the instance takes no value for it in a section; the photo is changed from "Edit contact" (spec 014).
- Q: Is the reminder under a date part of this feature, as the web's section form offers it? → A: Yes,
  included.
- Q: Which iOS component holds the editor? → A: A sheet with a navigation bar (Cancel, the section's
  title, Save) over a grouped form, the system's pattern for editing several values (Contacts, Calendar).
  Pickers inside it are the system's own: date and time pickers, menus, the photo picker and the document
  picker. Decided from the description ("a component of this design system and OS").

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Edit a section's text, numbers and choices (Priority: P1)

On Chandler Bing's "General" tab, each section title has a pencil button on its trailing side. The person
taps the one on "Work". A sheet slides up, titled "Work", with Cancel and Save in its bar. Each field of
the section shows its own control, filled with what is stored: the job title in a text field, notes in a
multi-line field, the number of years with the number keypad, the department as a menu of its list, the
contract type as a list with one checkmark, the skills as a list to tick, "Remote" as Yes or No. The person
changes the job title, ticks one more skill and taps Save. The sheet shows that it is saving, closes, and
the "Work" section shows the new values.

**Why this priority**: These types make up most of every template, and changing what is written about a
contact from the phone is the reason for this feature.

**Independent Test**: Open a contact whose section holds a text, a textarea, a number, a boolean, a select,
a radio and a multiselect. Tap the pencil, change each value and save: the section shows the new values,
and so does the contact's web page.

**Acceptance Scenarios**:

1. **Given** a section with at least one field that takes a value, **Then** its title shows a pencil
   button, read by VoiceOver as "Edit" followed by the section's title.
2. **Given** a section holding only headings, help texts and dividers, **Then** no pencil shows.
3. **Given** the pencil is tapped, **Then** a sheet opens with the section's title, one control per field
   in the template's order, each filled with the stored value, headings starting a new group, help texts
   under their field.
4. **Given** each type, **Then** its control is the one listed in "Controls by type" below.
5. **Given** changed values, **When** Save is tapped, **Then** the section is saved in one call with only
   the fields that changed (the others keep their value), the sheet closes, and the section shows the
   values the instance returns.
6. **Given** nothing changed, **Then** Save is unavailable, and Cancel closes the sheet at once.
7. **Given** a field emptied, **When** saved, **Then** it is emptied on the instance and the page reads
   "Not recorded".
8. **Given** the instance refuses the save (a required field left empty, a number out of bounds, a choice
   no longer offered), **Then** the sheet stays open with what was typed, each refused field shows the
   instance's message under it, a message on the whole section shows at the top, and VoiceOver moves to
   the first error.
9. **Given** a multiselect whose list takes new choices, **When** the person types a new wording and adds
   it, **Then** it shows ticked, and is created on the instance only when the section is saved.
10. **Given** a required field, **Then** it is marked required in words; Save says which required field is
    empty before calling the instance.

---

### User Story 2 - Edit ways to reach the contact and dates, with reminders (Priority: P1)

In "Ways to connect", the email shows an email field with its label ("Personal", "Work", or a label the
person types when the list allows it); the phone a field with the phone keypad and its label; the website a
field with the URL keyboard; the address its parts (street, extended, city, region, postal code, a country
picked from a searchable list, PO box) and its label. In "General", the birthday opens the system date
picker, with "I do not know the year" for a recurring date, and a "Remind me about this date" switch which, when on, offers
how often (once, every week, month or year, every N) and at what time, as the web's box under a date does.

**Why this priority**: Phones, emails, addresses and birthdays are what people update most on a phone, and
the reminder under a birthday is Monica's most used reminder.

**Independent Test**: Change a phone's label from Mobile to Work, fix the postal code of an address, set a
birthday to 19 April without the year, and turn on a yearly reminder at 08:30. The page shows the new
values with the bell, and the contact's reminders list the new reminder.

**Acceptance Scenarios**:

1. **Given** an email, phone or url field, **Then** its text field brings up the matching keyboard and
   offers the matching AutoFill suggestions.
2. **Given** a field with a label list, **Then** a menu offers its labels and, for the label that takes a
   wording, a field to type it.
3. **Given** an address, **Then** its parts show as separate fields and the country is picked from the
   instance's countries, searchable by name.
4. **Given** a date or recurring date, **Then** the system date picker sets it and the date can be
   cleared. For a recurring date, "I do not know the year" keeps day and month only, and a date whose year
   is unknown opens with it on.
5. **Given** a date that takes a reminder, **Then** "Remind me about this date" shows its current reminder (cadence,
   interval, time, name). Turned on, it offers them, with the system time picker. Turned off, the reminder
   is removed on save and the date is kept.
6. **Given** a date left as it was and its reminder unchanged, **When** another field is saved, **Then**
   neither the date nor its reminder is sent.
7. **Given** a duration, **Then** it is entered as hours and minutes and sent as minutes.

---

### User Story 3 - Edit repeating rows (Priority: P2)

A repeating field (phone numbers, vaccines, past jobs) shows each row as a group of its own controls with a
delete button, and "Add another" after the last one. Rows keep their order. Adding stops at the field's
maximum number of rows, and deleting stops at its minimum.

**Why this priority**: Many templates hold phones and emails as repeating rows, but the simple fields
above deliver value without them.

**Independent Test**: A contact with two phone rows: add a third, delete the first, change the second and
save. The page shows the two remaining rows in order, with the new value.

**Acceptance Scenarios**:

1. **Given** a repeating field, **Then** each stored row shows as a group of controls, in stored order.
2. **When** "Add another" is tapped, **Then** an empty row appears with the row's fields, even when the
   field held no row before, and its first control takes focus.
3. **When** a row's delete button is tapped, **Then** the row goes and VoiceOver says which row was
   deleted. Nothing is deleted on the instance until Save.
4. **Given** the maximum number of rows, **Then** "Add another" is unavailable and says why ("This is as many as this field takes."); at the minimum,
   rows cannot be deleted.

---

### User Story 4 - Link a person or a record, attach a file or a photo (Priority: P3)

A relation field shows the contact or record it points to, with Change and Remove. Change opens a search
of the vault, limited to the contacts or to the kind of record the field points to, and the person picks
one. A file field shows its file with Replace and Remove; Replace opens the system document picker. An
image field shows its thumbnail with Replace and Remove; Replace opens the system photo picker. A new file
is sent only when the section is saved.

**Why this priority**: Relations and files are rarer in templates and need a search and an upload.

**Independent Test**: Set "Partner" to Monica Geller through the search, replace a photo with one from the
library, remove a PDF and save. The page shows Monica, the new photo, and no PDF.

**Acceptance Scenarios**:

1. **Given** a relation field, **When** Change is tapped, **Then** a search of the vault opens, limited to
   what the field may point to, and the picked one shows in the field.
2. **Given** a file field, **When** Replace is tapped, **Then** the system document picker opens, limited
   to the kinds the field accepts. A file larger than the instance takes is refused before sending, with
   the reason.
3. **Given** an image field, **When** Replace is tapped, **Then** the system photo picker opens without
   asking for any permission.
4. **Given** Remove is tapped on a file and the section saved, **Then** the field no longer holds it.
5. **Given** the account cannot upload files right now, **Then** the field says so and offers no Replace,
   as the web does; Remove still works.

---

### Edge Cases

- **Leaving with changes**: Cancel or a swipe down on a sheet holding changes asks to discard them
  (Discard Changes / Keep Editing); without changes it closes at once.
- **Offline, or the page shown from its kept copy**: the pencils show and the sheet opens from the kept
  copy with the "Not up to date" notice, as "Edit contact" does (spec 014). Save needs the instance: when it
  cannot be reached, the sheet keeps what was typed, says so and offers "Try again". Nothing is written to
  the phone alone and nothing is queued.
- **The app sent to the background during an edit**: what was typed is still there on return.
- **Session ended during an edit**: the app goes to the welcome screen as everywhere else; nothing is sent.
- **Sensitive field the session may not read**: shown with its hidden mark, not editable, never sent.
- **Contact changed on the web meanwhile**: fields not changed in the sheet are not sent, so they are not
  overwritten.
- **Contact deleted, or moved to another template meanwhile**: the save is refused; the sheet says the
  section no longer exists, closes, and the contact's page reloads.
- **A field of a type the app does not know**: shown read only with its current value, and never sent.
- **A choice switched off in its list but held by the contact**: shown picked and marked as no longer
  offered; it can be unpicked but not picked again.
- **A section split by headings into several cards on the page**: one pencil, on the section's title; the
  sheet holds the whole section. A section without a title has its pencil on its first card, still read
  "Edit" with the section's name.
- **An older instance without monicahq/monica#8160** (no `offer`): the fields needing it (select, radio,
  multiselect, labels, relation, file, image, repeater, and a date's reminder) show read only in the sheet
  and say they are edited on the web; the other fields stay editable.
- **Largest text size**: controls, labels and rows wrap; nothing is cut.
- **Save tapped twice**: Save is unavailable while a save is under way.

## Requirements *(mandatory)*

### Controls by type

| Type | Control in the sheet |
|------|----------------------|
| text | One-line text field |
| textarea | Multi-line text field that grows with its text |
| number | Text field with the number keypad; its bounds said under it |
| duration | Hours and minutes |
| boolean | Yes / No choice, unanswered when neither is picked; can be set back to unanswered when not required |
| url, email, phone | Text field with the URL, email or phone keyboard and AutoFill type |
| email, phone, address with labels | A label menu: the list's labels, and a typed wording for the label that takes one |
| select | Menu picker of the list, with "None" when not required |
| radio | List of the items with a checkmark on the picked one |
| multiselect | List of the items to tick; "Add a choice" when the list takes new ones |
| date, recurring date | System date picker and a clear button; for a recurring date, "I do not know the year"; when it takes a reminder, "Remind me about this date" with its cadence, interval, time (system time picker) and name |
| address | One field per part, a searchable country list, its label |
| relation | The contact or record it points to, Change (search of the vault) and Remove |
| file | The file's name, kind and size, Replace (system document picker) and Remove |
| image | Its thumbnail, Replace (system photo picker) and Remove |
| repeater | One group of controls per row, delete per row, "Add another" |
| heading, help, divider | Drawn as group titles, footers and separators, not editable |
| avatar | Its picture, read only: changed from "Edit contact" (spec 014) |

### Functional Requirements

**Entry point**

- **FR-001**: On every template page tab, each section holding at least one field that takes a value MUST
  show a pencil button on the trailing side of its title, at least 44 by 44 pt, read "Edit" followed by
  the section's title. It replaces the inactive write control of spec 010 for that section. A section of
  only layout elements MUST NOT show one.
- **FR-002**: The pencil MUST open the section's editor as a sheet over the contact's page, with Cancel,
  the section's title and Save in its navigation bar, and the section's fields in the template's order in
  a grouped form, each with the control of "Controls by type", filled from the stored value.
- **FR-003**: Pickers MUST be the system's own: date and time pickers, menus, the photo picker and the
  document picker. The app MUST NOT ask for photo library or file access permission.
- **FR-004**: Choices, labels, number bounds, accepted files, the relation's target, row limits and
  whether a date takes a reminder MUST come from what the instance says each field offers. The app MUST
  NOT read the template for them.

**Saving**

- **FR-005**: Save MUST be unavailable until something changed. It MUST write the section in one call,
  sending only the fields whose value changed (with their label, unknown year or month, reminder, new
  choices or rows), and a file only when one was picked or removed.
- **FR-006**: After the instance confirms, the sheet MUST close, the section MUST show the instance's new
  values, and the offline copy MUST hold them, so they show offline and after a relaunch.
- **FR-007**: A refused save MUST keep the sheet open with what was typed, show each of the instance's
  messages under the field it names and a message on the whole section at the top, and move VoiceOver to
  the first error.
- **FR-008**: Before sending, the app MUST check what it can know (a required field empty, a number out of
  bounds, a file too large or of a kind not accepted) and say so on the field, without calling the
  instance.
- **FR-009**: Closing a sheet holding changes MUST ask whether to discard them; without changes it closes.
- **FR-010**: Every save MUST need the instance. Offline or unreachable, the sheet MUST keep what was
  typed, say why and offer to try again. Nothing is written to the phone's copy before the instance
  confirms, and nothing is queued.
- **FR-011**: A save under way MUST show progress and ignore repeated taps. Opening the sheet MUST NOT
  change anything on the instance; only Save writes.

**Field rules**

- **FR-012**: A sensitive field the session may not read, a field of a type the app does not know, and
  an avatar MUST show read only in the sheet and never be sent.
- **FR-013**: A date or recurring date that takes a reminder MUST offer it (on or off, cadence, interval,
  time, name), filled from its current reminder and sent with the save only when changed.
- **FR-014**: A repeating field MUST allow adding, deleting and changing rows within the limits the
  instance gives, sending the rows in order with their ids.
- **FR-015**: A relation field MUST be set through a search of the vault limited to what it may point to,
  and MUST be removable.
- **FR-016**: A choice switched off but held by the contact MUST show picked and marked as no longer
  offered. It can be unpicked but not picked again.
- **FR-017**: On an instance without monicahq/monica#8160, the fields needing what a field offers MUST
  show read only in the sheet with a line saying they are edited on the web; the others stay editable.

**Language and accessibility**

- **FR-018**: Every new text MUST be in English and French, reusing the web's wording and its French
  translations where they exist ("Edit", "Save this section", "Saving writes :section only.", "Cancel",
  "Remind me about this date", "Repeats", "Add another", "I do not know the year"...).
- **FR-019**: The pencil and the sheet MUST meet Principle VII. Each control is labelled with its field's
  name. Required and error states are said in words, never by colour alone. A help text is read with its
  control. Single and multiple choice lists announce their selected state. Targets are at least 44 by
  44 pt. It works in light and dark, and at the largest text sizes with nothing cut. The sheet can be
  dismissed without a gesture, and each row action (delete a row, remove a file) has a visible button, not
  only a swipe.

### Key Entities *(include if feature involves data)*

- **Section being edited**: its id, title, and its fields with their stored and typed values.
- **Field offer**: what a field accepts: items (id, label, switched off, takes a wording), new choices
  allowed, number bounds, accepted file kinds and largest size, uploads available, relation target, least
  and most rows with the row's fields, takes a reminder, year may be unknown.
- **Typed value**: per field, the value in the shape the save takes, its label and wording, unknown year
  or month, reminder, new choices, picked or removed file, rows.
- **Field error**: the field (or row and sub-field) it belongs to, and the instance's or the app's message.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Every type that takes a value in a section (18 of the 22 template types) can be changed from
  the iPhone. This is checked by hand on one contact holding all of them, and the web shows the same values
  afterwards.
- **SC-002**: Changing one text, choice or yes/no value of a section takes at most four taps from the
  contact's tab (pencil, field, change, Save).
- **SC-003**: No edit is ever lost silently: in 100% of failures (refusal, offline, unreachable) what was
  typed is still there and the reason is shown.
- **SC-004**: Fields not changed in the sheet are never sent, so a value changed on the web meanwhile is
  never overwritten by an untouched field.
- **SC-005**: The Accessibility Inspector audit reports no issue on the sheet of a section holding every
  type. A whole section can be edited and saved with VoiceOver alone at the largest text size.

## Assumptions

- "Each section in each tab" means the sections of the contact's template page tabs. Overview (reminders,
  family, groups, life events) and Relationships are not template sections. Their blocks keep their own
  "Add" actions, which are out of scope here, as on Android. The name, photo and template keep the edit
  screen of spec 014.
- The editor is a native iOS sheet with a grouped form, using the system's controls, colours and spacing,
  not a copy of the web's inline form. The app's theme only colours what the system leaves open.
- One section is edited at a time, as on the web. There is no per-field save and no saving while typing.
- Who may edit is decided by the instance: the app shows the pencil, and a refusal shows like any other
  refused save.
- Countries come from the instance's list of countries; contacts and records come from the vault's
  existing search.
- A file picked is sent with the save only; nothing is uploaded before Save.
- The "Add Details" button of an empty page stays inactive in this feature.
