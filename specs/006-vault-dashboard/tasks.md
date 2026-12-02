---
description: "Task list for Vault Dashboard"
---

# Tasks: Vault Dashboard

**Input**: Design documents from `specs/006-vault-dashboard/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/monica-api.md,
contracts/ui.md, quickstart.md

**Tests**: Required by the constitution (principle III): every repository, view model and non-UI type
gets Swift Testing tests in `MonicaTests`, against `FakeMonica` and temporary stores. Test tasks come
before the code they cover. No UI tests (principle IV): every screen state is asserted on
`DashboardUiState`, and drawn in previews.

**Organization**: Tasks are grouped by user story, in priority order (US1 P1; US2, US3, US5 P2; US4
P3). Story numbers are the spec's.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: The user story the task belongs to (US1 to US5)

---

## Phase 1: Setup

**Purpose**: Start from a project that builds.

- [X] T001 Run `xcodegen generate` and the unit tests once on branch `2026-12-02-vault-dashboard` to confirm a green start (see `CLAUDE.md`, "Before considering a change done")

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The domain values, their decoding, relative days, the fake instance, the shared face view
and the strings every story uses.

**⚠️ CRITICAL**: No user story work can begin until this phase is complete.

- [X] T002 [P] Write `MonicaTests/Data/Dashboard/DashboardDecodingTests.swift`: `Day` parses `2026-10-09` and refuses `2026-13-01`, `2026-10`, `""`; a life event page maps to data-model.md `TimelineEntry.id`, `.name`, `.day`, `.precision` (unknown value → `.day`), `.participants` (in order); a row with an unreadable `happened_on` is dropped; a reminder date page maps to `AttentionEntry.id` (null `id` → `reminder` + `date`), `.name`, `.subject` (`contact` → `.contact`, `group` → `.other`, absent → nil), `.day`, `.category` (null → derived from `day` vs a given today); a contact page maps to `PersonEntry.id`, `.name`, `.viewedAt`, `.hasPhoto` (`avatar` null or object); `meta.total` gives `DashboardSection.count`; `DashboardEntries` round-trips through `JSONEncoder`/`JSONDecoder`
- [X] T003 Create `Monica/Data/Dashboard/Dashboard.swift` with `DashboardSectionKind`, `DashboardSection`, `DashboardEntries`, `Day`, `DatePrecision`, `TimelineEntry`, `AttentionEntry` (`Subject`, `Category`), `PersonEntry` with `face(vaultID:base:)`, all `Hashable`, `Sendable`, `Codable`, plus the API's page types for the three endpoints (contracts/monica-api.md, "Attributes read"; data-model.md, "Domain values"); make T002 pass
- [X] T004 [P] Write tests for `relativeDay(_:today:locale:)` in `MonicaTests/Offline/RelativeTimeTests.swift`: English and French for today, yesterday, tomorrow, in 8 days, 3 days ago, 2 weeks ago; month precision gives "March 2024" / "mars 2024", year and decade the year, unknown an empty string (research.md R5)
- [X] T005 Add `relativeDay(_:today:locale:)` and a precision-aware `lifeEventWhen(_:precision:today:locale:)` to `Monica/Offline/RelativeTime.swift` (`RelativeDateTimeFormatter`, `.named`, fed a day difference; `Date.FormatStyle` for month and year); make T004 pass
- [X] T006 [P] Create `Monica/Debug/FakeMonica+Dashboard.swift` and route it from `Monica/Debug/FakeMonica.swift` (research.md R12): settings for life events, reminder dates and contacts (`is_favourite`, `last_consulted_at`, `avatar`) per vault; `GET …/life-events` honouring `slice=past` and `per_page`, `GET …/reminder-occurrences` honouring `per_page`, `GET …/contacts` honouring `filter=favourites`, `sort=name|last-viewed`, `direction`, `per_page` (never viewed last), all with `meta.total`; a switch answering 422 to `sort=last-viewed`; a switch failing one route by name; fill the `personal` vault of `threeVaults` with rows like the design's
- [X] T007 [P] Move `FaceView` from `Monica/Vaults/VaultCardView.swift` to `Monica/Contacts/FaceView.swift` unchanged (research.md R3), then `xcodegen generate`
- [X] T008 [P] Add the keys of contracts/ui.md "Wording" in English and French to `Monica/Resources/Localizable.xcstrings`, taking the web's words from `../monica/lang/en.json` and `fr_FR.json`; `MonicaTests/LocalizationParityTests.swift` must pass

**Checkpoint**: the domain decodes every endpoint, relative days speak both languages, the fake instance
answers the dashboard, texts exist.

---

## Phase 3: User Story 1 - See what is happening in a vault (Priority: P1) 🎯 MVP

**Goal**: Opening a vault shows "Dashboard" with Timeline, Needs your attention, Favourite people and
Recently viewed, each with its count, first rows, empty state and disabled "See all" link, and faces
with photos online.

**Independent Test**: Against the fake instance's `personal` vault, the four sections show the
design's rows and counts; the empty `work` vault shows four empty states; with `last-viewed` answering
422, Recently viewed is left out; with one route failing, the other three show and the failed one says
so with "Try again".

### Tests for User Story 1

- [X] T009 [P] [US1] Write `MonicaTests/Data/Dashboard/DashboardRepositoryTests.swift` (online part): each section asks exactly the call of contracts/monica-api.md "Calls" (path and query recorded by the fake); counts come from `meta.total`; Recently viewed keeps only entries with `PersonEntry.viewedAt` (data-model.md) and counts them; a 422 on Recently viewed throws the `unavailable` error, a 422 elsewhere a failure; 403, 5xx and network failures map to `ApiError.failed`
- [X] T010 [P] [US1] Write `MonicaTests/Vaults/DashboardViewModelTests.swift` (replacing `MonicaTests/Vaults/VaultViewModelTests.swift`, whose vault cases move here): `load()` goes from `loading` to `loaded` for the vault and all four sections; vault 404 → `vault = .notFound`; vault failure → `.failed`; one section failing leaves the others loaded and that one `failed`; `retry(.favourites)` reloads only that section; 422 on Recently viewed → `unavailable` and `shownSections` without `.recent`; session ended changes nothing; `loadAvatars()` fills `avatars` for faces with a photo only (data-model.md "Screen state")

### Implementation for User Story 1

- [X] T011 [US1] Create `Monica/Data/Dashboard/DashboardRepository.swift`: `timeline(vaultID:)`, `attention(vaultID:)`, `favourites(vaultID:)`, `recent(vaultID:)` returning `DashboardSection`, through `SessionManager.authorized` with the same `decode` mapping as `VaultRepository` (research.md R1, R2; contracts/monica-api.md "Answers"), no copy yet; make T009 pass
- [X] T012 [US1] Rename `Monica/Vaults/VaultUiState.swift` to `Monica/Vaults/DashboardUiState.swift` and build data-model.md "Screen state": `vault: VaultState`, `sections: [DashboardSectionKind: SectionState]`, `folded`, `vaults`, `avatars`, derived `shownSections`, `staleSince`, `isFolded(_:)`, `faceAddresses`
- [X] T013 [US1] Rename `Monica/Vaults/VaultViewModel.swift` to `Monica/Vaults/DashboardViewModel.swift`: inject `VaultRepository`, `DashboardRepository`, `AvatarRepository` and the instance base; `load()` runs the vault and four sections with `async let`, setting each part as it answers (research.md R6); `retry(_:)`; `loadAvatars()` as in `VaultsViewModel`; make T010 pass
- [X] T014 [P] [US1] Create `Monica/Vaults/DashboardSectionView.swift`: one card (contracts/ui.md "Layout") with tinted icon (research.md R11), title, count, rows per entry kind (timeline: name, "With …" on at most two lines, `lifeEventWhen`; attention: name, subject, `relativeDay`, initials or bell; person: `FaceView`, name, `relativeDay` of `viewedAt` for Recently viewed), empty state, disabled "See all" link, failed state with "Try again"; each row one accessibility element (contracts/ui.md "VoiceOver"); accessibility-size layout (contracts/ui.md "Sizes")
- [X] T015 [US1] Rename `Monica/Vaults/VaultScreen.swift` to `Monica/Vaults/DashboardScreen.swift`: `DashboardRoute` (runs `load()` and `.task(id: faceAddresses) { loadAvatars() }`) and stateless `DashboardScreen` with the large "Dashboard" header, `StaleNoticeView(since: state.staleSince)`, the shown sections, the vault's `notFound`/`failed` messages kept from `VaultScreen`, and the stale/fresh announcements
- [X] T016 [US1] Wire it: `Monica/RootView.swift` makes `DashboardRepository` and passes a `makeDashboard` factory; `Monica/Vaults/VaultsScreen.swift` `VaultsRoute` pushes `DashboardRoute` for `VaultDestination`; `Monica/MonicaApp.swift` creates the repository; remove what referenced `VaultViewModel`
- [X] T017 [P] [US1] Create `Monica/Vaults/DashboardScreen+Previews.swift`: full, empty sections, one section failed, Recently viewed unavailable, not found, in light, dark and `.accessibility5`

**Checkpoint**: the dashboard shows the web's four sections online. MVP.

---

## Phase 4: User Story 2 - Fold the sections I do not need (Priority: P2)

**Goal**: Each section header folds and unfolds its section, keeps its count, says its state.

**Independent Test**: In `DashboardViewModelTests`, `toggle(.favourites)` twice folds then unfolds;
folds are empty at each new view model; by hand, VoiceOver reads "Expanded"/"Collapsed" and Reduce
Motion removes the animation.

- [X] T018 [US2] Add tests to `MonicaTests/Vaults/DashboardViewModelTests.swift`: every section starts unfolded; `toggle(_:)` inserts then removes the kind in `folded`; folding one leaves the others; a new `load()` keeps the folds of the screen; a new view model starts unfolded (research.md R7)
- [X] T019 [US2] Add `toggle(_:)` to `Monica/Vaults/DashboardViewModel.swift`; make T018 pass
- [X] T020 [US2] Make the header of `Monica/Vaults/DashboardSectionView.swift` a button that calls `onToggle`, hides rows, link and states when folded, turns the chevron (no animation under Reduce Motion), and has the header trait plus `accessibilityValue` "Expanded"/"Collapsed" (contracts/ui.md "VoiceOver"); pass `isFolded` and `onToggle` from `Monica/Vaults/DashboardScreen.swift`; add a folded preview to `Monica/Vaults/DashboardScreen+Previews.swift`

**Checkpoint**: sections fold.

---

## Phase 5: User Story 3 - Move between vaults from the dashboard (Priority: P2)

**Goal**: Floating top bar with the account button, the vault menu (vaults with subtitle and checkmark,
"All my vaults") and a disabled search button.

**Independent Test**: `DashboardViewModelTests` assert `state.vaults` comes from the copy of the list;
by hand, choosing another vault shows its dashboard and "All my vaults" returns to the list.

- [X] T021 [US3] Add tests to `MonicaTests/Vaults/DashboardViewModelTests.swift`: `state.vaults` is `VaultRepository.cachedVaults()` in its order; with no copy, it holds the current vault once loaded; the current vault is marked by id (research.md R8)
- [X] T022 [US3] Fill `vaults` in `Monica/Vaults/DashboardViewModel.swift` `load()`; make T021 pass
- [X] T023 [P] [US3] Add `floatingCapsule()` to `Monica/Theme/FloatingStyles.swift`, with the glass, material and solid looks of `floatingCircle()`
- [X] T024 [US3] Draw the floating top bar in `Monica/Vaults/DashboardScreen.swift` (contracts/ui.md "Layout"): account button with the initials (`onAccount`), the vault's `VaultSquare` and name as a `Menu` holding an inline `Picker` of `state.vaults` (name, `vault_contacts %lld` · `vault_default`) and a `Section` with "All my vaults" (`onAllVaults`), a disabled search button; hide the navigation bar; labels and order of contracts/ui.md "VoiceOver"
- [X] T025 [US3] In `Monica/Vaults/VaultsScreen.swift` `VaultsRoute`: pass `initials`, `onAccount` (shows the existing account sheet), `onSwitchVault` (replaces the last element of `path`), `onAllVaults` (empties `path`) to `DashboardRoute`; give `DashboardRoute` an `.id(vaultID)` so switching makes a new view model; add a menu-open preview state where possible

**Checkpoint**: switching vaults works in two taps.

---

## Phase 6: User Story 5 - Read the dashboard offline (Priority: P2)

**Goal**: Each section is kept in the offline copy and shown at once, stale on its own, erased with the
store.

**Independent Test**: Load online, make the fake unreachable, reload: the sections show from the copy
with `staleSince`; a relaunch reads them back; a 404 for the vault erases its sections; the V2 store
migrates.

### Tests for User Story 5

- [X] T026 [P] [US5] Add a V2 → V3 case to `MonicaTests/Data/Offline/OfflineMigrationTests.swift`: a V2 store with vaults opens as V3 with its vaults intact and no dashboard section
- [X] T027 [P] [US5] Add the copy part to `MonicaTests/Data/Dashboard/DashboardRepositoryTests.swift`: a section answered is kept as one data-model.md `CachedDashboardSection` (`vaultID`, `kind`, `count`, `entries`, `syncedAt`, `syncState` `.synced`, `serverID` nil) and replaced, not duplicated, on the next answer; a failed section leaves its row; `cachedSection(vaultID:kind:)` returns `Cached<DashboardSection>` with `syncedAt`; undecodable `entries` read as absent; `PersonEntry.hasPhoto` kept but no address; `forget(vaultID:)` deletes the vault's rows; the store erased by `OfflineCopy.erase()` holds none
- [X] T028 [P] [US5] Add offline cases to `MonicaTests/Vaults/DashboardViewModelTests.swift`: copy shown at once before the instance answers; instance unreachable → every section from the copy with its `staleSince` and `state.staleSince` the oldest; one section failing with a copy → that one stale, the others fresh; no copy → `failed`; vault 404 → the vault's sections forgotten; relative days computed from a later today give new wording

### Implementation for User Story 5

- [X] T029 [US5] Add `OfflineSchemaV3` with `CachedDashboardSection` (data-model.md "Offline copy: schema V3"), the V2 → V3 lightweight stage and the aliases in `Monica/Data/Offline/OfflineSchema.swift`; make T026 pass
- [X] T030 [US5] Keep and read sections in `Monica/Data/Dashboard/DashboardRepository.swift`: write on each answer (fetch by `vaultID` + `kind`, update or insert), `cachedSection(vaultID:kind:)`, `forget(vaultID:)`; make T027 pass
- [X] T031 [US5] In `Monica/Vaults/DashboardViewModel.swift` `load()` and `retry(_:)`: show each copy at once (keeping a stale date already shown), fall back to it with `syncedAt` on failure, call `forget(vaultID:)` on the vault's 404; make T028 pass
- [X] T032 [P] [US5] Add offline previews (all stale, one stale) to `Monica/Vaults/DashboardScreen+Previews.swift`

**Checkpoint**: the dashboard reads offline.

---

## Phase 7: User Story 4 - The vault's tabs, as they will be (Priority: P3)

**Goal**: Floating tab bar with Dashboard selected and People, Things, Knowledge and Add contact
disabled.

**Independent Test**: By hand and in previews: four tabs, Dashboard selected, the others and the add
button dimmed and inert; the last section scrolls clear of the bar; VoiceOver reads tab, selected,
dimmed.

- [X] T033 [US4] Draw the tab bar in `Monica/Vaults/DashboardScreen.swift` as a `safeAreaInset(edge: .bottom)` (research.md R9; contracts/ui.md "Layout", "VoiceOver", "Sizes"): `floatingCapsule()` holding four buttons (`house`, `person.2`, `key`, `book`), Dashboard `.isSelected`, others `.disabled(true)`, container `.isTabBar`, labels hidden at accessibility sizes with `accessibilityShowsLargeContentViewer`; beside it a disabled `floatingCircle()` "Add contact" button (`plus`)

**Checkpoint**: the screen has the design's full chrome.

---

## Phase 8: Polish & Cross-Cutting Concerns

- [X] T034 [P] Update `docs/architecture.md` (schema V3, `DashboardRepository`, sections cached as JSON rows, `Contacts/FaceView.swift`) and `specs/004-offline-reading/contracts/offline-copy.md` (the new model in the erased store)
- [X] T035 [P] Add the feature to `docs/FEATURES.md` with the `feature-documentator` skill
- [X] T036 Run the `accessibility-reviewer` agent on the changed screens and fix what it finds
- [X] T037 Run the definition of done: `xcodegen generate && swiftformat . && swiftlint --strict`, the unit tests with the result bundle, `scripts/check-coverage.sh build/unit-tests.xcresult` (≥ 80%)
- [ ] T038 Check by hand on a simulator following `specs/006-vault-dashboard/quickstart.md` "By hand" (fake instance and a real one), Accessibility Inspector audit in light and dark, VoiceOver; take screenshots with the `take-screenshot` skill for the pull request

---

## Dependencies & Execution Order

- **Setup (T001)** → **Foundational (T002–T008)** → user stories.
- **US1 (T009–T017)** first: every other story extends its view model and screen.
- **US2, US3, US5** depend only on US1 and touch mostly different parts (folds; top bar and route;
  repository copy and schema). They share `DashboardViewModel.swift`,
  `DashboardViewModelTests.swift` and `DashboardScreen.swift`, so run them one after the other.
- **US4 (T033)** depends on US1 and on `floatingCapsule()` (T023, US3).
- **Polish (T034–T038)** last.

Within a story: tests, then the code that makes them pass, then views and previews.

## Parallel Opportunities

- Foundational: T002, T004, T006, T007 and T008 touch different files; T003 after T002, T005 after T004.
- US1: T009 and T010 together; T014 and T017 alongside T011–T013.
- US5: T026, T027, T028 together; T032 alongside T029–T031.
- Polish: T034 and T035 together.

```text
# US1 tests at once
T009 DashboardRepositoryTests (online)   T010 DashboardViewModelTests
# then
T011 DashboardRepository → T012 DashboardUiState → T013 DashboardViewModel → T015 screen → T016 wiring
T014 DashboardSectionView and T017 previews in parallel
```

## Implementation Strategy

1. **MVP**: Setup, Foundational, US1. The dashboard shows the web's four sections online, already
   useful and shippable behind the existing vault list.
2. **US2 + US3**: folding and switching vaults: the design's interactions.
3. **US5**: offline reading, required by the constitution before the pull request is merged.
4. **US4**: the tab bar, completing the design's chrome.
5. **Polish**: docs, accessibility review, definition of done, check by hand, screenshots.

One pull request for the whole feature: principle VIII makes US5 a merge condition, not a follow-up.
