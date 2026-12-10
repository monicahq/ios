# Implementation Plan: Knowledge folders and notes

**Branch**: `2026-12-10-knowledge-folders-notes` | **Date**: 2026-12-10 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/020-knowledge-folders-notes/spec.md`

## Summary

The vault's **Knowledge** tab becomes real. It shows the web's **Contents**: every folder in the
vault's order, each with its notes and lists together by title. Notes open; lists are shown dimmed
as "Not in the app yet". The screen asks the folders and the notes at the same time and joins them
(research R1). A note opens on a pushed screen that draws its Markdown natively. Foundation's own
parser gives each block, and a pure function turns the blocks into views with no web view and no new
package (R6). Everything is read only, through three existing `GET` endpoints. The offline copy gains
schema V8, with one record per folder and one per note, the note's text kept once it is read (R3).
The copy is erased by the existing single erasure point.

## Technical Context

**Language/Version**: Swift 6 (language mode 6, complete concurrency checking), Xcode 26

**Primary Dependencies**: SwiftUI, Observation, SwiftData (the existing offline copy), Foundation
(`AttributedString(markdown:)` with `PresentationIntent`, `relativeTime`, `Date.FormatStyle`). There
is no new package.

**Storage**: offline schema V8, with `CachedKnowledgeFolder` and `CachedKnowledgeNote` and a
lightweight stage from V7 (research R3).

**Testing**: Swift Testing in `MonicaTests` against `FakeMonica`, with an injected clock. There are
no UI tests.

**Target Platform**: iOS 18+, iPhone

**Project Type**: mobile app (iOS), XcodeGen project

**Performance Goals**: the screen shows its copy at once. A 50,000-character note is parsed off the
main actor (about 0.1 s for 100,000 characters) and drawn lazily, so it never freezes (SC-004).

**Constraints**:

- Readable offline (Principle VIII).
- WCAG 2.2 AA.
- No web view (Principle V).
- Nothing written to the instance (FR-007).
- Only `http`/`https` links open, and nothing is loaded from a note (FR-006).

**Scale/Scope**: one tab screen and one pushed screen, two view models, one repository, two pure
functions (contents and Markdown blocks), one schema version, and about 18 strings (en + fr), 14 of
them from the web's `lang/fr_FR.json`.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Status |
|---|---|---|
| I. Simple | One repository. Two plain models. Two pure functions. The Markdown is turned into seven block kinds drawn with `Text`. No package, no new target. The schema stage is lightweight. | ✅ |
| II. Apple practices | Two `@Observable @MainActor` view models, each with one `state`. Stateless screens. Injected repository and clock. `NavigationStack` with a typed destination, `List`, `.refreshable`, `openURL`. No `!`. Parsing runs off the main actor. | ✅ |
| III. Unit tested | Tests cover every state and event of both view models, `knowledgeContents` (order, counts, missing dates, unknown folders), `noteBlocks` (every block, tasks, HTML, images, allowed and refused links, breaks, empty, unparseable), decoding (null fields, rows that cannot be read), the repository (copy written and read, body kept on list refresh, reconcile deletes, 404 deletes, forget), the V7 → V8 migration, the routes and the fake's routes. | ✅ |
| IV. No UI tests | Every state in [contracts/ui.md](contracts/ui.md) comes from a view model test. There are previews in light and dark for each state. | ✅ |
| V. Native | SwiftUI `Text` for the Markdown blocks. No `WKWebView` and no HTML import. | ✅ |
| VI. Multilingual | Every string is in en + fr, reusing the web's texts and translations, with plurals in the catalog (R10). Dates are formatted with Foundation. Titles are sorted with the person's locale. | ✅ |
| VII. Accessible | Headings, including Markdown headings at their level for the rotor. Rows are read as one element with the exact date. List rows and task states are said in words. 44 pt targets, Dynamic Type (code and tables wrap), contrast of the dimmed rows. The reviewer agent and the Inspector audit are run. | ✅ |
| VIII. Offline | The copy shows at once with "Not up to date". Folders and notes are records with the five sync fields, reconciled without touching rows with a change waiting. The copy is erased by `OfflineCopy.erase()` with no new code. A note never read says a connection is needed. Nothing is written, so no exception is needed. | ✅ |
| API only | Only existing, documented endpoints are used. No Monica change is needed. | ✅ |

Re-check after design: still ✅, with no violation to justify.

## Project Structure

### Documentation (this feature)

```text
specs/020-knowledge-folders-notes/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── monica-api.md
│   └── ui.md
├── checklists/requirements.md
└── tasks.md            # /speckit-tasks
```

### Source Code (repository root)

```text
Monica/
├── Data/Knowledge/                         # new
│   ├── Knowledge.swift                     # KnowledgeFolder, KnowledgeEntry, KnowledgeNoteSummary,
│   │                                       #   KnowledgeNote, resources and decoding
│   ├── KnowledgeContents.swift             # KnowledgeContents, KnowledgeDocument,
│   │                                       #   knowledgeContents(folders:notes:locale:) (pure)
│   ├── NoteBlocks.swift                    # NoteBlock, ListMarker, noteBlocks(from:) (pure)
│   └── KnowledgeRepository.swift           # the three calls, the copy
├── Data/Offline/OfflineSchemaV8.swift      # new: CachedKnowledgeFolder, CachedKnowledgeNote
├── Data/Offline/OfflineSchema.swift        # OfflineSchema = V8, the stage V7 → V8, typealiases
├── Knowledge/                              # new feature folder
│   ├── KnowledgeUiState.swift              # KnowledgeUiState, NoteUiState, KnowledgeText (labels)
│   ├── KnowledgeViewModel.swift
│   ├── NoteViewModel.swift
│   ├── KnowledgeScreen.swift               # KnowledgeRoute + stateless KnowledgeScreen
│   ├── KnowledgeRowView.swift              # note row, list row, folder header
│   ├── NoteScreen.swift                    # NoteRoute + stateless NoteScreen
│   ├── NoteBlockView.swift                 # one NoteBlock
│   └── KnowledgeScreen+Previews.swift
├── Vaults/VaultRoute.swift                 # VaultTab.knowledge, KnowledgeRoute kept alive,
│                                           #   VaultsDestination.note, NoteDestination, opening(_:)
├── Vaults/VaultTabBarView.swift            # the Knowledge tab enabled
├── Vaults/VaultsRoute.swift                # makeKnowledge, makeNote, the .note destination
├── RootView.swift / MonicaApp.swift        # KnowledgeRepository, makeKnowledge, makeNote
├── Debug/FakeMonica+Knowledge.swift        # new routes and cases (research R11)
├── Debug/FakeMonica.swift                  # dispatch to the new routes
└── Resources/Localizable.xcstrings

MonicaTests/
├── Knowledge/KnowledgeViewModelTests.swift
├── Knowledge/KnowledgeViewModelOfflineTests.swift
├── Knowledge/NoteViewModelTests.swift
├── Knowledge/KnowledgeUiStateTests.swift
├── Data/Knowledge/KnowledgeContentsTests.swift
├── Data/Knowledge/NoteBlocksTests.swift
├── Data/Knowledge/KnowledgeDecodingTests.swift
├── Data/Knowledge/KnowledgeRepositoryTests.swift
├── Data/Offline/OfflineMigrationTests.swift   # extended: a V7 store opens as V8
└── Vaults/VaultDestinationTests.swift      # extended: .note destination, opening twice
```

**Structure Decision**: one folder per feature (`docs/architecture.md`). The screens go in
`Knowledge/`, and the data types, the pure functions and the repository go in `Data/Knowledge/`. The
tab screen reuses `VaultTopBarView` and `StaleNoticeView` as they are, and the note screen follows
the contact timeline's layout (system bar and the vault's tab bar).

## Complexity Tracking

No violation.
