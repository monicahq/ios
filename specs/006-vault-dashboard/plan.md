# Implementation Plan: Vault Dashboard

**Branch**: `2026-12-02-vault-dashboard` | **Date**: 2026-12-02 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/006-vault-dashboard/spec.md`

## Summary

Opening a vault shows its dashboard, as the design's iOS frame draws it and as the web dashboard fills
it: Timeline, Needs your attention, Favourite people and Recently viewed, each a folding card with its
count and first rows. A new `DashboardRepository` asks the instance one small page per section
(life events `slice=past`, vault reminder dates, favourites, contacts by `last-viewed`, Monica PR
#8114). It keeps each section as one row of the offline copy (schema V3, entries as JSON), so a
section is shown at once, refreshed, failed or stale on its own. `DashboardViewModel` (replacing
`VaultViewModel`) holds one state per section, the folds and the vault menu. `DashboardScreen`
(replacing `VaultScreen`) draws it under a floating top bar (account, native vault `Menu`, a disabled
search) and above a floating tab bar whose only working tab is Dashboard. Relative days are computed
when shown by a new pure `relativeDay`.

## Technical Context

**Language/Version**: Swift 6 language mode, Xcode (latest stable)

**Primary Dependencies**: SwiftUI, Observation, SwiftData, Foundation (`URLSession`,
`RelativeDateTimeFormatter`, `Date.FormatStyle`); no new package

**Storage**: the offline copy's SwiftData store, schema V2 → V3 (lightweight, one new model); photos
in memory only (existing `AvatarRepository`)

**Testing**: Swift Testing in `MonicaTests`, against `FakeMonica` and temporary stores; no UI tests

**Target Platform**: iOS 18+, iPhone (glass on iOS 26, material or solid before, solid under Reduce
Transparency)

**Project Type**: mobile app (native iOS), consuming the Monica JSON API

**Performance Goals**: copy on screen in under 0.5 s after the tap; the four sections answered within
2 s online in 95% of cases (SC-002); five requests in parallel, at most 16 rows in all

**Constraints**: offline readable (principle VIII); a section's failure never blanks the others; no
photo on disk; WCAG 2.2 AA; English and French; the API's 60 requests a minute

**Scale/Scope**: one screen, four sections of at most 3 rows (5 fetched for Recently viewed), 4 tabs

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | How the plan meets it |
|---|---|
| Product context | Only `/api/v1` public endpoints; the missing sort was added to Monica first (#8114); the web dashboard decides sections, order, counts and words; web French translations reused |
| I. Simplicity | No package, target or protocol. One repository (a new kind of data with its own copy), one model, one pure function. `FaceView` moves to its own file now that two screens use it. The custom tab bar is a plain `HStack` until a second tab works (R9) |
| II. Apple practices | `@Observable @MainActor` view model with one `state`; stateless `DashboardScreen`; repository as source of truth; `async let` with injected dependencies; native `Menu` + `Picker` for the vault menu; no `!` |
| III. Unit tested | Repository (four requests, decoding, copy, 404, 422), migration V2 → V3, `relativeDay`, `Day`, view model (every state and event), `DashboardUiState` derived values |
| IV. No UI tests | Each screen state is a `DashboardUiState` asserted in view model tests; previews of each state in light, dark and largest text |
| V. Native | SwiftUI and Apple frameworks only |
| VI. Multilingual | ~22 keys, English and French, web wording where it exists; plurals by the catalog; days and months by Foundation formatters |
| VII. Accessible | Headers with expanded state, one element per row, disabled controls announced dimmed, 44 pt targets, Reduce Motion, Reduce Transparency, accessibility-size layout, Large Content Viewer on tabs; reviewer agent, Inspector, VoiceOver by hand |
| VIII. Offline | Every section kept with sync fields and shown with the notice; relative times computed when shown; no photo stored; erasure unchanged (one store); 404 erases a vault's sections; tests for copy, stale, update, erasure |

**Result**: PASS. One point recorded below (Complexity Tracking): section rows rather than one model
per record. Re-checked after Phase 1 design: PASS, nothing added beyond the table.

## Project Structure

### Documentation (this feature)

```text
specs/006-vault-dashboard/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── monica-api.md
│   └── ui.md
├── checklists/requirements.md
└── tasks.md             # /speckit-tasks
```

### Source Code (repository root)

```text
Monica/
├── RootView.swift                       # makes DashboardViewModel (repositories, avatars)
├── Contacts/FaceView.swift              # MOVED from Vaults/VaultCardView.swift
├── Data/
│   ├── Dashboard/
│   │   ├── Dashboard.swift              # NEW: kinds, sections, entries, Day, decoding
│   │   └── DashboardRepository.swift    # NEW: four requests, copy per section, 404 erasure
│   └── Offline/OfflineSchema.swift      # OfflineSchemaV3, CachedDashboardSection, stage V2 → V3
├── Debug/FakeMonica+Dashboard.swift     # NEW: life-events, reminder-occurrences, contacts routes
├── Offline/RelativeTime.swift           # relativeDay
├── Theme/FloatingStyles.swift           # floatingCapsule()
├── Vaults/
│   ├── DashboardScreen.swift            # REPLACES VaultScreen.swift (route, screen, top/tab bars)
│   ├── DashboardSectionView.swift       # NEW: one folding card and its rows
│   ├── DashboardScreen+Previews.swift   # NEW: every state, light/dark/largest text
│   ├── DashboardUiState.swift           # REPLACES VaultUiState.swift
│   ├── DashboardViewModel.swift         # REPLACES VaultViewModel.swift
│   └── VaultsScreen.swift               # VaultsRoute: dashboard destination, onAccount, switching
└── Resources/Localizable.xcstrings      # new keys, en + fr

MonicaTests/
├── Data/Dashboard/DashboardRepositoryTests.swift   # NEW
├── Data/Dashboard/DashboardDecodingTests.swift     # NEW
├── Data/Offline/OfflineMigrationTests.swift        # V2 → V3
├── Offline/RelativeTimeTests.swift                 # relativeDay
└── Vaults/DashboardViewModelTests.swift            # REPLACES VaultViewModelTests.swift

docs/architecture.md, docs/FEATURES.md              # schema V3, the dashboard
```

**Structure Decision**: the single app target and its feature folders. Dashboard data gets
`Data/Dashboard`, as `docs/architecture.md` lays out per kind of data; the screen stays in `Vaults/`
since it is the vault's destination; `Contacts/` starts with the shared `FaceView`.

## Complexity Tracking

| Point | Why Needed | Simpler Alternative Rejected Because |
|---|---|---|
| Dashboard rows kept as one `CachedDashboardSection` per section with entries as JSON, not one model per life event, reminder date and contact (principle VIII asks every record to carry sync fields) | The section row carries the five sync fields; its entries are server-computed snapshots (three latest, next seven days) never edited from this screen, so per-record sync state would never change | Per-record models: four models and their migrations for rows that cannot be written; they belong to the timeline, reminders and contacts features, which will own those records and their offline writing (research R4) |
