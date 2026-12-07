# Implementation Plan: Edit a Section of a Contact's Page

**Branch**: `2026-12-07-contact-section-edit` | **Date**: 2026-12-07 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/016-contact-section-edit/spec.md`

## Summary

Put a pencil beside each editable section title of a contact's template page tabs. It opens a sheet with a
grouped form: one system control per field, filled from the pages part the page already holds. Since
monicahq/monica#8160, that part gives each field's `input`, `offer` and `reminder_input`. A pure
`SectionDraft` tracks the stored and typed values, checks what it can, and builds a `SectionChanges` of
only what changed. `ContactPageRepository.saveSection` sends it to `PUT …/sections/{section}`, as JSON, or
as multipart when a file is picked. The page then reloads its pages and reminders parts from the instance.
No Monica change is needed. Delivered in two pull requests (research R15).

## Technical Context

**Language/Version**: Swift 6 (language mode 6, warnings as errors)

**Primary Dependencies**: SwiftUI (`Form`, `Picker`, `DatePicker`, `.fileImporter`), PhotosUI
(`PhotosPicker`), UniformTypeIdentifiers; no new package

**Storage**: the offline copy (`CachedContactPart` JSON). `TemplateField` gains optional properties, so
there is no schema change and old copies still decode

**Testing**: Swift Testing in `MonicaTests` with `FakeMonica` and `Harness`; no UI tests

**Target Platform**: iOS 18+, iPhone; instance Monica `main` after monicahq/monica#8160 (older instances:
research R11)

**Project Type**: mobile app (XcodeGen project `Monica`)

**Performance Goals**: the sheet opens without a request; one request to save, two to refresh

**Constraints**: the server is the source of truth (the page changes only from the instance's answers),
readable offline, WCAG 2.2 AA, English and French strings from the web

**Scale/Scope**: 1 sheet with 2 pushed lists (country, record), 18 field kinds, 1 repository write, 2
reads (countries, record search), 1 client ability (multipart), about 45 strings

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Status |
|-----------|-------|--------|
| Product context | The web's section edit (Edit, Save this section, its inputs and wording); only public endpoints, all present since monica#8160; nothing read from template settings | Pass |
| I. Simplicity | One view model; one draft type with one enum case per input kind; methods on the existing `ContactPageRepository` and `SearchRepository` (no country repository); multipart added because the API takes files only that way | Pass |
| II. Apple practices | `@Observable @MainActor SectionEditViewModel` with one `state`; stateless `SectionEditScreen`; system form controls and pickers; Swift concurrency; no `!` | Pass |
| III. Unit tested | Pure `SectionDraft` (make, changes, check), `FieldPath.from(errorKey:)`, `SectionChanges.json/formParts`, `MultipartBody`; repository tests against the fake (200, 422, 404, offline, multipart); view model tests for every transition | Pass |
| IV. No UI tests | All decisions in the draft and the view model; previews of every state | Pass |
| V. Native | SwiftUI, PhotosUI, `.fileImporter` | Pass |
| VI. Multilingual | Web wording and its French (research R14), String Catalog, the rest translated | Pass |
| VII. Accessible | System controls; labels, "required" and problems in words; focus on the first problem; visible Remove buttons; 44 pt pencil; Dynamic Type; `accessibility-reviewer` per PR | Pass |
| VIII. Offline | The sheet opens from the copy with the stale line; writes need the instance and keep input on failure; the copy changes only from the instance's answers; countries and searches use the named exceptions (writes, server searches) | Pass |

Post-design re-check: unchanged. Note under VIII: iOS keeps spec 014's offline behaviour (sheet opens,
save fails gracefully). Android makes pencils inactive instead (research R10); both lose nothing.

## Project Structure

### Documentation (this feature)

```text
specs/016-contact-section-edit/
├── plan.md
├── research.md          # R1–R15
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── monica-api.md
│   └── ui.md
└── tasks.md             # /speckit-tasks
```

### Source Code (repository root)

```text
Monica/Auth/
├── MonicaClient.swift              # + send(method:url:multipart:token:)            (PR 2)
└── SessionManager.swift            # + authorizedUpload (renewal, 401 retry)        (PR 2)
Monica/Data/
├── JSONValue.swift (new)           # Codable JSON value for input.value and the body
├── Multipart.swift (new)           # MultipartPart, MultipartBody (pure)            (PR 2)
├── ContactPage/
│   ContactPage.swift               # TemplateField + isRequired, input, offer, reminderInput;
│                                   # FieldInput, FieldOffer, OfferedItem, RelationTarget, ReminderInput;
│                                   # TemplateSection.isEditable
│   TemplateFieldResource.swift     # decode the new keys (optional)
│   SectionBlocks.swift             # first card carries sectionID + isEditable
│   SectionDraft.swift (new)        # SectionDraft, DraftItem, FieldDraft, FieldPath, make/changes/check
│   SectionChanges.swift (new)      # SectionChanges, json(), formParts(), FieldProblem
│   ContactPageRepository.swift     # + saveSection(_:sectionID:…), countries()
└── Search/SearchRepository.swift   # + records(vaultID:query:group:)                (PR 2)
Monica/ContactPage/
├── TemplatePageView.swift          # pencil beside editable section titles, onEditSection
├── ContactScreen.swift             # presents the section sheet; sectionSaved reloads parts
├── ContactViewModel.swift          # makeSectionEditor(_:), sectionSaved(_:)
└── SectionEdit/ (new)
    SectionEditUiState.swift, SectionEditViewModel.swift, SectionEditScreen.swift,
    SectionEditScreen+Previews.swift, FieldEditorView.swift (one control per FieldDraft case),
    DateFieldEditor.swift, AddressFieldEditor.swift, CountryListView.swift,
    RepeaterFieldEditor.swift (PR 2), RecordSearchView.swift (PR 2), FileFieldEditor.swift (PR 2)
