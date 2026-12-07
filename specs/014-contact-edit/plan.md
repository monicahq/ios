# Implementation Plan: Edit and Delete a Contact

**Branch**: `2026-12-07-contact-edit` | **Date**: 2026-12-07 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/014-contact-edit/spec.md`

## Summary

Make the Edit button of a contact's page open an "Edit contact" sheet that does everything the web's edit
page does: change the name (parts, nickname, name before marriage, and the ways of writing it), choose or
remove the photo, change the template after a preview, make the contact partial, and delete the contact.
The sheet reads the contact from the page's `.contact` part, extended with the name parts, the ways of
writing and the template version, so it opens at once and offline. Each section writes on its own through
new `ContactPageRepository` methods; a confirmed answer replaces the `.contact` part, as the favourite
star does. Deletion erases the contact's copies and closes the page. One new client ability: a multipart
upload for the photo. Delivered in three pull requests (research R10).

## Technical Context

**Language/Version**: Swift 6 (language mode 6, warnings as errors)

**Primary Dependencies**: SwiftUI, Observation, PhotosUI (`PhotosPicker`), UIKit's
`UIImagePickerController` for the camera, ImageIO/UIKit for re-encoding; no new package

**Storage**: the offline copy (SwiftData `CachedContactPart` JSON, `CachedContact`, dashboard sections);
no schema change

**Testing**: Swift Testing in `MonicaTests` with `FakeMonica` and `Harness`; no UI tests

**Target Platform**: iOS 18+, iPhone; instance Monica ≥ v6.0.0-preview.2

**Project Type**: mobile app (XcodeGen project `Monica`)

**Performance Goals**: the sheet opens without waiting for the network; photo re-encoding off the main
actor

**Constraints**: server is the source of truth (writes only after its answer), readable offline, WCAG 2.2
AA, English and French strings from the web

**Scale/Scope**: 1 new screen (sheet + 3 sub-sheets: way of writing, template preview inside the screen,
camera), ~9 repository methods, 1 client ability (multipart), ~60 strings

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Status |
|-----------|-------|--------|
| Product context | Same screen, sections, order and words as the web's Edit contact; only existing public API endpoints; no workaround for a missing endpoint (uploads-off read from the 404 the API gives, R4) | Pass |
| I. Simplicity | Methods on the existing `ContactPageRepository`; one view model for the sheet; no new package or target; the multipart helper exists because a photo needs it | Pass |
| II. Apple practices | `@Observable @MainActor ContactEditViewModel` with one `state`; stateless `ContactEditScreen`; `PhotosPicker`; Swift concurrency; no `!` | Pass |
| III. Unit tested | Repository tests per endpoint against the fake (success, 404, 422, offline); view model tests for every state and event; `NameDraft.changes`, template filtering, representation checks, image fitting as pure tested functions | Pass |
| IV. No UI tests | All decisions in the view model / pure functions; previews of each state | Pass |
| V. Native | SwiftUI, PhotosUI, UIKit camera | Pass |
| VI. Multilingual | Web wording in English and French, String Catalog; plurals for counts in the preview | Pass |
| VII. Accessible | Labelled fields, errors announced and focused, alerts for confirmations, disabled actions with reasons, ≥ 44 pt, Dynamic Type; `accessibility-reviewer` per PR | Pass |
| VIII. Offline | Sheet opens from the copy; writes need the instance and keep input on failure; copies updated only from confirmed answers; deleted contact erased from every copy | Pass |

Post-design re-check: unchanged. Note under Product context: the rules for showing Delete and Make
partial unavailable (me, archived) mirror the instance's policy for display only; the instance still
decides and its refusal is shown (R7).

## Project Structure

### Documentation (this feature)

```text
specs/014-contact-edit/
├── plan.md
├── research.md          # R1–R10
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
├── MonicaClient.swift            # + sendMultipart
└── SessionManager.swift          # + authorizedUpload (renewal, 401 retry)
Monica/Data/
├── ApiError.swift                # + Response.succeeded() for 204
├── ContactPage/
│   ContactPage.swift             # ContactSummary + name parts, NameRepresentation, structureVersionID
│   ContactPageResource.swift     # decode the new attributes (optional)
│   ContactPageRepository.swift   # saveName, saveNameRepresentations, uploadPhoto, removePhoto,
│                                 # templateChoices, previewTemplate, changeTemplate, makePartial, delete
│   ContactEdit.swift (new)       # NameDraft, TemplateChoice, TemplateChangePreview + their resources
├── Contacts/
│   ContactRepository.swift       # + forget(contactID:vaultID:) for one People row
│   AvatarRepository.swift        # + forget(_ address:)
└── Images/PhotoFitting.swift (new)   # re-encode to JPEG under 5 MB (pure, tested)
Monica/ContactPage/
├── ContactHeaderView.swift       # Edit button active, onEdit
├── ContactScreen.swift           # presents the sheet; reloads after a change; onDeleted
├── ContactEdit/ (new)
│   ContactEditUiState.swift, ContactEditViewModel.swift, ContactEditScreen.swift,
│   ContactEditScreen+Previews.swift, NameRepresentationEditor.swift, TemplateSectionView.swift,
│   PhotoSectionView.swift, CameraPicker.swift
Monica/Vaults/VaultsScreen.swift  # pops every page of a deleted contact
Monica/People, Search, Vaults     # loadAvatars asks again for every shown face (R5)
Monica/Debug/FakeMonica+ContactEdit.swift (new)   # the write routes of the fake
Monica/Debug/DemoSeed…            # new contact keys
Monica/Resources/Localizable.xcstrings
project.yml                       # NSCameraUsageDescription (English, French in InfoPlist strings)

MonicaTests/
├── Data/ContactPage/ContactPageRepositoryEditTests.swift
├── Data/Images/PhotoFittingTests.swift
├── ContactPage/ContactEditViewModelTests.swift (+ Name, Photo, Template, Partial, Delete files)
├── ContactPage/NameDraftTests.swift, NameRepresentationRulesTests.swift
└── Vaults/VaultDestinationTests.swift  # removing a deleted contact's pages from the path
```

**Structure Decision**: single app target; the edit screen lives under `Monica/ContactPage/ContactEdit/`
next to the page it edits; its data stays in `ContactPageRepository`, the single source of the contact.

## Complexity Tracking

| Addition | Why Needed | Simpler Alternative Rejected Because |
|----------|------------|-------------------------------------|
| Multipart upload in `MonicaClient` | The API takes the photo only as multipart form data | No JSON alternative exists on the API |
| Camera wrapper (`UIImagePickerController`) | SwiftUI has no camera picker | `PhotosPicker` covers only the library |
