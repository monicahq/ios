---

description: "Tasks to edit a section of a contact's page"
---

# Tasks: Edit a Section of a Contact's Page

**Input**: Design documents from `specs/016-contact-section-edit/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/monica-api.md, contracts/ui.md, quickstart.md

**Tests**: Required by the constitution (Principle III). That means repository tests against `FakeMonica`,
view model tests for every state and event, and pure functions tested on their own, each written before
the code it covers. There are no UI tests (Principle IV).

**Organization**: by user story, in priority order. Delivery is in two pull requests (research.md R15):
- **PR 1**: Phases 1–4 (setup, foundation, US1, US2) and the Polish phase.
- **PR 2**: Phases 5–6 (US3, US4) and the Polish phase again.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1–US4)

---

## Phase 1: Setup

- [X] T001 Run `xcodegen generate` and the unit tests on branch `2026-12-07-contact-section-edit` for a green start (commands in `specs/016-contact-section-edit/quickstart.md`)
- [X] T002 Collect the English and French wording of research.md R14 and contracts/ui.md from `../monica/lang/en.json` and `../monica/lang/fr_FR.json` (and `field-reminder.blade.php`, `field-repetitions.blade.php`, the validation lines). List the keys to add, and the ones with no French on the web, in a scratch note for T012

---

## Phase 2: Foundational (blocking prerequisites)

**Purpose**: reading what each field offers, the draft, the save, the pencil and an empty sheet. Every story builds on it.

### Tests first

- [X] T003 [P] Write `MonicaTests/Data/JSONValueTests.swift`: decode and encode each case of `JSONValue` (data-model.md `FieldInput.value`), round-trip of an address object and an array of ids, `.null` encodes as JSON null
- [X] T004 [P] Extend `MonicaTests/Data/ContactPage/ContactPageDecodingTests.swift` with fixtures from contracts/monica-api.md §1:
  - a phone with `offer.items` and `input.label_id`
  - a select with a switched-off held item
  - a multiselect with `takes_new_choices`
  - a number with `min`/`max`
  - a recurring date with `year_may_be_unknown`, `takes_reminder` and `reminder_input`
  - a repeater with `offer.fields`, `rows_min` and `rows_max`
  - a hidden field (no offer)
  - an answer without `offer` (older instance)
  - an offline copy encoded before this feature (JSON without `is_required`, `input`, `offer`, `reminder_input`), which still decodes

  Cover data-model.md `TemplateField.isRequired`, `TemplateField.input`, `TemplateField.offer` and `TemplateField.reminderInput`.
- [X] T005 [P] Write `MonicaTests/Data/ContactPage/SectionDraftTests.swift` (foundation part):
  - `SectionDraft(section:)` keeps the template order, with heading, help and divider as layout items
  - a hidden field is `.readOnly(.hidden)`, an avatar and an unknown type are `.readOnly(.notHere)`, and a select without `offer` is `.readOnly(.onTheWeb)`
  - a text field is `.field(.text)` with its `input.value` as baseline
  - `hasChanges` is false at first, true after a typed change, and false again when the text is typed back
  - `changes()` sends only the changed text field, and an emptied text as `.null`
  - `TemplateSection.isEditable` (data-model.md `TemplateSection.isEditable`) is false for a section of layout only or of hidden fields
- [X] T006 [P] Write `MonicaTests/Data/ContactPage/SectionChangesTests.swift` (foundation part):
  - `json()` writes `fields`, `labels`, `label_wordings`, `year_is_unknown`, `new_choices` and `reminders` as in contracts/monica-api.md §2, with sorted keys, leaving out empty maps and keeping nulls
  - `FieldPath.from(errorKey:)` reads `fields.118`, `fields.118.postal_code`, `fields.150.1.values.151`, `labels.118`, `label_wordings.118`, `new_choices.130.0`, `year_is_unknown.121` and `reminders.121.time`, and gives nil for `fields` and for unknown keys (research.md R7)
- [X] T007 [P] Write `MonicaTests/Data/ContactPage/ContactPageRepositorySectionTests.swift`:
  - `saveSection` sends a `PUT` to `…/sections/{id}` with the JSON body, keeps and returns the summary on 200
  - throws `.invalid` with the field keys on 422
  - throws `.notFound` on 404
  - throws `.failed(network)` offline and writes nothing to the copy
  - `countries()` decodes the list of contracts/monica-api.md §3 and keeps nothing

  Use `FakeMonica` and `Harness`.
- [X] T008 [P] Write `MonicaTests/ContactPage/SectionEditViewModelTests.swift` (foundation part), covering the transitions of data-model.md:
  - opens with the draft and `staleSince`, and `canSave` is false
  - an edit clears that field's problem
  - save with no change does nothing
  - save sends the changes and calls `onSaved` with the summary
  - 422 puts the messages on their fields, the rest in `sectionMessage`, and focus goes to the first problem in template order
  - 404 sets `isGone`
  - offline sets `.offline` and keeps the draft, and `tryAgain` sends again
  - session ended changes nothing
  - a second save while saving is ignored
  - cancel without changes closes; cancel with changes asks; `keepEditing` and `discard` behave as their names say
- [X] T009 [P] Write `MonicaTests/ContactPage/ContactViewModelSectionTests.swift`:
  - `makeSectionEditor(sectionID)` builds an editor from the pages part, fresh or stale, and gives nil when the section is unknown or not editable
  - `sectionSaved(summary)` applies the summary and reloads the `.pages` and `.reminders` parts only (research.md R9)
  - a gone section reloads every part

  Also extend `MonicaTests/Data/ContactPage/SectionBlocksTests.swift`: the first card of a section carries its `sectionID` and `isEditable` (research.md R12).

### Implementation

- [X] T010 Create `Monica/Data/JSONValue.swift`: the `Codable, Hashable, Sendable` enum of data-model.md `FieldInput.value`, with small accessors (`string`, `number`, `bool`, `ints`, `object`)
- [X] T011 Extend `Monica/Data/ContactPage/ContactPage.swift` and `Monica/Data/ContactPage/TemplateFieldResource.swift`:
  - decode `is_required`, `input`, `offer` and `reminder_input` as optional properties of `TemplateField`, following data-model.md `TemplateField.isRequired`, `TemplateField.input`, `TemplateField.offer`, `TemplateField.reminderInput`
  - add the new types: `FieldInput` (`labelID`, `labelWording`, `yearIsUnknown`, `monthIsUnknown`), `FieldOffer` (every property of data-model.md, with `offer.fields` decoded into `rowFields`), `OfferedItem`, `RelationTarget` and `ReminderInput`
  - a hidden field keeps none of them
  - add `TemplateSection.isEditable`
- [X] T012 Add the foundation strings to `Monica/Resources/Localizable.xcstrings`, English and French, from T002:
  - "Edit :section" (pencil label)
  - Save / Cancel (system)
  - "Saving writes :section only."
  - "Required"
  - "Discard Changes" / "Keep Editing"
  - "This section no longer exists."
  - "Edit this field on the web for now."
  - "Changed from Edit contact."
  - ":section saved."
  - "The section was not saved."
  - the section-level messages
- [X] T013 Create `Monica/Data/ContactPage/SectionDraft.swift`:
  - `FieldPath` with `from(errorKey:)`, `DraftItem`, `ReadOnlyReason`
  - `FieldDraft` with its `.text` case first, and the other cases as stubs that make `.readOnly(.onTheWeb)` until their story
  - `SectionDraft(section:)`, `hasChanges`, `changes()`, `check()` (required text only for now)
  - `FieldDraft.make` follows research.md R11 for a missing `offer`
- [X] T014 Create `Monica/Data/ContactPage/SectionChanges.swift`: `SectionChanges` (data-model.md `SectionChanges.fields`, `.labels`, `.labelWordings`, `.yearIsUnknown`, `.newChoices`, `.reminders`, `.files`), `isEmpty`, `json()`, and `FieldProblem` (data-model.md "Validation rules")
- [X] T015 Add `saveSection(_ changes: SectionChanges, sectionID:vaultID:contactID:)` to `Monica/Data/ContactPage/ContactPageRepository.swift`, sending JSON through the existing `write` (with the section route) and keeping the summary. Add `countries() async throws(ApiError) -> [Country]` (with `Country(code, name, isFavourite)`), not kept, as research.md R13 says.
- [X] T016 Create `Monica/Debug/FakeMonica+SectionEdit.swift`: answer `PUT`/`POST …/sections/{id}` (record the body, answer the contact, or the 422/404 a test sets), and `GET /api/v1/countries`. Give `is_required`, `input`, `offer` and `reminder_input` to the sample fields built in `Monica/Debug/FakeMonica+ContactPage.swift` (`field(...)` helpers).
- [X] T017 Make `SectionBlocks` carry `sectionID` and `isEditable` on a section's first card in `Monica/Data/ContactPage/SectionBlocks.swift` (done instead in `TemplatePageView`, which draws the blocks section by section and reads `TemplateSection.isEditable`; `SectionBlock` is unchanged)
- [X] T018 Create `Monica/ContactPage/SectionEdit/SectionEditUiState.swift` and `Monica/ContactPage/SectionEdit/SectionEditViewModel.swift`, with the state and transitions of data-model.md "Screen state":
  - text editing events
  - `save()` runs `check()` first, then the repository, with the error mapping of research.md R7, as `ContactEditViewModel.fail` does
  - `tryAgain()`, `cancel()`, `keepEditing()`, `discard()`
  - an `onSaved` result
- [X] T019 Add `makeSectionEditor(_:)` and `sectionSaved(_:)` to `Monica/ContactPage/ContactViewModel.swift` (research.md R9)
- [X] T020 Create `Monica/ContactPage/SectionEdit/SectionEditScreen.swift`, stateless, per contracts/ui.md:
  - `NavigationStack` and `Form`, toolbar Cancel / title / Save with progress
  - stale line, section message with "Try again"
  - one `Section` per field (header label and "Required", footer help and problem)
  - headings as new sections, read-only rows (`LabeledContent` with their reason), the form footer
  - `.interactiveDismissDisabled`, the discard `confirmationDialog`, the gone alert
  - `AccessibilityFocusState` on the first problem
  - `Monica/ContactPage/SectionEdit/FieldEditorView.swift` switches on `FieldDraft`, with the `.text` control only for now
- [X] T021 Add the pencil beside editable section titles in `Monica/ContactPage/TemplatePageView.swift`, per contracts/ui.md "The pencil": 44 pt, "Edit :section", and a header row for a section without a title. Thread `onEditSection` through `ContactTabsView`/`ContactScreen`. Present the sheet in `Monica/ContactPage/ContactScreen.swift` the way the Edit contact sheet is presented, announcing ":section saved." after the transition.

**Checkpoint**: on the fake and on a local instance, a text field of any section can be changed and saved; the page reloads.

---

## Phase 3: User Story 1 - Edit a section's text, numbers and choices (Priority: P1) 🎯 MVP

**Goal**: every simple type and every choice type edits with its system control and saves.

**Independent Test**: spec.md US1. A section holding a text, textarea, number, boolean, select, radio and multiselect: change each one and save, and the page and the web show the new values.

### Tests first

- [X] T022 [P] [US1] Extend `MonicaTests/Data/ContactPage/SectionDraftTests.swift`:
  - textarea as `.text`
  - number: baseline from `input.value` written for the locale; `changes()` sends a number; `check()` gives `.notANumber` and `.outOfRange` from data-model.md `FieldOffer.min`/`FieldOffer.max`
  - duration: minutes split into hours and minutes and sent back as minutes, with `.durationTooShort`
  - yes/no: true, false and unanswered (sent as `.null`)
  - select and radio: `.choice` from `input.value`, "None" sends `.null`, and a required field left on "None" gives `.required`
  - multiselect: ids in list order; ticking and unticking; a new wording goes to `new_choices`, but only when data-model.md `FieldOffer.takesNewChoices`; a switched-off held item (data-model.md `OfferedItem.isActive`) can be unticked but not ticked again (spec FR-016)
  - unchanged fields are never in `changes()`
- [X] T023 [P] [US1] Extend `MonicaTests/ContactPage/SectionEditViewModelTests.swift` with an event for each control (`setNumber`, `setDuration`, `setYesNo`, `pick`, `toggle`, `addChoice`, `removeNewChoice`) and a save sending the expected body to the fake

### Implementation

- [X] T024 [US1] Implement the `.number`, `.duration`, `.yesNo`, `.choice` and `.choices` cases (make, isChanged, changes, check) in `Monica/Data/ContactPage/SectionDraft.swift`, per data-model.md `FieldDraft` and "Validation rules"
- [X] T025 [US1] Add their events to `Monica/ContactPage/SectionEdit/SectionEditViewModel.swift`
- [X] T026 [US1] Draw their controls in `Monica/ContactPage/SectionEdit/FieldEditorView.swift`, per research.md R4:
  - textarea: vertical `TextField`
  - number: decimal pad, bounds in the footer
  - duration: hours and minutes, stacking at accessibility sizes
  - yes/no: segmented, with "Not set" when not required
  - select: `Picker .menu`, with "None" when not required
  - radio: `Picker .inline`
  - multiselect: checkmark rows with the `.isSelected` trait, "No longer offered" for a switched-off item, and "Add a choice" with an Add button
- [X] T027 [US1] Add the US1 strings (Yes, No, Not set, None, Hours, Minutes, "Add a choice", "No longer offered", and the validation lines) in English and French to `Monica/Resources/Localizable.xcstrings`
- [X] T028 [US1] Add US1 previews (every simple type filled, empty with "Required", problems after a refusal, offline, stale, read-only reasons), light, dark and at `accessibility3`, in `Monica/ContactPage/SectionEdit/SectionEditScreen+Previews.swift`

**Checkpoint**: US1 works independently (quickstart.md steps 1–4, 7–10).

---

## Phase 4: User Story 2 - Ways to reach the contact and dates, with reminders (Priority: P1)

**Goal**: labelled email, phone and address; url; country; date and recurring date with "I do not know the year"; the reminder under a date.

**Independent Test**: spec.md US2. Change a phone's label to Work, fix an address's postal code, set a birthday to 19 April without the year with a yearly reminder at 08:30: the page and the reminders show it.

### Tests first

- [X] T029 [P] [US2] Extend `MonicaTests/Data/ContactPage/SectionDraftTests.swift`:
  - url, email and phone without a label list as `.text`
  - with data-model.md `FieldOffer.items` as `.labelled`: changing the label sends `labels`; picking the item with data-model.md `OfferedItem.takesWording` sends `label_wordings`, cleared (null) when another label is picked
  - address: parts from `input.value`; any change sends the whole object; country code or `""`; `country_name` only when not empty
  - date: `Day` from `YYYY-MM-DD`; clearing sends `.null`
  - recurring date with data-model.md `FieldOffer.yearMayBeUnknown`: year unknown sends `year_is_unknown: true` and a placeholder year; a plain date never offers it
  - `month_is_unknown` is sent back unchanged
  - reminder from data-model.md `TemplateField.reminderInput`: unchanged means not sent; turned on means the object; turned off means null; only when data-model.md `FieldOffer.takesReminder`; `.reminderNeedsADate` on an empty date
  - changing only the reminder sends `reminders` without `fields` for that date
- [X] T030 [P] [US2] Extend `MonicaTests/ContactPage/SectionEditViewModelTests.swift`:
  - label, wording, address part, date, year-unknown and reminder events
  - countries asked once, the first time the list opens; a failure shows `.offline` in the list and keeps the draft
  - search filters by name; favourites first

### Implementation

- [X] T031 [US2] Implement the `.labelled`, `.address` and `.date` cases (with `AddressDraft`, `DateDraft` and `ReminderDraft`) in `Monica/Data/ContactPage/SectionDraft.swift`, and their `changes()` entries in `Monica/Data/ContactPage/SectionChanges.swift`
- [X] T032 [US2] Add their events and the country list loading to `Monica/ContactPage/SectionEdit/SectionEditViewModel.swift` and `SectionEditUiState.swift`
- [X] T033 [P] [US2] Draw the controls in `Monica/ContactPage/SectionEdit/FieldEditorView.swift`, per research.md R4:
  - url, email and phone keyboards and content types
  - label menu, plus the wording field when its label takes one
- [X] T034 [P] [US2] Create `Monica/ContactPage/SectionEdit/AddressFieldEditor.swift`, with the parts and their content types and a "Country" row, and `Monica/ContactPage/SectionEdit/CountryListView.swift`, a searchable list with "Favourites" and "All countries" pushed in the sheet's stack
- [X] T035 [P] [US2] Create `Monica/ContactPage/SectionEdit/DateFieldEditor.swift`:
  - `DatePicker .compact` and clear, "Add a date" when unset
  - "I do not know the year" with month and day menus
  - "Remind me about this date" with Repeats, interval `Stepper`, At (`.hourAndMinute`) and "It will say"
  - the web's line when a reminder is turned off
- [X] T036 [US2] Add the US2 strings (label, Country, Favourites, All countries, "Add a date", "I do not know the year", "Remind me about this date", Repeats, Once, Every week, Every month, Every year, At, "It will say", "Saving now removes this reminder. The date itself stays exactly where it is.", address parts) in English and French to `Monica/Resources/Localizable.xcstrings`
- [X] T037 [US2] Add US2 previews (contact ways, address, date with a reminder, recurring date without a year) in `Monica/ContactPage/SectionEdit/SectionEditScreen+Previews.swift`

**Checkpoint**: PR 1 is complete once the Polish phase passes (quickstart.md steps 1–10).

---

## Phase 5: User Story 3 - Edit repeating rows (Priority: P2)

**Goal**: add, remove and edit the rows of a repeater within its limits.

**Independent Test**: spec.md US3. Two phone rows: add one, remove the first, change the second, then save. The page shows the remaining rows in order.

### Tests first

- [X] T038 [P] [US3] Extend `MonicaTests/Data/ContactPage/SectionDraftTests.swift`:
  - `.rows` from `rows`, each child by its own case
  - a new row built from data-model.md `FieldOffer.rowFields` even with no row before
  - any change sends the whole field, rows in order with `id` (none for a new row), `values`, `labels`, `label_wordings` and `unknown_year` (contracts/monica-api.md §2)
  - a removed row is left out
  - `.tooManyRows`/`.tooFewRows` from data-model.md `FieldOffer.rowsMin`/`FieldOffer.rowsMax`
  - a required repeater with no row gives `.required`
  - a child's problem is keyed by `FieldPath(fieldID:row:childID:)`
- [X] T039 [P] [US3] Extend `MonicaTests/ContactPage/SectionEditViewModelTests.swift`:
  - `addRow`, `removeRow` and edits inside a row
  - a 422 on `fields.150.1.values.151` lands on that child
  - "Add another" is unavailable at the maximum
  - removing a row announces it (the state carries the announcement)

### Implementation

- [X] T040 [US3] Implement `.rows` and `RowDraft` in `Monica/Data/ContactPage/SectionDraft.swift`, and the rows' encoding in `Monica/Data/ContactPage/SectionChanges.swift`
- [X] T041 [US3] Add `addRow`, `removeRow`, and row-scoped versions of every event (by `FieldPath`) to `Monica/ContactPage/SectionEdit/SectionEditViewModel.swift`
- [X] T042 [US3] Create `Monica/ContactPage/SectionEdit/RepeaterFieldEditor.swift`: one `Section` per row titled ":label n", with a visible "Remove" button, children through `FieldEditorView`, then "Add another" or "This is as many as this field takes." (contracts/ui.md)
- [X] T043 [US3] Add the US3 strings (":label :number", "Add another", "Remove", "This is as many as this field takes.", "This one goes when you save the section.", ":label :number removed") in English and French, and add US3 previews (two rows, at the maximum, a child with a problem)

**Checkpoint**: US3 works independently (quickstart.md step 11).

---

## Phase 6: User Story 4 - Link a person or a record, attach a file or a photo (Priority: P3)

**Goal**: relation through a search of the vault; file and image replaced or removed, sent as multipart.

**Independent Test**: spec.md US4. Set "Partner" to Monica Geller, replace a photo from the library, remove a PDF and save. The page shows the result.

### Tests first

- [X] T044 [P] [US4] Write `MonicaTests/Data/MultipartTests.swift`:
  - `MultipartBody` writes each text part and each file part (filename and content type) with the boundary and CRLFs, and ends with the closing boundary
  - `SectionChanges.formParts()` flattens per contracts/monica-api.md §2: `_method=PUT`, bracketed keys, booleans `1`/`0`, null as `""`, `fields[130][]` per id, an empty multiselect as `""`, rows `fields[150][0][values][151]`, a removed file as `""`, and the picked file under its key
- [X] T045 [P] [US4] Write `MonicaTests/Data/Search/SearchRepositoryRecordsTests.swift`:
  - `records(vaultID:query:group:)` asks `group=people`, `group=entity-type-{id}`, or no group keeping only `entity-type-*` groups
  - decodes into `LinkedRecord`
  - keeps nothing
- [X] T046 [P] [US4] Extend `MonicaTests/Data/ContactPage/ContactPageRepositorySectionTests.swift`: changes holding a file go as a multipart `POST` with `_method=PUT` (the fake records the parts); without a file they go as a JSON `PUT`; a 401 renews and retries the upload once
- [X] T047 [P] [US4] Extend `MonicaTests/Data/ContactPage/SectionDraftTests.swift`:
  - relation: baseline from `input.value` and `record`; a pick sends the id; remove sends `.null`; target from data-model.md `FieldOffer.relation`
  - file: keep (not sent), pick (in `files`), remove (`.null`, then `""` in the form)
  - `.fileTooLarge` from data-model.md `FieldOffer.maxFileSize`
  - `.fileKindRefused` from data-model.md `FieldOffer.acceptedMimeTypes` (`image/*` matches `image/heic`)
  - no Replace when data-model.md `FieldOffer.uploadsAvailable` is false
- [X] T048 [P] [US4] Write `MonicaTests/ContactPage/SectionEditViewModelRelationTests.swift` and `SectionEditViewModelFilesTests.swift`:
  - search as the person types (debounced, with a test clock or by calling the search directly), results, empty, offline, pick
  - pick a file with its size and kind checked at once, replace, remove, save with a file

### Implementation

- [X] T049 [US4] Create `Monica/Data/Multipart.swift` (`MultipartPart`, `MultipartBody`). Add `send(method:url:multipart:token:)` to `Monica/Auth/MonicaClient.swift`, and `authorizedUpload(_:_:)` to `Monica/Auth/SessionManager.swift` with the same renewal and 401 retry as `authorized`
- [X] T050 [US4] Add `formParts()` to `Monica/Data/ContactPage/SectionChanges.swift`, and make `saveSection` in `Monica/Data/ContactPage/ContactPageRepository.swift` choose multipart when `files` is not empty or a file is removed alongside a picked one (research.md R8)
- [X] T051 [US4] Add `records(vaultID:query:group:)` and `LinkedRecord` to `Monica/Data/Search/SearchRepository.swift` and `Monica/Data/Search/Search.swift`. Make the fake's search in `Monica/Debug/FakeMonica+Search.swift` honour `group=entity-type-{id}`
- [X] T052 [US4] Implement the `.relation` and `.file` cases (with `FileDraft` and `PickedFile`) in `Monica/Data/ContactPage/SectionDraft.swift`
- [X] T053 [US4] Add the relation search state and events, and the file events (`pickedFile(name:mimeType:data:)`, `removeFile`), to `Monica/ContactPage/SectionEdit/SectionEditViewModel.swift`
- [X] T054 [P] [US4] Create `Monica/ContactPage/SectionEdit/RecordSearchView.swift`: a searchable list pushed in the sheet, titled "Choose a contact" or "Choose :kind", with a prompt, the results drawn like the page's relation rows, empty and offline states
- [X] T055 [P] [US4] Create `Monica/ContactPage/SectionEdit/FileFieldEditor.swift`:
  - the page's file tile or thumbnail
  - "Replace" via `.fileImporter`, with the accepted `UTType`s from the mime types, reading the bytes through a security-scoped URL; or via `PhotosPicker` for an image, loading `Data` with `loadTransferable`
  - "Remove"
  - the uploads-unavailable line
  - a picked file's name and size
- [X] T056 [US4] Add the US4 strings ("Change", "Remove", "Choose a contact", "Choose :kind", "Search", "No results", "Replace", "Uploads are unavailable on this account for now.", the file size and kind lines, and the file problems) in English and French, and add US4 previews (relation, file, image, uploads off)

**Checkpoint**: PR 2 is complete once the Polish phase passes (quickstart.md steps 11–15).

---

## Phase 7: Polish & Cross-Cutting (every pull request)

- [X] T057 Run the `accessibility-reviewer` agent on the changed screens and fix its findings in `Monica/ContactPage/SectionEdit/` and `Monica/ContactPage/TemplatePageView.swift`
- [X] T058 Check by hand on the simulator against a local Monica after monicahq/monica#8160, following quickstart.md for this PR's steps: VoiceOver, the largest accessibility text size, dark mode, the Accessibility Inspector audit, French. Note how VoiceOver was checked for the pull request
- [X] T059 Run the `feature-documentator` skill to add the feature to `docs/FEATURES.md`
- [X] T060 Run the definition of done: `xcodegen generate && swiftformat . && swiftlint --strict`, the unit tests and `scripts/check-coverage.sh` (at least 80%), and confirm `MonicaTests/LocalizationParityTests.swift` passes for the new keys
- [X] T061 Take screenshots with the `take-screenshot` skill (the pencil, the sheet, a refusal, offline), then commit and open the pull request with the `commits` and `pull-requests` skills

---

## Dependencies & Execution Order

- **Setup (Phase 1)** → **Foundational (Phase 2)** blocks every story.
- **US1 (Phase 3)** and **US2 (Phase 4)** depend only on the foundation and can run in parallel. Both edit `SectionDraft.swift`, `SectionEditViewModel.swift` and `FieldEditorView.swift`, so merge them in turn.
- **US3 (Phase 5)** needs the cases of US1 and US2 for its children. A row of text works with the foundation alone.
- **US4 (Phase 6)** depends on the foundation. Its multipart (T049–T050) is independent of US3.
- **Polish (Phase 7)** closes each pull request.
- Inside each phase, tests come first and must fail before the implementation; then the model (draft), the view model, the views, strings and previews.

## Parallel Opportunities

- Foundation tests T003–T009 run in parallel (separate files).
- US1 T022 ∥ T023; US2 T029 ∥ T030, then T033 ∥ T034 ∥ T035 (separate view files).
- US4 T044 ∥ T045 ∥ T046 ∥ T047 ∥ T048, then T054 ∥ T055.

```text
# Example: the foundation's tests together
T003 JSONValueTests · T004 decoding · T005 SectionDraftTests · T006 SectionChangesTests
T007 repository · T008 SectionEditViewModelTests · T009 ContactViewModelSectionTests
```

## Implementation Strategy

- **MVP**: Phases 1–3 (foundation + US1). Any section of text, numbers and choices edits and saves, and
  the other types show read only with "Edit this field on the web for now."
- **PR 1**: add US2 (contact ways, address, dates, reminders), then Polish.
- **PR 2**: US3 and US4 (repeaters, relations, files and multipart), then Polish.
- Each story's types move from read only to editable without touching the others, so every increment ships
  safely.
