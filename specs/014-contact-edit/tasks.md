---

description: "Tasks to edit and delete a contact"
---

# Tasks: Edit and Delete a Contact

**Input**: Design documents from `specs/014-contact-edit/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/monica-api.md, contracts/ui.md, quickstart.md

**Tests**: Required by the constitution (Principle III): repository tests against `FakeMonica`, view model
tests for every state and event, pure functions tested on their own, written before the code they cover.
No UI tests (IV).

**Organization**: by user story, in priority order. Delivery in three pull requests (research.md R10):
**PR 1** = Phases 1–4 (setup, foundation, US1, US2) + Polish; **PR 2** = Phases 5–6 (US3, US4) + Polish;
**PR 3** = Phases 7–8 (US5, US6) + Polish.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1–US6)

---

## Phase 1: Setup

- [X] T001 Run `xcodegen generate` and the unit tests on branch `2026-12-07-contact-edit` for a green start (commands in `specs/014-contact-edit/quickstart.md`)
- [X] T002 Read the web's English and French wording for every text of `contracts/ui.md` in `../monica/lang/en.json` and `../monica/lang/fr.json` (and `ContactEditViewModel.php`, `_demotion.blade.php`, `contact-name-editor/`), and list the keys to add in a scratch note for T008

---

## Phase 2: Foundational (blocks every story)

**Purpose**: the contact data the sheet reads, the write plumbing, the fake's write routes, and the empty sheet opened by Edit.

### Tests first

- [X] T003 [P] Add decoding tests to `MonicaTests/Data/ContactPage/ContactPageRepositoryTests.swift` (or a new `ContactSummaryEditFieldsTests.swift`): the contact part decodes `ContactSummary.prefix`, `.firstName`, `.middleName`, `.lastName`, `.suffix`, `.nameOrder`, `.nickname`, `.maidenName`, `.nameRepresentations`, `.structureVersionID` (data-model.md, ContactSummary); a copy written without these keys still decodes with them nil; `nameRepresentations` is nil when the instance does not send `name_representations`
- [X] T004 [P] Add tests in `MonicaTests/Data/ApiErrorTests.swift` for `Response.succeeded()`: 204 and 200 succeed, 404 → `.notFound`, 422 → `.invalid(Refusal)` with `message` and `fields`, 503 → `.failed(.unavailable)`

### Implementation

- [X] T005 Extend `ContactSummary` in `Monica/Data/ContactPage/ContactPage.swift` and its decoding in `Monica/Data/ContactPage/ContactPageResource.swift` with the fields of data-model.md (ContactSummary.prefix … ContactSummary.structureVersionID) and the `NameOrder` and `NameRepresentation` types (data-model.md, NameRepresentation), all optional when decoding (research.md R2); update previews and `ContactScreen+Previews.swift` initialisers
- [X] T006 [P] Add `Response.succeeded() throws(ApiError)` next to `decoded()` in `Monica/Data/ApiError.swift` (research.md R3)
- [X] T007 Add the new contact keys to the fake's contact JSON and to the demo seed (`Monica/Debug/FakeMonica+ContactPage.swift`, `Monica/Debug/FakeMonica+ContactSheets.swift`, `DemoSeed`), so a fresh install still opens (memory: DemoSeed schema sync)
- [X] T008 Add the String Catalog entries shared by every section to `Monica/Resources/Localizable.xcstrings`, English and French from the web: "Edit contact", subtitle "What the template does not decide about %@.", Cancel, "Discard changes?" (reuse New vault's keys if they fit), the "cannot be reached" / "Try again" notice of a section
- [X] T009 Create `Monica/ContactPage/ContactEdit/ContactEditUiState.swift` with the state of data-model.md (EditAction state: `Action`, `EditFailure`, one action at a time, `deleted`) and the availability values (data-model.md, Availability: `canDelete`, `canMakePartial`)
- [X] T010 Create `Monica/ContactPage/ContactEdit/ContactEditViewModel.swift` (`@Observable @MainActor`, takes the vault id, contact id, `ContactPageRepository`, `AvatarRepository`, initial `ContactSummary` and its `staleSince`) with `cancel() -> Bool`, `keepEditing()`, `dismissFailure()`; and `MonicaTests/ContactPage/ContactEditViewModelTests.swift` covering the initial state from a fresh and a stale contact
- [X] T011 Create the stateless `Monica/ContactPage/ContactEdit/ContactEditScreen.swift` and `ContactEditRoute` (sheet with its own Cancel, title and subtitle, stale notice, sections as cards in the order of contracts/ui.md, `.interactiveDismissDisabled` while there are unsaved changes, escape = Cancel, discard `.alert`), plus `ContactEditScreen+Previews.swift` (light, dark, largest accessibility size, offline)
- [X] T012 Make Edit active in `Monica/ContactPage/ContactHeaderView.swift` (`onEdit` closure, drop `.disabled(true)` and the comment) and present `ContactEditRoute` from `ContactRoute` in `Monica/ContactPage/ContactScreen.swift` with the page's current `ContactSummary`; while the contact part is not loaded, Edit stays disabled; when the sheet reports a changed contact, the page's state takes it (`ContactViewModel.apply(_ summary:)`, tested in `MonicaTests/ContactPage/ContactViewModelTests.swift`)

**Checkpoint**: Edit opens an empty "Edit contact" sheet with title, subtitle and Cancel, online and offline.

---

## Phase 3: User Story 1 - Change a contact's name (Priority: P1) 🎯 MVP

**Goal**: change the display name's parts, nickname and name before marriage, and save them.

**Independent Test**: quickstart.md steps 1–3.

### Tests first

- [X] T013 [P] [US1] Create `MonicaTests/ContactPage/NameDraftTests.swift`: `NameDraft(from:)` fills every field; `changes(from:)` returns only the keys that differ, an emptied field as null, nothing when unchanged; `hasChanges` (data-model.md, NameDraft)
- [X] T014 [P] [US1] Add `saveName` tests to `MonicaTests/Data/ContactPage/ContactPageRepositoryEditTests.swift`: sends `PUT …/name` with only the changed keys (data-model.md, ContactSummary.prefix, .firstName, .middleName, .lastName, .suffix, .nameOrder, .nickname, .maidenName); writes the answer to the `.contact` part; 422 → `.invalid` with per-field messages; offline → `.failed(.unreachable)`, copy untouched; 404 → `.notFound`
- [X] T015 [P] [US1] Create `MonicaTests/ContactPage/ContactEditViewModelNameTests.swift`: typing updates the draft and clears that field's error; save sends, runs once (second tap ignored), closes with the new summary; refusal keeps the draft and puts each message under its field; offline keeps the draft with the offline failure and Try again re-sends; cancel with changes asks to discard, without changes closes; session ended shows nothing

### Implementation

- [X] T016 [US1] Add `PUT …/name` to the fake in `Monica/Debug/FakeMonica+ContactEdit.swift` (new; wired from `vaultsOrUnreachable` like `favourite`): applies the sent keys (null clears), recomputes `name`, answers `{"data": contact}`; 422 for a value over the limits of data-model.md (ContactSummary.prefix 50, .firstName 255…); `failingContactRoutes` case `.name`
- [X] T017 [US1] Create `NameDraft` in `Monica/Data/ContactPage/ContactEdit.swift` (data-model.md, NameDraft)
- [X] T018 [US1] Add `saveName(_ changes:vaultID:contactID:)` to `Monica/Data/ContactPage/ContactPageRepository.swift` (body via `JSONSerialization`, answer kept as the `.contact` part, research.md R3)
- [X] T019 [US1] Add the name events to `ContactEditViewModel` (`change(_ field:to:)`, `saveName()`, field errors from `Refusal.fields`, general error from `Refusal.message`), mapping failures as research.md R9
- [X] T020 [US1] Draw the name card in `ContactEditScreen` ("Change the name": Prefix, First name, Middle name, Last name, Suffix, Reads as picker with "Not specified", Nickname with its help "What they are actually called.", Name before marriage, "Save the name" with progress); errors under their field, announced, focus on the first; strings in `Localizable.xcstrings` (English, French)

**Checkpoint**: US1 works by hand (quickstart steps 1–3).

---

## Phase 4: User Story 2 - Delete a contact (Priority: P1)

**Goal**: delete the contact after confirmation; it leaves the phone and the page closes.

**Independent Test**: quickstart.md steps 4–5.

### Tests first

- [X] T021 [P] [US2] Add `delete` tests to `MonicaTests/Data/ContactPage/ContactPageRepositoryEditTests.swift`: `DELETE …/contacts/{c}` → 204; afterwards the contact's page parts, its People row and the vault's dashboard copy are gone (offline reads find nothing); 422 for the me contact → `.invalid` with the instance's message, nothing erased; 404 → treated as deleted (copies erased); offline → nothing erased
- [X] T022 [P] [US2] Add tests to `MonicaTests/Data/Contacts/ContactRepositoryTests.swift` for `forget(contactID:vaultID:)`: removes that People row only, keeps the others and their order
- [X] T023 [P] [US2] Create `MonicaTests/ContactPage/ContactEditViewModelDeleteTests.swift`: delete asks first (no request until confirmed), confirm sends once and ends `deleted`; cancel sends nothing; refusal shows the instance's message; offline shows the offline failure; `canDelete` false for the me contact (data-model.md, Availability.canDelete)
- [X] T024 [P] [US2] Add tests to `MonicaTests/Vaults/VaultDestinationTests.swift` for `[VaultsDestination].removingContact(_:)`: every page of that contact leaves the path, the rest stays in order

### Implementation

- [X] T025 [US2] Add `DELETE vaults/{v}/contacts/{c}` to `Monica/Debug/FakeMonica+ContactEdit.swift` (removes the contact from the sheets, the People list and the dashboard; 422 for `is_me`; `failingContactRoutes` case `.delete`)
- [X] T026 [US2] Add `forget(contactID:vaultID:)` to `Monica/Data/Contacts/ContactRepository.swift` (one `CachedContact` row)
- [X] T027 [US2] Add `delete(vaultID:contactID:)` to `Monica/Data/ContactPage/ContactPageRepository.swift`: sends, then on 204 or 404 erases the page parts, the People row and the vault's dashboard copy (research.md R7); the repository receives `ContactRepository` and `DashboardRepository` through its initialiser (update `MonicaApp`, `RootView`, `Harness`)
- [X] T028 [US2] Add delete events to `ContactEditViewModel` (`askDelete()`, `confirmDelete()`, `cancelDelete()`) and the `deleted` outcome
- [X] T029 [US2] Draw the "Delete contact" card in `ContactEditScreen` (reason or "They wait 30 days in the trash of this vault, where they can be restored.", destructive "Delete the contact", disabled with the me-contact reason when `canDelete` is false) and the confirmation `.alert` ("Delete %@?", body, "Delete the contact" destructive, Cancel); strings English and French
- [X] T030 [US2] Add `removingContact(_:)` to the `[VaultsDestination]` extension in `Monica/Vaults/VaultRoute.swift`; `ContactRoute` gets `onDeleted`, which `VaultsScreen.swift` turns into `path = path.removingContact(contact)` after the sheet closes, and posts an announcement ("%@ was deleted.")

**Checkpoint**: PR 1 scope complete (quickstart steps 1–5, 11).

---

## Phase 5: User Story 3 - Change or remove the photo (Priority: P2)

**Goal**: choose a photo from the library or the camera, or remove it; every screen shows the change.

**Independent Test**: quickstart.md steps 6–7.

### Tests first

- [ ] T031 [P] [US3] Create `MonicaTests/Data/Images/PhotoFittingTests.swift`: a large image comes out JPEG, longest side ≤ 2048, under 5 MB; a small PNG stays under the limit; data that is not an image → nil (research.md R4)
- [ ] T032 [P] [US3] Add upload/remove tests to `MonicaTests/Data/ContactPage/ContactPageRepositoryEditTests.swift`: multipart body with field `avatar`, file name and type; answer kept (`hasPhoto` true); 404 → `.notFound` (read by the view model as uploads off); 422 storage message kept; 413 → too large; remove → `hasPhoto` false; `AvatarRepository.forget` called for the contact's address
- [ ] T033 [P] [US3] Add tests to `MonicaTests/Auth/MonicaClientTests.swift` (or `SessionManagerTests.swift`) for `sendMultipart`/`authorizedUpload`: boundary and parts well formed, bearer only for the instance's origin, renewal and one 401 retry
- [ ] T034 [P] [US3] Create `MonicaTests/ContactPage/ContactEditViewModelPhotoTests.swift`: chosen data is fitted then sent once; too big → "The photo must be under 5 MB." without a request; 404 on upload → uploads-off message, remove still offered; storage refusal → the instance's message; remove asks first; after success the face shows the new photo (avatar reloaded) and the summary is reported to the page
- [ ] T035 [P] [US3] Add a test to `MonicaTests/People/PeopleViewModelTests.swift` (and the dashboard's) that loading again replaces a photo whose bytes changed in `AvatarRepository` (research.md R5)

### Implementation

- [ ] T036 [US3] Add `sendMultipart` to `Monica/Auth/MonicaClient.swift` and `authorizedUpload` to `Monica/Auth/SessionManager.swift`
- [ ] T037 [P] [US3] Create `Monica/Data/Images/PhotoFitting.swift` (re-encode off the main actor)
- [ ] T038 [P] [US3] Add `forget(_ address: URL)` to `Monica/Data/Contacts/AvatarRepository.swift`; make `loadAvatars` of People, Search, Dashboard, Vaults and the contact page ask again for every shown address and replace changed bytes
- [ ] T039 [US3] Add `POST`/`DELETE …/avatar` to `Monica/Debug/FakeMonica+ContactEdit.swift` (multipart parsing of the `avatar` part; setting `uploadsOff` answers 404 `{"message":""}`; storage refusal via `override`)
- [ ] T040 [US3] Add `uploadPhoto(_:vaultID:contactID:)` and `removePhoto(vaultID:contactID:)` to `Monica/Data/ContactPage/ContactPageRepository.swift`
- [ ] T041 [US3] Add photo events to `ContactEditViewModel` (`choosePhoto(data:)`, `askRemovePhoto()`, `confirmRemovePhoto()`), the `uploadsOff` failure and the face reload
- [ ] T042 [US3] Create `Monica/ContactPage/ContactEdit/PhotoSectionView.swift` (face 72, help text, "Choose a photo" menu with Photo library via `PhotosPicker` and Take a photo via `CameraPicker` when the camera exists, "Remove the photo" with its `.alert`) and `Monica/ContactPage/ContactEdit/CameraPicker.swift` (`UIImagePickerController` wrapper); `NSCameraUsageDescription` in `project.yml` and its French in `InfoPlist.xcstrings`; strings English and French

**Checkpoint**: photo works by hand (steps 6–7).

---

## Phase 6: User Story 4 - Make a contact partial (Priority: P2)

**Goal**: make a full contact partial after confirmation.

**Independent Test**: quickstart.md step 8.

- [ ] T043 [P] [US4] Add `makePartial` tests to `MonicaTests/Data/ContactPage/ContactPageRepositoryEditTests.swift`: `PUT …/partial {"partial": true}`, answer kept (`isPartial` true); 422 messages kept (me, archived)
- [ ] T044 [P] [US4] Create `MonicaTests/ContactPage/ContactEditViewModelPartialTests.swift`: section shown only for a full contact; `canMakePartial` false for me and archived with the right reason (data-model.md, Availability.canMakePartial); confirm sends once; the reachability line follows the relationships the page knows, left out when unknown
- [ ] T045 [US4] Add `PUT …/partial` to `Monica/Debug/FakeMonica+ContactEdit.swift` and `makePartial(vaultID:contactID:)` to `ContactPageRepository.swift`
- [ ] T046 [US4] Add partial events to `ContactEditViewModel` and draw the "Keep %@ as a partial contact" card with its lead, three lines, button, confirmation `.alert` and reasons in `ContactEditScreen.swift`; strings English and French

**Checkpoint**: PR 2 scope complete.

---

## Phase 7: User Story 5 - Change the template (Priority: P3)

**Goal**: choose another template or version, see the preview, then change it.

**Independent Test**: quickstart.md step 9.

- [ ] T047 [P] [US5] Add tests to `MonicaTests/Data/ContactPage/ContactPageRepositoryEditTests.swift`: `templateChoices` keeps only contact, active, published templates and published versions, in the instance's order, newest version first, across pages, current one from `structureVersionID` (data-model.md, TemplateChoice, TemplateVersionChoice, ContactSummary.structureVersionID); `previewTemplate` decodes the preview (data-model.md, TemplateChangePreview); `changeTemplate` sends `template` and `structure_version_id` and keeps the answer; 422 on `template` kept
- [ ] T048 [P] [US5] Create `MonicaTests/ContactPage/ContactEditViewModelTemplateTests.swift`: choices load when the section first shows (online), offline says it needs a connection; no choice → section hidden; choosing previews without changing; Cancel clears the preview; Change sends once and reports the new summary; "Read more" toggles
- [ ] T049 [US5] Add `GET templates`, `GET templates/{t}/versions`, `GET …/template-preview`, `PUT …/template` to the fake (`Monica/Debug/FakeMonica+Templates.swift`, new)
- [ ] T050 [US5] Add `TemplateChoice`, `TemplateVersionChoice`, `TemplateChangePreview` and their resources to `Monica/Data/ContactPage/ContactEdit.swift`, and `templateChoices`, `previewTemplate`, `changeTemplate` to `ContactPageRepository.swift` (research.md R6)
- [ ] T051 [US5] Add template events to `ContactEditViewModel` and create `Monica/ContactPage/ContactEdit/TemplateSectionView.swift` (label, menu with checked current, preview card with set-aside/brought-back/stopped/restarted lists and "No data will be lost.", Cancel / Change template, "Read more" consequences); after a change, the page reloads its pages part; strings English and French with plurals

**Checkpoint**: template works by hand (step 9).

---

## Phase 8: User Story 6 - Ways of writing the name (Priority: P3)

**Goal**: list, add, edit, remove the ways of writing the name and choose the display one.

**Independent Test**: quickstart.md step 10.

- [ ] T052 [P] [US6] Create `MonicaTests/ContactPage/NameRepresentationRulesTests.swift` for the web's form checks: full name or a part needed; phonetic needs a system and no full name; a pronunciation cannot be the display; removing the display asks which to show, refused when only pronunciations remain; at most 20 (data-model.md, NameRepresentation.kind, .phoneticSystem, .formattedName, .isDisplay)
- [ ] T053 [P] [US6] Add `saveNameRepresentations` tests to `MonicaTests/Data/ContactPage/ContactPageRepositoryEditTests.swift`: whole list sent with `display` (0-based), `nickname`, `maiden_name`; rows keep their ids, new ones have none; answer kept; 422 on `name_representations` kept
- [ ] T054 [P] [US6] Create `MonicaTests/ContactPage/ContactEditViewModelNameRepresentationTests.swift`: list from the summary; hidden when `nameRepresentations` is nil; add/edit/remove/choose display; save uses `PUT …/name-representations` when the list changed, `PUT …/name` otherwise; saving while a row is being edited says "Finish the change to the name first, or cancel it." and sends nothing
- [ ] T055 [US6] Add `PUT …/name-representations` to `Monica/Debug/FakeMonica+ContactEdit.swift` and `saveNameRepresentations` to `ContactPageRepository.swift`; the rules in `Monica/Data/ContactPage/ContactEdit.swift`
- [ ] T056 [US6] Create `Monica/ContactPage/ContactEdit/NameRepresentationEditor.swift` (sheet: Type, Language, Writing system, Pronunciation system, Full name, Name parts, Reads as; Add/Done disabled with the reason) and the list in the name card (Display name badge, Edit and Remove per row with their accessibility labels, "Another way to write this name"); strings English and French

**Checkpoint**: PR 3 scope complete.

---

## Phase 9: Polish (run before each pull request)

- [ ] T057 [P] Add lines to `docs/FEATURES.md` with the `feature-documentator` skill for what the PR delivers (one line per change)
- [ ] T058 [P] Update `specs/009-contact-view/contracts/ui.md` (Edit is active, opens Edit contact) and `docs/` if a setup step changed (camera permission)
- [ ] T059 Run the `accessibility-reviewer` agent on the PR's changes and fix what it finds
- [ ] T060 Follow the `definition-of-done` skill (format, lint, unit tests, coverage ≥ 80%, release build)
- [ ] T061 Reinstall and relaunch on the simulator against a local Monica ≥ v6.0.0-preview.2 and run the PR's quickstart steps, VoiceOver, largest text size, dark mode, French and the Accessibility Inspector audit
- [ ] T062 Commit with the `commits` skill and open the pull request with the `pull-requests` skill when asked

---

## Dependencies & Execution Order

- Setup (T001–T002) → Foundational (T003–T012) → US1 (T013–T020) → US2 (T021–T030) → Polish → **PR 1**
- US3 (T031–T042) and US4 (T043–T046) need only Foundational; together → Polish → **PR 2**
- US5 (T047–T051) and US6 (T052–T056) need Foundational; US6 also extends US1's name card → Polish → **PR 3**
- Within a story: tests, then fake route, then repository, then view model, then screen.
- `ContactPageRepositoryEditTests.swift` and `FakeMonica+ContactEdit.swift` are shared by every story: their tasks in different stories run one after the other.

### Parallel opportunities

- T003, T004 (two test files); T005 and T006 (two source files).
- US1: T013, T014, T015 together; US2: T021–T024 together.
- US3: T031–T035 together; T037 and T038 together.
- US4 and US3 can be built by two people at once after Foundational, as can US5 and US6.

```text
Together: T013 (NameDraftTests) | T014 (repository name tests) | T015 (view model name tests)
Together: T037 (PhotoFitting.swift) | T038 (AvatarRepository + loadAvatars)
```

## Implementation Strategy

1. **MVP (PR 1)**: Setup + Foundational + US1 + US2 → rename and delete from the phone; validate by hand; ship.
2. **PR 2**: US3 + US4 → photo and partial.
3. **PR 3**: US5 + US6 → template and ways of writing the name.
4. Each PR passes the definition of done and its quickstart steps on its own.
