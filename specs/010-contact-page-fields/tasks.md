---
description: "Task list for Every field type on a contact's template pages"
---

# Tasks: Every field type on a contact's template pages

**Input**: Design documents from `specs/010-contact-page-fields/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/monica-api.md, contracts/ui.md

**Tests**: Required. Constitution Principle III: every view model, repository and non-UI type is unit
tested in the same change (Swift Testing, fakes, no real delays). Principle IV: no UI tests. Test tasks
come before the code they cover and must fail first.

**Organization**: by user story of spec.md: US1 P1, US2 P1, US3 P2, US4 P2, US5 P2, US6 P3, US7 P3.
US2's labels need a Monica pull request (research R2), done in `../monica` on its own dated branch.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: the user story it serves (US1 to US7)

---

## Phase 1: Setup

**Purpose**: strings and the fake instance every phase uses

- [X] T001 Add the keys of research.md R10 to `Monica/Resources/Localizable.xcstrings` in English and French (web English and `../monica/lang/fr_FR.json` where the web has the text): file kinds (PDF, Word, Excel, PowerPoint, Image, Text, Archive, File), "%1$@ · %2$@", "%1$lld of %2$lld", "Close", "Not available offline", "This file is not available", "Opening %@", link hints ("Calls", "Writes an email", "Opens the website", "Gets directions"), "Opens the photo", "Opens the file", "Contact", "Add Details", "Reminder: %@"; every key in both languages
- [X] T002 [P] Extend the pages answer of `Monica/Debug/FakeMonica+ContactPage.swift` with the design's Chandler sample (quickstart.md prerequisites): every type with the #8129 keys of contracts/monica-api.md §1 (`stores_value`, `help_text`, `choices`, `address_lines`, `reminder`, `record`, `file` with `mime_type`, `size`, `content`), a hidden sensitive field (top level and in a row), a page "Work" with no section; add the route `GET …/contacts/{c}/files/{f}/content` answering bytes with a `Content-Type` (a small PNG and a PDF) and 404 for an unknown file

**Checkpoint**: the project builds; the fake instance answers every type

---

## Phase 2: Foundational (field model, decoding, display skeleton)

**Purpose**: every new key is decoded and kept; the page draws through `display` and `blocks` with 009's
look, so each story only adds its case

### Tests

- [X] T003 [P] Decoding tests in `MonicaTests/Data/ContactPage/ContactPageDecodingTests.swift`: each new key of data-model.md `TemplateField` (`storesValue`, `helpText`, `choices`, `addressLines`, `reminder`, `record` → `RelatedRecord.*`, `file` → `TemplateFile.*`, `valueLabel`, `unlabelledValue`) read at the top level and in rows; `is_hidden` clears them all; an answer without them (009 JSON) still decodes with nil details; `record.type` unknown kept as `RecordKind.other`; a 009-era kept `ContactPages` JSON (with `fileName`) decodes (research R9)
- [X] T004 [P] Tests in `MonicaTests/Data/ContactPage/ContactPagesTests.swift`: move 009's `shown`/`link` tests to `display`; `display` is `.hidden` for hidden, `.notRecorded` when nothing is held, `.text` for text/number/select/radio/duration/boolean/textarea and an unknown type, `.layout` for divider/heading/help, the fallback `.text(value)` for every typed case when its detail is missing; `isFilled` false for layout; `TemplatePage.count` ignores layout elements

### Implementation

- [X] T005 Extend `TemplateField` in `Monica/Data/ContactPage/ContactPage.swift` per data-model.md `TemplateField` (new optionals, `fileName` replaced by `file`) and add `RelatedRecord`, `RecordKind` and `TemplateFile` per data-model.md `RelatedRecord.*` and `TemplateFile.*`
- [X] T006 Decode the new keys in `TemplateFieldResource` (`Monica/Data/ContactPage/TemplateFieldResource.swift`) (contracts/monica-api.md §1), clearing every detail when hidden; `file.content` read as a `URL`, `file.size` as `Int` (T003 passes)
- [X] T007 Replace `Shown` and `link` with `FieldDisplay` and `TemplateField.display` (data-model.md `FieldDisplay`; research.md R4) in `Monica/Data/ContactPage/ContactPages+Derived.swift`, with only `hidden`, `notRecorded`, `text`, `layout`, `rows`, and the 009 link case for now; update `isFilled`, `count` and `reachableBy` (T004 passes)
- [X] T008 Move `FieldView` out of `Monica/ContactPage/TemplatePageView.swift` into `Monica/ContactPage/FieldView.swift`, switching on `field.display`; layout fields are skipped for now; the page looks as in 009

**Checkpoint**: tests green; the page renders as before from the new model

---

## Phase 3: User Story 1 - Read every simple field as the design draws it (P1) 🎯 MVP

**Goal**: plain values, textarea, booleans, "Not recorded", multiselect pills, the reminder bell

**Independent Test**: Chandler's "General" page in the fake instance: each simple type as in the design;
the birthday has the bell; "Organ donor" reads "Not recorded"

### Tests

- [X] T009 [P] [US1] In `MonicaTests/Data/ContactPage/ContactPagesTests.swift`: `display` gives `.text(value, reminder: phrase)` for a date and a recurring date with `reminder`, nil reminder otherwise and in rows; `.choices(labels)` in order for a multiselect with `choices`, `.text(value)` without

### Implementation

- [X] T010 [US1] Add `.choices` and the `reminder` of `.text` to `TemplateField.display` in `Monica/Data/ContactPage/ContactPages+Derived.swift` (data-model.md `TemplateField.choices`, `TemplateField.reminder`)
- [X] T011 [P] [US1] Add `FlowLayout` (in `Monica/ContactPage/FieldView.swift`): a SwiftUI `Layout` placing pills left to right and wrapping, spacing 6, never truncating
- [X] T012 [US1] Draw the simple cases in `Monica/ContactPage/FieldView.swift` per contracts/ui.md "Layout": body text on all lines; "Not recorded" in `GroupedMuted`; the orange bell (`bell.fill`, contrast 3:1 measured) after a date with a reminder, the row read "label, value, Reminder: phrase"; pills in `FlowLayout` read as one element "label, choice, choice…"
- [X] T013 [US1] Previews of every simple type (light, dark, French, accessibility size) in `Monica/ContactPage/ContactScreen+Previews.swift`

**Checkpoint**: US1 complete and testable alone

---

## Phase 4: User Story 2 - Reach the contact from a phone, email, web address or address (P1)

**Goal**: own labels in lower case, bare values, tappable links and addresses to Maps

**Independent Test**: two labelled phones, an email, a website without scheme and an address: row labels
"mobile", "work"; each tap opens the right app; the address opens Maps

### Monica first (research.md R2)

- [X] T014 [US2] In `../monica` on a new dated branch: add `value_label` and `unlabelled_value` to `app/Http/Resources/ContactPagesResource.php` per contracts/monica-api.md §3 (phone, email, address, top level and rows, null when hidden or another type), with tests in `tests/Feature/Controllers/Api/ContactPagesControllerTest.php`, the docs in `resources/docs/api/06-contacts.php` and a changelog entry in `resources/docs/api-changelog/`; open its pull request following that repository's rules; update the key names in `specs/010-contact-page-fields/contracts/monica-api.md` and `data-model.md` if they changed

### Tests

- [X] T015 [P] [US2] In `MonicaTests/Data/ContactPage/ContactPagesTests.swift`: `rowLabel(locale:)` lower-cases `valueLabel` in the locale and falls back to `label`; `display` is `.link(unlabelledValue ?? value, url, .call/.mail/.web)` for phone, email and url; `webLink` opens "chandlerbing.example.com" as https and still refuses other schemes; `.address(addressLines, mapsURL)` with the Apple Maps directions URL of the joined lines, `value` split on new lines without `addressLines`, no URL when empty; a phone with no dialable digit is `.text`

### Implementation

- [X] T016 [US2] Add `rowLabel(locale:)`, the link and address cases and the Maps URL builder to `Monica/Data/ContactPage/ContactPages+Derived.swift`; `webLink` accepts a value without scheme as https (data-model.md `TemplateField.valueLabel`, `TemplateField.unlabelledValue`, `TemplateField.addressLines`)
- [X] T017 [US2] Draw links and addresses in `Monica/ContactPage/FieldView.swift` per contracts/ui.md: `Action` colour, the whole row a target of at least 44 pt, link trait, label "rowLabel, value", hints "Calls"/"Writes an email"/"Opens the website"/"Gets directions"; open through the screen's `openURL` so an unhandled action shows 009's "no app" notice (`ContactViewModel.noAppFor`)
- [X] T018 [US2] Previews of a "Ways to connect" section with and without the R2 keys in `Monica/ContactPage/ContactScreen+Previews.swift`

**Checkpoint**: US2 complete; without the Monica change the rows fall back to 009's text

---

## Phase 5: User Story 3 - See related people and records (P2)

**Goal**: relation rows with a face or a record icon; a contact of the vault opens their page

**Independent Test**: "Partner" → Monica Geller opens her page; "Employer" → "Ad agency" shows its kind, no chevron, no action

### Tests

- [X] T019 [P] [US3] In `MonicaTests/Data/ContactPage/ContactPagesTests.swift`: `display` is `.relation(record, opensContactID: id)` for a contact not partial, nil for a partial contact, an entity and an unknown kind; `.text(value)` when `record` is missing (data-model.md `RelatedRecord.kind`, `RelatedRecord.isPartial`)

### Implementation

- [X] T020 [US3] Add the relation case to `TemplateField.display` in `Monica/Data/ContactPage/ContactPages+Derived.swift` (research.md R5)
- [X] T021 [US3] Add the relation row to `Monica/ContactPage/RelationRowView.swift` (new) per contracts/ui.md: `FaceView` with initials and colour, or a rounded square with `building.2`; name; line "Contact" or the entity type; chevron and button only when it opens, calling the page's `onOpenContact`; one element "label, name, kind", hint "Opens their page" when it opens
- [X] T022 [US3] Pass `onOpenContact` from `ContactScreen` through `TemplatePageView` to `FieldView` in `Monica/ContactPage/ContactScreen.swift` and `Monica/ContactPage/TemplatePageView.swift`; back returns to the same tab (009 navigation)

**Checkpoint**: US3 complete

---

## Phase 6: User Story 4 - See repeating fields as cards (P2)

**Goal**: each row a light box with a title and two columns of sub-fields

**Independent Test**: "Vaccines" with two rows: boxes "Flu" and "COVID-19 booster", Date/Dose/Clinic/Next dose in two columns; one column at accessibility sizes

### Tests

- [X] T023 [P] [US4] In `MonicaTests/Data/ContactPage/SectionBlocksTests.swift` (new): `FieldRow.title` is the display text of the first filled sub-field shown as text, link or choices; nil when nothing is filled; `otherFields` leaves out the title's field and layout elements; hidden sub-fields stay `.hidden` (research.md R8)

### Implementation

- [X] T024 [US4] Add `FieldRow.title` and `FieldRow.otherFields` in `Monica/Data/ContactPage/SectionBlocks.swift` (new; data-model.md "FieldRow title")
- [X] T025 [US4] Draw repeater boxes in `Monica/ContactPage/RepeaterView.swift` per contracts/ui.md: `GroupedPage` fill, radius 18; title in headline; sub-fields in a two-column grid (one column when `dynamicTypeSize.isAccessibilitySize`), relation, file and image taking the full width; each box a container read title first; replaces 009's nested rows in `FieldView`
- [X] T026 [US4] Preview of the Vaccines repeater (normal and accessibility size) in `Monica/ContactPage/ContactScreen+Previews.swift`

**Checkpoint**: US4 complete

---

## Phase 7: User Story 5 - See the template's layout: headings, dividers, help texts (P2)

**Goal**: sections drawn as blocks: titled cards, help texts, dividers in their place

**Independent Test**: "Ways to connect" followed by its help, then a divider before the next section: the help under the card, the line between

### Tests

- [X] T027 [P] [US5] In `MonicaTests/Data/ContactPage/SectionBlocksTests.swift`: `TemplateSection.blocks` per research.md R3: the first card titled with the section's title; a heading opens a new titled card; a divider and a help close the card and add their block (help text from `helpText`, else the label); an untitled empty card dropped, a titled empty one kept; a help first shows before the card; a section with no element gives no block; stable ids

### Implementation

- [X] T028 [US5] Add `SectionBlock` and `TemplateSection.blocks` to `Monica/Data/ContactPage/SectionBlocks.swift` (data-model.md `SectionBlock`)
- [X] T029 [US5] Draw a section from its blocks in `Monica/ContactPage/TemplatePageView.swift` per contracts/ui.md: card titles `.title2` bold with the header trait; help in footnote `GroupedMuted` with 16 pt padding; divider a 1 pt `HairlineStrong` line hidden from VoiceOver; the design's type tags never drawn (FR-019)

**Checkpoint**: US5 complete

---

## Phase 8: User Story 6 - See files and images (P3)

**Goal**: file tiles opened in Quick Look; thumbnails and a full-screen gallery

**Independent Test**: the PDF tile reads "PDF", the name and "PDF · 240 KB" and opens in Quick Look; three image fields in a row; the second opens "2 of 3"

### Tests

- [X] T030 [P] [US6] In `MonicaTests/Data/ContactPage/FileKindTests.swift` (new): `TemplateFile.fileExtension` (upper case, at most 4 letters, nil without one) and `kind` from `mimeType` and the extension; the kind line uses `ByteCountFormatStyle` in en and fr (data-model.md `TemplateFile.mimeType`, `TemplateFile.size`)
- [X] T031 [P] [US6] In `MonicaTests/Data/ContactPage/ContactPagesTests.swift`: `display` is `.file`, `.image`, `.avatar` with the `TemplateFile`, `.text(value)` without `file`; `TemplatePage.images` lists every image of the page in order with rows, leaving out hidden ones and those without `content`
- [X] T032 [P] [US6] In `MonicaTests/Auth/SessionManagerImageTests.swift`: `authorizedFile(at:)` sends `Accept: */*`, refuses an address outside the instance before any request, renews once on 401; `authorizedImage` keeps its behaviour
- [X] T033 [P] [US6] In `MonicaTests/Data/Offline/OfflineCopyTests.swift`: `downloads` is inside the copy's folder, nil when the copy is not open, and gone after `erase()`
- [X] T034 [P] [US6] In `MonicaTests/Data/ContactPage/ContactFileRepositoryTests.swift` (new), against `FakeMonica`: `download` writes the bytes under `downloads` with the file's name; 404 → `.notFound`; network error → `.failed`; no `content` or no copy → `.failed(.unexpectedAnswer)`; `remove` deletes the file and its folder
- [X] T035 [P] [US6] In `MonicaTests/ContactPage/ContactViewModelTests.swift` and `ContactUiStateTests.swift`: `imageAddresses` of the selected page loaded by `loadAvatars()` into `avatars`; `openImage`/`showImage`/`closeGallery` set `gallery` (data-model.md "Screen state"); `openFile` goes `.loading` → `.ready(url)`, → `.failed(.unavailable)` on 404, → `.failed(.offline)` offline; `closePreview` removes the file and clears `preview`; a session end during a download leaves `preview` nil

### Implementation

- [X] T036 [US6] Add `fileExtension` and `kind` in `Monica/Data/ContactPage/FileKind.swift` (new) and the file, image, avatar cases and `TemplatePage.images` in `Monica/Data/ContactPage/ContactPages+Derived.swift` and `SectionBlocks.swift`
- [X] T037 [US6] Add `authorizedFile(at:)` to `Monica/Auth/SessionManager.swift`, `authorizedImage` calling it with `image/*` (data-model.md "SessionManager")
- [X] T038 [US6] Add `downloads` to `Monica/Data/Offline/OfflineCopy.swift` (data-model.md "OfflineCopy") and document it in `specs/004-offline-reading/contracts/offline-copy.md`
- [X] T039 [US6] Add `Monica/Data/ContactPage/ContactFileRepository.swift` (data-model.md "ContactFileRepository"; research.md R7) and build it in `Monica/MonicaApp.swift`, passing it through `Monica/RootView.swift` to the contact page
- [X] T040 [US6] Add `gallery`, `preview`, `imageAddresses` to `Monica/ContactPage/ContactUiState.swift` and the events `openImage`, `showImage`, `closeGallery`, `openFile`, `closePreview` to `Monica/ContactPage/ContactViewModel.swift` (data-model.md "Events")
- [X] T041 [US6] Draw the file tile, image thumbnails (consecutive image fields in one row of three) and avatar in `Monica/ContactPage/FileRowView.swift`, `ImagesRowView.swift` and `FieldView.swift` per contracts/ui.md, with labels, hints and the neutral tile when an image is not loaded
- [X] T042 [US6] Add `Monica/ContactPage/ImageGalleryView.swift` per contracts/ui.md "Overlays" (close button first, caption, "n of N", paging, swipe down without animation under Reduce Motion, escape action), and in `Monica/ContactPage/ContactScreen.swift` the `fullScreenCover` for `gallery`, `quickLookPreview` for `preview.ready` (closing calls `closePreview`), and the inline notice for `preview.failed` with Try again
- [X] T043 [US6] Previews of files and images, the gallery and a failed file in `Monica/ContactPage/ContactScreen+Previews.swift`

**Checkpoint**: US6 complete

---

## Phase 9: User Story 7 - Read an empty page (P3)

**Goal**: the design's empty state for a page with no field; empty fields still listed

**Independent Test**: "Work" with no section shows "Nothing in Work yet" and a dimmed "Add Details"

### Tests

- [X] T044 [P] [US7] In `MonicaTests/ContactPage/ContactUiStateTests.swift`: a page is empty when no section gives a block; a page whose fields are all empty is not empty

### Implementation

- [X] T045 [US7] Draw the empty state in `Monica/ContactPage/TemplatePageView.swift` per contracts/ui.md: file icon in a 64 pt white rounded square, "Nothing in {page} yet", the web's line with the contact's name, "Add Details" shown disabled and announced dimmed (FR-015)

**Checkpoint**: every story complete

---

## Phase 10: Polish & Cross-Cutting

- [ ] T046 Run the `accessibility-reviewer` agent on the changed views and fix its findings; Accessibility Inspector audit and VoiceOver by hand per quickstart.md steps 1 to 12, at the largest text size, light and dark
- [X] T047 [P] Update `docs/architecture.md` (ContactFileRepository, `OfflineCopy.downloads`, field display) and `docs/FEATURES.md` with the `feature-documentator` skill
- [ ] T048 Definition of done: `xcodegen generate && swiftformat . && swiftlint --strict`, unit tests, `scripts/check-coverage.sh` at 80% or more; reinstall and relaunch the app on the simulator; screenshots with the `take-screenshot` skill for the pull request

---

## Dependencies & Execution Order

- Setup (T001–T002) → Foundational (T003–T008) → stories.
- US1 (T009–T013) first: the MVP. US2, US3, US4, US5 each depend only on Foundational; US4's row title
  uses the displays of US1 and US2 when present but falls back to `.text`.
- T014 (Monica) can run in parallel with everything; T015–T018 work without it (fallback) and are
  completed by it.
- US6 (T030–T043): T036–T039 before T040, T040 before T041–T042.
- US7 needs US5's `blocks` (T028).
- Polish after all stories.

## Parallel Examples

- Foundational: T003 and T004 together; then T005 → T006, T007 → T008.
- US6 tests: T030, T031, T032, T033, T034, T035 all at once (different files).
- Across stories once Foundational is done: T014 (Monica), T019–T022 (US3) and T023–T026 (US4).

## Implementation Strategy

1. MVP: Setup, Foundational, US1: every simple type looks as designed, the rest as in 009.
2. US2 (with the Monica pull request in parallel), then US5 and US3, then US4.
3. US6 (files and images), then US7.
4. Polish, one pull request for the app (and the separate Monica one), following the `commits` skill.
