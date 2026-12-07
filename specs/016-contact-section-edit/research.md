# Research: Edit a Section of a Contact's Page

Sources read: Monica `main` after monicahq/monica#8160 (`app/Http/Controllers/Api/ContactSectionController.php`,
`app/Http/Resources/ContactPagesResource.php`, `app/Enums/FieldTypeEnum.php`, `app/Helpers/FieldValueRules.php`,
`resources/docs/api/06-contacts.php`, `resources/views/components/field-input.blade.php`,
`field-reminder.blade.php`, `field-repetitions.blade.php`, `lang/fr_FR.json`); the Android app's
`specs/016-contact-section-edit` (monicahq/android#29); this app's specs 010 and 014 and their code.

## R1. Where the editor's data comes from

- **Decision**: fill the editor from the pages part the contact page already holds (from the instance or
  from the offline copy). Since monicahq/monica#8160, each field of `GET …/pages` carries `is_required`,
  `input` (the value in the save's shape), `offer` (what it accepts) and `reminder_input` (its active
  reminder in the save's shape). Save with `PUT …/contacts/{c}/sections/{s}`. Only the country list and
  the relation search are asked when the person opens them.
- **Rationale**: no request to open the sheet, so it opens at once and offline (spec, Edge Cases). This is
  the same path Android uses, and no Monica change is needed.
- **Alternatives**: reading the template version and value lists (settings endpoints, not open to every
  member, duplicating the instance's rules on switched-off items) was rejected. So was a separate form
  endpoint per section (one more request and a second shape of the same fields).

## R2. What the instance says about each type

Read in `FieldTypeEnum`, `FieldValueRules`, `SetFieldValues`, and confirmed by Android's research (R2):

- **Types with an input** (`hasAnInput`): text, textarea, number, boolean, url, email, phone, select,
  multiselect, radio, date, recurring date, duration, relation, file, image, address and repeater (18).
  **Avatar has none**: `offer` is null for it and the save ignores it, so it shows read only.
- **Reminder** (`canDriveAReminder`): date and recurring date at the top of a section only
  (`offer.takes_reminder`). Never inside a repeater row.
- **Unknown year** (`mayHaveAnUnknownPart`): the recurring date only (`offer.year_may_be_unknown`). A plain
  date has no "I do not know the year". `month_is_unknown` exists, but the web never offers it: the app
  sends it back unchanged and never offers it either.
- **Labels**: an email, phone or address with a label list gives its labels in `offer.items`. The item with
  `takes_wording` takes a wording typed beside it (`label_wordings`). Without a list, `items` is empty and
  no label is shown.
- **Choices**: active items in list order, plus a switched-off item only when the contact holds it
  (`is_active: false`). A switched-off item cannot be picked again. `takes_new_choices` is true only for a
  multiselect with a list at the top of a section.
- **Number**: `min`/`max` when set. **Duration**: whole minutes, at least 1.
- **Files**: `accepted_mime_types` (empty means any kind; `image/*` for an image that sets none),
  `max_file_size` in bytes, and `uploads_available`.
- **Relation**: `{target: contact}` or `{target: entity, entity_type: {id, name} | null}`.
- **Repeater**: `rows_min`, `rows_max`, and `offer.fields`, the row's fields with every value null, so a
  first row can be added. Rows are sent in order with their ids. A row left out is deleted.
- **Address**: `po_box, extended, street, city, region, postal_code, country` (a code from
  `GET /countries`, or empty), or `country_name` for a place not on the list.

## R3. The container: a sheet holding a grouped form

- **Decision**: `.sheet` on the contact screen, holding a `NavigationStack` with a `Form`. The toolbar has
  Cancel (`.cancellationAction`), the section's title (`.navigationBarTitleDisplayMode(.inline)`) and Save
  (`.confirmationAction`, bold, disabled until something changed). `.interactiveDismissDisabled` applies
  while the draft holds changes, and a swipe down then shows the Discard Changes / Keep Editing dialog
  (`confirmationDialog`), as Contacts and Calendar do. The country list and the relation search are pushed
  inside the sheet's `NavigationStack` as searchable lists. The sheet is `.presentationDetents([.large])`.
- **Rationale**: Apple's HIG pattern for editing several values. It is the same container as spec 014's
  "Edit contact", so both edit screens behave alike. The page stays underneath, so closing returns to the
  same tab and scroll position.
- **Alternatives**: editing in place in the card, as the web does, was rejected: the keyboard and pickers
  inside a scrolling tab, and the draft state would land in the already large `ContactViewModel`. A
  full-screen cover was rejected because it is not the system's pattern for a form that can be cancelled.

## R4. The control of each type (system components)

| Type | Control |
|---|---|
| text | `TextField` |
| textarea | `TextField(axis: .vertical)` with `lineLimit(3...)` |
| number | `TextField` with `.keyboardType(.decimalPad)`, the bounds in the footer |
| duration | two `TextField`s (hours, minutes) with `.numberPad`, in one row that wraps at accessibility sizes |
| boolean | `Picker` `.segmented` Yes / No. When not required, a third "Not set" segment unanswers it |
| url / email / phone | `TextField` with `.URL` / `.emailAddress` / `.phonePad` keyboard, `.textContentType(.URL / .emailAddress / .telephoneNumber)`, no autocapitalisation or autocorrection for url and email |
| label | `Picker` `.menu` of `offer.items`, then a `TextField` for the wording when the picked item `takes_wording` |
| select | `Picker` `.menu`, with "None" when not required |
| radio | `Picker` `.inline` (a checkmark on the picked row) |
| multiselect | one row per item with a checkmark (`Button` rows with `.isSelected` trait), then "Add a choice" (`TextField` with an Add button) when `takes_new_choices` |
| date | `DatePicker` `.compact` (date only) and a clear button. Unset shows "Add a date" |
| recurring date | the same, plus `Toggle` "I do not know the year". When it is on, a month `Picker` and a day `Picker` replace the `DatePicker`, and the year sent is a placeholder (the API reads only day and month then) |
| reminder | `Toggle` "Remind me about this date", then "Repeats" (`Picker` `.menu`: Once, Every week, Every month, Every year), interval (`Stepper`), "At" (`DatePicker` `.hourAndMinute`) and "It will say" (`TextField`, placeholder: the default name) |
| address | one `TextField` per part with `.textContentType` (`.fullStreetAddress`/`.streetAddressLine2`, `.addressCity`, `.addressState`, `.postalCode`), a "Country" row pushing a searchable list, and its label |
| relation | the related row as on the page (face or record icon, name), "Change" pushing a searchable list, "Remove" |
| file | the file tile as on the page, "Replace" (`.fileImporter`, limited to the accepted types) and "Remove" |
| image | the thumbnail, "Replace" (`PhotosPicker`, images only, no permission) and "Remove" |
| repeater | one `Section` per row, its children by the rules above, a "Remove" button in the row's header, then "Add another" |
| heading | starts a new `Section` with it as header |
| help | the footer of the field it follows, or of the group |
| divider | nothing more: the next group is already a new `Section` |
| avatar, hidden, unknown type | `LabeledContent` read only, with the value as the page writes it |

- **Rationale**: system controls bring VoiceOver, Dynamic Type, Voice Control and Full Keyboard Access
  without extra work (Principle VII). The year-unknown recurring date cannot use `DatePicker`, which
  always shows a year, so month and day menus are the native alternative.
- **Alternatives**: a custom wheel for day and month was rejected (more code, worse accessibility). For a
  multiselect, a `Toggle` per item was rejected: a checkmark list is how iOS picks several items from a
  list (Settings, Reminders).

## R5. One view model, one draft

- **Decision**: `SectionEditViewModel` (`@Observable @MainActor`) owns one `SectionEditUiState` built from
  the `TemplateSection` and the page's staleness. The draft is `SectionDraft`: one `DraftItem` per
  element of the section, each either a layout element, a read-only field with its reason, or an editable
  field holding a `FieldDraft`. `FieldDraft` is an enum by kind of input (data-model.md) that keeps the
  stored value (baseline) beside the typed one. Events are plain methods (`setText`, `pick`, `toggle`,
  `addRow`...) keyed by a `FieldPath` (field id, plus the row and child inside a repeater).
- **Changes**: a pure `SectionDraft.changes() -> SectionChanges` holds only the fields whose typed value
  differs from the baseline, with their label, unknown year, new choices and reminder. A repeater that
  changes in any way (a row added, removed or edited) is sent whole, rows in order with their ids. An
  emptied field is sent as null. A reminder is sent only when it changed; turned off, it is sent as null.
- **Rationale**: Principle IV: every decision sits in pure functions and the view model, with unit tests.
  SC-004: an untouched field is never sent.

## R6. Checks before sending

- **Decision**: a pure `SectionDraft.check() -> [FieldPath: FieldProblem]`. It finds a required field left
  empty, a number that is not one or is out of bounds, a duration under one minute, a file larger than
  `max_file_size` or of a kind not accepted, more or fewer rows than allowed, and a reminder on an empty
  date. Anything else is the instance's to judge. Save runs the check first. With problems, nothing is sent
  and VoiceOver moves to the first one.
- **Wording**: the web's validation lines, with the field's name filled in (`lang/en.json` and
  `fr_FR.json`: "The :attribute field is required.", "The :attribute field must be between :min and :max."...).

## R7. Mapping the instance's refusals

- **Decision**: a pure `FieldPath.from(errorKey:)` reads the 422 keys `fields.{id}`, `fields.{id}.{part}`
  (address), `fields.{id}.{n}.values.{child}` (rows), `labels.{id}`, `label_wordings.{id}`,
  `new_choices.{id}.{n}`, `year_is_unknown.{id}` and `reminders.{id}.*`, each mapped to its field (and row
  and child). The bare key `fields`, and any key that names no shown field, becomes the section's message
  at the top. `Refusal` already keeps the first message of each key.

## R8. Multipart upload

- **Decision**: when the changes hold a picked file, send `POST` with `_method=PUT` as
  `multipart/form-data`. A pure `SectionChanges.formParts()` flattens the body into bracketed keys
  (`fields[118]`, `fields[150][0][id]`, `fields[150][0][values][151]`, `labels[118]`,
  `reminders[121][cadence]`, booleans as `1`/`0`, null as an empty string), adds each file as a part under
  its key, and adds an empty string for a removed file. A pure `MultipartBody` writes the bytes with a
  random boundary. `MonicaClient` gains `send(method:url:multipart:token:)`, and `SessionManager` gains
  `authorizedUpload(_:_:)` with the same renewal and retry-after-401 as `authorized`. Without a file, the
  body is JSON, which keeps nulls and types exact.
- **Rationale**: PHP reads uploaded files on `POST` only (documented on the endpoint). Laravel turns `""`
  into null, so "emptied" survives the form. The same client ability will carry spec 014's photo (its PR 2
  has not shipped yet, so this feature adds it).
- **Reading the file**: the bytes are read when the person picks it: through a security-scoped URL for
  `.fileImporter`, and through `loadTransferable(type: Data.self)` for `PhotosPicker`. The size and kind are
  checked at once and the bytes kept in the draft. A file is at most `max_file_size` (a few MB), which is
  acceptable in memory for one sheet.

## R9. After a save

- **Decision**: `ContactPageRepository.saveSection` sends the changes, keeps the contact summary it answers
  (as `saveName` does) and returns it. On success the sheet closes, and `ContactViewModel.sectionSaved(_:)`
  applies the summary, then reloads the `.pages` and `.reminders` parts with the existing `loadPart`, which
  replaces their copies. The section shows its previous values until the pages answer.
- **Rationale**: the save answers the contact, not the pages, and the instance writes the values (dates,
  addresses, choices) in the person's formats. Re-reading is simpler and more correct than patching the copy
  from what was sent. Reminders change when a date's reminder does.
- **Alternatives**: patching the copy locally was rejected (it re-implements the instance's formatting). So
  was reloading all six parts: the other parts do not change with a section.
- **Not found (404)**: the contact or section is gone. The sheet says "This section no longer exists." and
  closes on OK, and the page reloads all parts (as after a deletion on the web).

## R10. Offline and staleness

- **Decision**: as in spec 014 (R9 there), the pencils are active whenever the pages part has a value,
  fresh or stale. The sheet opens from it and shows the "Not up to date" line at the top when stale. Save
  needs the instance: a network failure keeps the draft and shows the connection message with "Try again".
  Nothing is queued. Countries and the relation search, which need the instance, say so when it cannot be
  reached.
- **Note**: Android makes the pencils inactive offline instead. Each app follows its own existing edit
  pattern (constitution, product context). iOS keeps 014's, which loses nothing typed either way.

## R11. Instances without monicahq/monica#8160, and old copies

- **Decision**: a field whose `offer` is missing, on a type that needs it (select, radio, multiselect,
  labelled email, phone or address, relation, file, image, repeater, and the reminder of a date), is drawn
  read only, with one line: "Edit this field on the web for now." Text, textarea, number, duration,
  boolean, url, unlabelled email and phone, address without a label, and date (without a reminder) stay
  editable from `input`. The pencil shows when at least one field is editable.
- **Old offline copy**: `TemplateField` gains optional properties, so a copy kept before this version still
  decodes, and its fields are then treated as "no offer" until the pages reload, which happens at once
  online.

## R12. The pencil on the page

- **Decision**: `SectionBlocks` already turns a section into cards. Its first card carries the section's
  id and whether the section is editable (`TemplateSection.isEditable`: one field with an input that is not
  hidden). `TemplatePageView` draws the title in an `HStack` with a pencil `Button`
  (`Image(systemName: "pencil")`, a 44 by 44 pt frame, label "Edit :section"). A section without a title
  gets the pencil in a header row of its own. The page passes `onEditSection(sectionID)` down.
- The page's state does not change on a tap: `ContactScreen` asks `ContactViewModel.makeSectionEditor(_:)`,
  as Edit does with `makeEditor()`.

## R13. Countries and relation search

- **Countries**: `GET /api/v1/countries`, asked once per sheet the first time the list opens. It is not
  kept: preparing a write falls under the constitution's write exception. `CountryRepository` would have
  one method, so the method goes on `ContactPageRepository` (`countries()`), per Principle I.
- **Relation**: `SearchRepository` gains `records(vaultID:query:group:)`, where `group` is `people` or
  `entity-type-{id}`. With `entity_type` null, the search runs without `group` and keeps only the entity
  groups. Results are not kept (the server-search exception, as in spec 008). The pushed list is searchable,
  starts empty with a prompt, and searches as the person types (debounced 300 ms, as in spec 008).

## R14. Wording

The web's strings and their French are reused: "Edit" (Éditer, used as "Edit :section" for VoiceOver),
"Save this section" (the Save button's VoiceOver label; the visible text is the system's short "Save"),
"Saving writes :section only." (footer of the form), "Cancel", "None" (Aucune), "I do not know the year"
(Je ne connais pas l'année), "Remind me about this date", "Repeats", "At", "It will say", "Time zone",
"Saving now removes this reminder. The date itself stays exactly where it is.", "Add another", "Remove"
(Retirer), "This is as many as this field takes.", "This one goes when you save the section.", and the
validation lines. Strings missing from the web's French ("Discard Changes", "Keep Editing", "Edit this
field on the web for now.", "This section no longer exists.") are translated in the String Catalog.

## R15. Delivery

- Two pull requests on this spec, each passing the definition of done:
  1. **US1 + US2**: the pencil, the sheet, the draft, the checks, the refusals, the JSON save, the reload,
     and the simple types, labels, address and country, dates and reminders.
  2. **US3 + US4**: repeaters, relation search, files and images with the multipart upload.
- Each pull request adds the fake instance's routes (`FakeMonica+SectionEdit.swift`: the save, countries,
  and search groups), and gives `offer`, `input` and `reminder_input` to the fields of the fake's sample
  pages (`FakeMonica+ContactPage.swift`), so the tests and the debug build have editable sections.