Monica/Debug/
├── FakeMonica+SectionEdit.swift (new)  # PUT/POST sections, countries, search groups
└── FakeMonica+ContactPage.swift        # sample fields gain input, offer, reminder_input
Monica/Resources/Localizable.xcstrings

MonicaTests/
├── Data/JSONValueTests.swift, Data/MultipartTests.swift
├── Data/ContactPage/ContactPageDecodingTests.swift      # offer, reminder_input, old copy
├── Data/ContactPage/SectionDraftTests.swift             # make by type, changes, check
├── Data/ContactPage/SectionChangesTests.swift           # json, formParts, FieldPath.from(errorKey:)
├── Data/ContactPage/ContactPageRepositorySectionTests.swift
├── Data/Search/SearchRepositoryRecordsTests.swift
├── ContactPage/SectionEditViewModelTests.swift (+ …RowsTests, …FilesTests, …RelationTests)
└── ContactPage/ContactViewModelSectionTests.swift       # makeSectionEditor, sectionSaved reloads
```

**Structure Decision**: single app target. The editor lives under `Monica/ContactPage/SectionEdit/`, next
to the page it edits. Its data stays in `ContactPageRepository`, the single source of the contact. The
draft logic sits in `Monica/Data/ContactPage/` as pure values, so the coverage gate counts it.

## Complexity Tracking

| Addition | Why Needed | Simpler Alternative Rejected Because |
|----------|------------|-------------------------------------|
| `JSONValue` enum | `input.value` and the save body change shape by field type (string, number, bool, ids, address object, rows) | `Any` dictionaries are neither `Codable` for the offline copy nor `Sendable` |
| Multipart upload in `MonicaClient` | The API takes files only as multipart on `POST` with `_method=PUT` | No JSON alternative exists; spec 014's photo will reuse it |
| `FieldDraft` with one case per input kind | 18 field types share 12 kinds of input, each with its own baseline and comparison | One untyped value per field would move the type rules into the views, untestable without UI tests |
