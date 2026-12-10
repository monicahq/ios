---
description: "Tasks for Knowledge folders and notes"
---

# Tasks: Knowledge folders and notes

**Input**: Design documents from `specs/020-knowledge-folders-notes/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/monica-api.md, contracts/ui.md

**Tests**: Required by the constitution (Principle III). Every view model, repository, pure function
and non-UI type gets Swift Testing tests in `MonicaTests` against `FakeMonica`, written in the same
task as the code. There are no UI tests (Principle IV).

**Organization**: one phase per user story of spec.md. The foundational phase holds what every story
reads: the types and their decoding, the schema, the fake and the repository's online calls. US1 adds
the Knowledge tab, US2 the note screen, and US3 the offline copy.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: US1 browse, US2 read a note, US3 offline

---

## Phase 1: Setup

- [X] T001 Create the folders `Monica/Knowledge/`, `Monica/Data/Knowledge/`, `MonicaTests/Knowledge/` and `MonicaTests/Data/Knowledge/`, then run `xcodegen generate`. XcodeGen picks up every file under `Monica/` and `MonicaTests/`, so `project.yml` does not change

---

## Phase 2: Foundational (blocks every story)

- [X] T002 [P] Add the types of data-model.md in `Monica/Data/Knowledge/Knowledge.swift`:
  - `KnowledgeEntry` (`Codable`), with data-model.md `KnowledgeEntry.id` and `.title`.
  - `KnowledgeFolder`, with data-model.md `KnowledgeFolder.id`, `.name`, `.position`, `.notes` and `.lists`.
  - `KnowledgeNoteSummary`, with data-model.md `KnowledgeNoteSummary.id`, `.title`, `.folderID`, `.createdAt` (seconds) and `.updatedAt` (nullable), and `editedAt`.
  - `KnowledgeNote`, with the summary's fields plus data-model.md `KnowledgeNote.folderName` and `.body` (nullable).
  - The JSON:API decoding of contracts/monica-api.md (`data` arrays for the two lists, a one-item document for one note). A row of `notes[]`/`lists[]` without an id or title, and a note without a folder, are dropped (contracts/monica-api.md "Errors").

  Tests go in `MonicaTests/Data/Knowledge/KnowledgeDecodingTests.swift`:
  - a full folder, and one with empty `notes` and `lists` and a null `updated_at`;
  - a notes list row, and one with a null `updated_at`;
  - one note with a body, and with a null body;
  - rows that cannot be read, which are dropped.
- [X] T003 [P] Write `KnowledgeContents`, `FolderContents`, `KnowledgeDocument` and the pure `knowledgeContents(folders:notes:locale:)` in `Monica/Data/Knowledge/KnowledgeContents.swift` (data-model.md "KnowledgeContents", research R1, R4, R5). Add the derived `summary` counts, each folder's `count` (nil when 0) and `isEmpty`.

  Tests go in `MonicaTests/Data/Knowledge/KnowledgeContentsTests.swift`:
  - folders keep the answer's order;
  - notes and lists are mixed by title in the locale (accents, case, numbers: "Note 2" before "Note 10"), with notes first on equal titles;
  - `editedAt` comes from `updatedAt ?? createdAt`, and is nil for a note missing from the notes list;
  - a note of an unknown folder is dropped;
  - the counts, an empty folder, and no folder at all.
- [X] T004 [P] Add `OfflineSchemaV8` with `CachedKnowledgeFolder` and `CachedKnowledgeNote` in `Monica/Data/Offline/OfflineSchemaV8.swift`:
  - `CachedKnowledgeFolder` has data-model.md `CachedKnowledgeFolder.localID` (unique), `.serverID`, `.syncState`, `.serverUpdatedAt`, `.syncedAt`, `.vaultID`, `.position`, `.name` and `.lists`.
  - `CachedKnowledgeNote` has data-model.md `CachedKnowledgeNote.localID` (unique), `.serverID`, `.syncState`, `.serverUpdatedAt`, `.syncedAt`, `.vaultID`, `.folderID`, `.title`, `.createdAt`, `.folderName`, `.body` and `.bodySyncedAt`.
  - The models of V7 are unchanged.

  In `Monica/Data/Offline/OfflineSchema.swift`, set `typealias OfflineSchema = OfflineSchemaV8`, add the two typealiases, and add V8 to `OfflineMigrationPlan.schemas` with `.lightweight(fromVersion: OfflineSchemaV7.self, toVersion: OfflineSchemaV8.self)`.

  Tests go in `MonicaTests/Data/Offline/OfflineMigrationTests.swift` and `OfflineCopyTests.swift`:
  - a V7 store with a kept account part opens as V8 and keeps it;
  - a folder and a note are written and read back;
  - `OfflineCopy.erase()` removes them.
- [X] T005 Create `Monica/Debug/FakeMonica+Knowledge.swift`, answering the three routes of contracts/monica-api.md with the content of research R11:
  - folders "Home", "Travel" and "Health", in that order, "Health" empty;
  - a note covering every block of research R6;
  - an empty note, a 50,000-character note, and two lists.

  Add to `Settings` a `knowledge` value with the cases "no folder" and "note deleted" (404 on show). An unknown vault or note answers 404. Route it from `Monica/Debug/FakeMonica.swift` (needs T002).
- [X] T006 Create `KnowledgeRepository` (`@MainActor`, injected `SessionManager`, `OfflineCopy`, `now`) in `Monica/Data/Knowledge/KnowledgeRepository.swift` (research R2), with the online calls only:
  - `contents(vaultID:) async throws(ApiError) -> KnowledgeContents`, which asks the folders and the notes with `async let` and joins them with `knowledgeContents` (T003);
  - `note(vaultID:noteID:) async throws(ApiError) -> KnowledgeNote`.

  Tests go in `MonicaTests/Data/Knowledge/KnowledgeRepositoryTests.swift` against the fake:
  - the contents are joined;
  - one note is read;
  - an unknown vault, and an unknown note, answer `.notFound`;
  - a 500 answers `.failed`.

**Checkpoint**: the API decodes, the contents join and sort, the copy has its models, and the
repository reads the instance.

---

## Phase 3: User Story 1 - Browse the folders and notes of a vault (Priority: P1) 🎯 MVP

**Goal**: the Knowledge tab shows every folder in order with its notes and lists, the counts and the
empty states, with pull to refresh.

**Independent Test**: open a vault on the fake, tap Knowledge, and compare it with the fake's
folders. Notes and lists are together by title, the empty folder says so, and the lists are dimmed.

- [X] T007 [US1] Create `KnowledgeUiState` in `Monica/Knowledge/KnowledgeUiState.swift` (data-model.md "KnowledgeUiState"): `vault`, `vaults`, and `contents: KnowledgeState` with `staleSince`. Add `KnowledgeText` with the pure labels the screen draws:
  - the summary, through the catalog's plurals;
  - a folder's count;
  - "Note · Edited :when" through `relativeTime`, and the list line "List · Not in the app yet";
  - each row's VoiceOver label with the exact moment (contracts/ui.md, Knowledge screen 4).

  Tests go in `MonicaTests/Knowledge/KnowledgeUiStateTests.swift`, in English and French:
  - the summary and the counts at 0, 1 and many;
  - the note line, and the note line without a date;
  - the list line;
  - the row labels.
- [X] T008 [US1] Create `KnowledgeViewModel(id:vaults:knowledge:)` in `Monica/Knowledge/KnowledgeViewModel.swift` (research R9; data-model.md "Transitions / KnowledgeViewModel", the rows without a copy). It has `load()`, `refresh()` and `tryAgain()`. The vault and the vault menu come from the vault copy, as `PeopleViewModel` does. A 404 sets `notFound`, and session errors leave the state unchanged.

  Tests go in `MonicaTests/Knowledge/KnowledgeViewModelTests.swift`:
  - loading, then loaded;
  - an empty folder, and no folder;
  - a failure, then `tryAgain`;
  - vault not found;
  - a refresh that changes the contents;
  - a session that ended.
- [X] T009 [P] [US1] Create the rows in `Monica/Knowledge/KnowledgeRowView.swift`: the folder header, the note row (a button) and the list row (dimmed static text). The accessibility follows contracts/ui.md, Knowledge screen 4, and research R8.
- [X] T010 [US1] Create `KnowledgeRoute` and the stateless `KnowledgeScreen` in `Monica/Knowledge/KnowledgeScreen.swift` (contracts/ui.md "Knowledge screen"):
  - the `VaultTopBarView`, the `StaleNoticeView`, the header, the folder sections, the empty state, loading, failure and vault not found;
  - `.refreshable`;
  - announcements as on `PeopleScreen`;
  - `onOpenNote(String)`.
- [X] T011 [US1] Make the tab real:
  - add `VaultTab.knowledge`;
  - in `Monica/Vaults/VaultRoute.swift`, give `VaultRoute` `makeKnowledge` and `onOpenNote`, and build the `KnowledgeViewModel` the first time the tab is chosen, then keep it alive as People;
  - enable the Knowledge tab in `Monica/Vaults/VaultTabBarView.swift` (also on the contact page and the timeline, through `VaultTabRequest`);
  - pass `makeKnowledge` from `Monica/Vaults/VaultsRoute.swift` and `Monica/RootView.swift`;
  - create `KnowledgeRepository` in `Monica/MonicaApp.swift`.

  Update `MonicaTests/Vaults/VaultDestinationTests.swift` for switching a vault while Knowledge is shown.
- [X] T012 [P] [US1] Add the US1 strings in English and French to `Monica/Resources/Localizable.xcstrings`, reusing the web's translations (research R10): "Knowledge", the summary and count plurals, "Note", "List", "Edited %@", "Nothing in this folder yet.", "Nothing in Knowledge yet" and its explanation, and "Not in the app yet"
- [X] T013 [P] [US1] Add the Knowledge previews in `Monica/Knowledge/KnowledgeScreen+Previews.swift`, one for each Knowledge state of contracts/ui.md "States", in light and dark, and one at the largest accessibility text size

**Checkpoint**: the Knowledge tab works online. Notes do not open yet (`onOpenNote` does nothing).

---

## Phase 4: User Story 2 - Read a note (Priority: P2)

**Goal**: tapping a note opens it, with its Markdown drawn natively and its web links opening in the
browser.

**Independent Test**: on the fake, open the note with every formatting and check each block. The
`https` link opens Safari and the `javascript:` one is plain text. Then open the empty note and the
long note.

- [X] T014 [P] [US2] Write `NoteBlock`, `ListMarker` and the pure `noteBlocks(from:)` in `Monica/Data/Knowledge/NoteBlocks.swift` (data-model.md "NoteBlock", research R6). It uses Foundation's `AttributedString(markdown:)` with `interpretedSyntax: .full` and `.returnPartiallyParsedIfPossible`, and is `nonisolated`.

  Tests go in `MonicaTests/Data/Knowledge/NoteBlocksTests.swift`:
  - headings 1 to 6;
  - a paragraph with emphasis, strong, code and strikethrough;
  - nested bullet and numbered lists with their numbers;
  - tasks with `[ ]`, `[x]` and `[X]`, the prefix removed;
  - a nested quote, a code block, a rule, and a table with its header row;
  - inline and block HTML kept as text;
  - an image as its alt text with no address;
  - `https` and `http` links kept, while `javascript:`, `file:` and `mailto:` links are dropped;
  - soft and hard breaks;
  - an empty and a blank body give `[]`;
  - a 50,000-character note gives its blocks.
- [X] T015 [US2] Create `NoteUiState` in `Monica/Knowledge/KnowledgeUiState.swift` (data-model.md "NoteUiState"). Add to `KnowledgeText`:
  - the header line "Note · folder · Edited :when" and its label with the exact moment;
  - the task's label ("Done" / "Not done").

  Extend `MonicaTests/Knowledge/KnowledgeUiStateTests.swift`.
- [X] T016 [US2] Create `NoteViewModel(vaultID:noteID:title:knowledge:)` in `Monica/Knowledge/NoteViewModel.swift` (research R9; data-model.md "Transitions / NoteViewModel", the rows without a copy). It has `load()`, `refresh()` and `tryAgain()`. The blocks are built off the main actor through a `@concurrent` static function calling `noteBlocks`. A 404 sets `notFound`.

  Tests go in `MonicaTests/Knowledge/NoteViewModelTests.swift`:
  - loading with the given title, then loaded with blocks;
  - an empty note;
  - a failure, then `tryAgain`;
  - a note that no longer exists;
  - a refresh with a changed text;
  - a session that ended.
- [X] T017 [P] [US2] Create `NoteBlockView` in `Monica/Knowledge/NoteBlockView.swift`, which draws one `NoteBlock` as contracts/ui.md "Note screen" 4 says. Headings get `accessibilityHeading` at their level, tasks are read with their state, code wraps at accessibility sizes, text is selectable, and links go through `openURL`.
- [X] T018 [US2] Create `NoteRoute` and the stateless `NoteScreen` in `Monica/Knowledge/NoteScreen.swift` (contracts/ui.md "Note screen"):
  - the system bar with the title, the header and the `StaleNoticeView`;
  - the blocks in a `LazyVStack`, and the empty note;
  - loading, failure, and the note that no longer exists with Go back;
  - `.refreshable`;
  - the vault's tab bar with Knowledge selected;
  - announcements.
- [X] T019 [US2] Add the navigation (research R7):
  - add `NoteDestination` and `VaultsDestination.note` with `opening(_ note:)` in `Monica/Vaults/VaultRoute.swift`;
  - add the `.note` destination in `Monica/Vaults/VaultsRoute.swift`, wired to `onBack`, and `onTab` through `backToVault()` and `VaultTabRequest`;
  - pass `makeNote` from `Monica/RootView.swift`;
  - make `KnowledgeScreen`'s `onOpenNote` push the note, passing the row's title.

  Extend `MonicaTests/Vaults/VaultDestinationTests.swift`: a note is opened once when tapped twice, and `backToVault()` drops it.
- [X] T020 [P] [US2] Add the US2 strings in English and French to `Monica/Resources/Localizable.xcstrings`: "This note is empty.", "This note no longer exists.", "Go back", "Done", "Not done", and the header line. Reuse the existing keys where they already exist
- [X] T021 [P] [US2] Add the note previews to `Monica/Knowledge/KnowledgeScreen+Previews.swift`, one for each note state of contracts/ui.md "States", in light and dark. Include the note with every block, at the default size and at the largest accessibility size

**Checkpoint**: Knowledge is fully readable online.

---

## Phase 5: User Story 3 - Read Knowledge offline (Priority: P3)

**Goal**: the Knowledge screen and every note read before show at once from the copy with "Not up to
date". A note never read says a connection is needed.

**Independent Test**: open Knowledge and two notes, turn the fake offline, then reopen all three. A
note never read shows the connection error.

- [X] T022 [US3] Add the copy to `KnowledgeRepository` in `Monica/Data/Knowledge/KnowledgeRepository.swift` (research R3; data-model.md "Offline copy" rules):
  - `contents` reconciles the folder rows (data-model.md `CachedKnowledgeFolder.position`, `.lists`, `.syncedAt`) and the note rows with `reconcile`, keeping data-model.md `CachedKnowledgeNote.body`, `.bodySyncedAt` and `.folderName`, and writes the `Freshness` row `knowledge:<vaultID>`;
  - `note` writes data-model.md `CachedKnowledgeNote.body`, `.bodySyncedAt` and `.folderName`, inserting the row if it is missing, and deletes it on 404;
  - add `cachedContents(vaultID:)`, `cachedNote(vaultID:noteID:)` and `forget(vaultID:)`.

  Extend `MonicaTests/Data/Knowledge/KnowledgeRepositoryTests.swift`:
  - the contents are kept and read back the same;
  - nothing is cached without the `Freshness` row;
  - a list refresh keeps a note's body;
  - a folder and a note gone from the answer are deleted, while rows with a change waiting are left alone;
  - a note's text is kept, and deleted on 404;
  - `forget`;
  - nothing is kept without an open copy;
  - nothing is left after a session end.
- [X] T023 [US3] Show the copy in `KnowledgeViewModel` and `NoteViewModel`: the copy at once, `staleSince` on a failure, and `forget` on a vault 404 (data-model.md "Transitions", the copy rows). A `NoteViewModel` without a kept text falls back to the given title.

  Tests go in `MonicaTests/Knowledge/KnowledgeViewModelOfflineTests.swift`:
  - the copy is shown offline with `staleSince`;
  - the answer replaces the copy and clears `staleSince`;
  - no copy and offline gives `failed`;
  - a note read before is shown offline;
  - a note never read, offline, gives `failed`;
  - a newer text online replaces the copy.

**Checkpoint**: every story works and the screens meet Principle VIII.

---

## Phase 6: Polish & cross-cutting

- [X] T024 [P] Update `docs/FEATURES.md` with the Knowledge tab (the `feature-documentator` skill)
- [X] T025 [P] Run the `accessibility-reviewer` agent on the change and fix its findings. Then run the Accessibility Inspector audit on both screens in light and dark, check them with VoiceOver (headings rotor on a note), and check the largest accessibility text size (contracts/ui.md "Accessibility")
- [X] T026 Run the definition of done: `xcodegen generate && swiftformat . && swiftlint --strict`, the `MonicaTests` run with its result bundle, and `scripts/check-coverage.sh` (at least 80%)
- [ ] T027 Check by hand on the simulator following quickstart.md, on the fake and on `monica.test`, in English and French. Reinstall and relaunch the app on the simulator, and take screenshots for the pull request (the `take-screenshot` skill)

---

## Dependencies & Execution Order

- **Setup (T001)** → **Foundational (T002–T006)**. T002, T003 and T004 can run in parallel. T003 needs the types of T002 only at compile time, so write T002 first if one person does both. T005 needs T002. T006 needs T002, T003 and T005.
- **US1 (T007–T013)** needs the foundational phase. It is the MVP.
- **US2 (T014–T021)** needs the foundational phase. T014 can start at once. T019 needs `KnowledgeScreen` from US1 (T010) for `onOpenNote`.
- **US3 (T022–T023)** needs the view models of US1 and US2 (T008, T016).
- **Polish (T024–T027)** comes after the stories delivered.

## Parallel examples

- Foundational: T002 (types), T003 (contents) and T004 (schema V8) together.
- US1: T009 (rows), T012 (strings) and T013 (previews), once T007 exists.
- US2: T014 (`noteBlocks`) at once. T017 (block view), T020 (strings) and T021 (previews) once T015 exists.

## Implementation strategy

1. **MVP**: Setup, then Foundational, then US1. The Knowledge tab lists everything. Validate it with
   the US1 independent test.
2. **Increment**: US2 opens and draws notes. Validate it with its independent test.
3. **Increment**: US3 adds offline reading. Validate it with the fake offline.
4. Polish, the definition of done, then a pull request (the `pull-requests` skill).
