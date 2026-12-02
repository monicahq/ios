---
description: "Task list for People (the contacts of a vault)"
---

# Tasks: People (the contacts of a vault)

**Input**: Design documents from `specs/007-contacts-list/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/monica-api.md,
contracts/ui.md, quickstart.md

**Tests**: Required by the constitution (principle III): every repository, view model and non-UI type
gets Swift Testing tests in `MonicaTests`, against `FakeMonica` and temporary stores. Test tasks come
before the code they cover. No UI tests (principle IV): every screen state is asserted on
`PeopleUiState`, and drawn in previews.

**Organization**: Tasks are grouped by user story, in priority order (US1, US2 P1; US3, US4, US6 P2;
US5 P3). Story numbers are the spec's.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: The user story the task belongs to (US1 to US6)

---

## Phase 1: Setup

**Purpose**: Start from a project that builds.

- [X] T001 Run `xcodegen generate` and the unit tests once on branch `2026-12-02-contacts-list` (main at `2b6accf`, dashboard merged) to confirm a green start (see `CLAUDE.md`, "Before considering a change done")

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The contact values and their decoding, the shared page type, the pure functions, the fake
instance's contacts route, the shared vault chrome and the strings every story uses.

**⚠️ CRITICAL**: No user story work can begin until this phase is complete.

- [X] T002 Move `DashboardPage` and `Lossy` from `Monica/Data/Dashboard/Dashboard.swift` to `Monica/Data/ApiPage.swift`, renaming `DashboardPage` to `ApiPage` (it also reads `meta.page`), and `ContactResource` / `ContactAttributes` to `Monica/Data/Contacts/ContactResource.swift`, with no change in behaviour; update `DashboardRepository` and the dashboard tests; `xcodegen generate`; the existing tests stay green
- [X] T003 [P] Write `MonicaTests/Data/Contacts/ContactDecodingTests.swift`: a contacts page (contracts/monica-api.md, "Response read") maps to data-model.md `ContactRow.id`, `.name` (empty → "Unnamed contact"), `.nickname`, `.isFavourite`, `.isPartial`, `.isMe` (each absent → false/nil), `.detail` (via `secondLine`), `.lastSpoke` (seconds → UTC `Day`, null → nil), `.hasPhoto`; `meta.total` and `meta.page` give `ContactPage.total` and `.page`; a row without `id` is dropped; the dashboard's `PersonEntry` still decodes from the same resource
- [X] T004 [P] Write `MonicaTests/Data/Contacts/ContactTests.swift`: `secondLine(columns:isPartial:)` takes the first value of the first column holding one, skips `last-spoke`, gives nil when none, "Partial contact" alone or "Partial contact · value" for a partial contact (research.md R3); `indexLetter(of:locale:)` gives "E" for "Élodie", "B" for "ben", "#" for "2Pac", "" and "!"; a kana first letter is kept (R5); `ContactFilter` maps to `all`, `favourites`, `names-only` (data-model.md `ContactFilter`)
- [X] T005 Create `Monica/Data/Contacts/Contact.swift` with `ContactFilter`, `ContactRow` (with `face(vaultID:base:)`), `ContactPage`, `secondLine(columns:isPartial:)`, `indexLetter(of:locale:)` (data-model.md "Domain values"), and add the optional fields and `columns` to `ContactResource` in `Monica/Data/Contacts/ContactResource.swift` with a `row` mapping; make T003 and T004 pass
- [X] T006 [P] Write tests for `shortElapsed(_:today:locale:)` in `MonicaTests/Offline/RelativeTimeTests.swift`: English and French for today, 3 days, 2 weeks, 1 month, 1 year ago ("Today", "3d", "2w", "1mo", "1y"; French as Foundation abbreviates), with the same rounding as `relativeDay` (research.md R4)
- [X] T007 Add `shortElapsed(_:today:locale:)` to `Monica/Offline/RelativeTime.swift` (`DateComponentsFormatter`, `.abbreviated`, one unit; "Today" from `RelativeDateTimeFormatter` `.named`); make T006 pass
- [X] T008 [P] Create `Monica/Debug/FakeMonica+Contacts.swift` and route `GET …/contacts` to it from `Monica/Debug/FakeMonica.swift`, moving the contacts route and `Contact` settings out of `Monica/Debug/FakeMonica+Dashboard.swift`: contacts gain `nickname`, `isPartial`, `isMe`, `lastInteractionAt`, `columns`; the route honours `filter=all|favourites|names-only` (partial contacts only in `names-only`), `query` (name and nickname, case and accents ignored), `sort=name|last-viewed`, `direction`, `page`, `per_page` (1…100), with `meta.page`, `meta.per_page`, `meta.total`; fill the `personal` vault with the design's people (`People.dc.html`: 25 people, three partial, three favourites, "Regis Freyd" as me) plus a vault of 150 generated people; the dashboard tests stay green
- [X] T009 [P] Extract the top bar of `Monica/Vaults/DashboardScreen.swift` (account button, vault menu, trailing round button) into `Monica/Vaults/VaultTopBarView.swift`, taking the vault, the vaults, the closures and the trailing button as a view (research.md R9); the dashboard passes its disabled search; no visible change
- [X] T010 [P] Rename `Monica/Vaults/DashboardTabBarView.swift` to `Monica/Vaults/VaultTabBarView.swift`, taking `selection: VaultTab` and `onSelect: (VaultTab) -> Void`; Dashboard and People enabled (People selected when chosen), Things, Knowledge and the add button still disabled (research.md R8, R12); `VaultTab` (`dashboard`, `people`) declared in `Monica/Vaults/VaultRoute.swift`
- [X] T011 [P] Add the keys of contracts/ui.md "Wording" in English and French to `Monica/Resources/Localizable.xcstrings` (web words from `../monica/lang/en.json` and `fr_FR.json`), and change `dashboard_add_contact` to "Add somebody" / "Ajouter quelqu'un"; `MonicaTests/LocalizationParityTests.swift` must pass
- [X] T012 [P] Give `Monica/Contacts/FaceView.swift` a `size` parameter (default the current 32 pt, scaled and capped as today), so People rows draw 40 pt faces

**Checkpoint**: contacts decode with their second line and last spoke, the fake instance answers every
filter, search and page, the vault chrome is shared, texts exist.

---

## Phase 3: User Story 1 - See everybody in a vault (Priority: P1) 🎯 MVP

**Goal**: The People tab shows the vault's people in the instance's order, grouped by letter in
rounded cards, with face, name, star, "Me", second line and last spoke, loading 100 more as the
person scrolls.

**Independent Test**: With the 150-person fake vault, open People: the first 100 show grouped by
letter; scrolling loads the remaining 50; a vault with nobody says "Nobody here yet".

### Tests for User Story 1

- [X] T013 [P] [US1] Write `MonicaTests/Data/Contacts/ContactRepositoryTests.swift` (requests part): `page(vaultID:filter:query:page:)` sends contracts/monica-api.md's request (`filter=all`, `sort=name`, `per_page=100`, `page=n`, no `query` when empty, the vault id percent-encoded), answers `ContactPage` rows and `total`; 404 → `.notFound`; a connection failure → `.failed`
- [X] T014 [P] [US1] Write `MonicaTests/People/PeopleViewModelTests.swift` (list part) and the derived values of data-model.md "View state": `load()` goes `.loading` → `.loaded(rows, total, staleSince: nil)`; `groups` puts consecutive rows sharing a letter together and keeps the instance's order (a letter may come back); `letters` lists each letter once; `empty == .nobody` for an empty answer; `hasMore` while rows < total; `loadMore()` appends page 2, does nothing while a page is on its way or when all are loaded; a failing page 2 keeps the rows and sets `pageFailed`, `retryPage()` loads it; no copy and a failing page 1 → `.failed` with `tryAgain()`; a 404 → vault `.notFound`; session ends change nothing; `face(of:)` has a photo address only for a row with a photo in the instance's answer; `loadAvatar(for:)` stores bytes by address once

### Implementation for User Story 1

- [X] T015 [US1] Create `Monica/Data/Contacts/ContactRepository.swift` with `page(vaultID:filter:query:page:) async throws(ApiError) -> ContactPage` and `instanceBase` (as `DashboardRepository`); no copy yet; make T013 pass
- [X] T016 [US1] Create `Monica/People/PeopleUiState.swift` (`PeopleUiState`, `ListState`, `LetterGroup`, `EmptyState`, derived `groups`, `letters`, `empty`, `hasMore`, `staleSince`, `face(of:)`; data-model.md "View state") and `Monica/People/PeopleViewModel.swift` (`load`, `loadMore`, `retryPage`, `tryAgain`, `loadAvatar(for:)`; vault and vaults read from `VaultRepository.cachedVault` / `cachedVaults`); make T014 pass
- [X] T017 [US1] Create `Monica/People/PeopleRowView.swift` (contracts/ui.md "Layout": 40 pt `FaceView`, name, star, "Me", second line, `shortElapsed` or "—", minimum height 62; one VoiceOver element with the spoken label of contracts/ui.md "VoiceOver", not a button; wraps at accessibility sizes)
- [X] T018 [US1] Create `Monica/People/PeopleScreen.swift`: `PeopleRoute` (owns the view model, `.task { load() }`) and the stateless `PeopleScreen`: `List` `.insetGrouped` on `groupedPage`, a first section with the "People" title (header trait) and the stale notice, one `Section` per `LetterGroup` (letter header with header trait), the row five from the end calling `loadMore`, a "Try again" row when `pageFailed`, the empty and failed states, `VaultTopBarView` on top with a disabled "More" button (`ellipsis`, "More actions for people"), escape action back to the vaults (contracts/ui.md)
- [X] T019 [US1] Create `Monica/Vaults/VaultRoute.swift`: owns `@State tab`, the `DashboardRoute` always built and the `PeopleRoute` built at first selection then kept, the screen not shown kept with `opacity(0)`, `allowsHitTesting(false)`, `accessibilityHidden(true)`, and `VaultTabBarView` as the bottom inset (research.md R8); remove the tab bar from `DashboardScreen`; `VaultDestination` gains `tab` and shows `VaultRoute` in `Monica/Vaults/VaultsScreen.swift`; `Monica/RootView.swift` makes the `PeopleViewModel` with a `ContactRepository`
- [X] T020 [P] [US1] Create `Monica/People/PeopleScreen+Previews.swift`: loaded (the design's people), loading, failed, nobody, more pages, page failed, stale; light, dark, largest accessibility size

**Checkpoint**: People lists everybody, page by page, reached from the tab bar. MVP.

---

## Phase 4: User Story 2 - Find somebody (Priority: P1)

**Goal**: Typing narrows the list through the instance's search; no result says "No Results"; only
the latest search's answer shows.

**Independent Test**: In the fake `personal` vault, type "ross": Ross Geller only; "zzzz": "No
Results"; clear: everybody.

### Tests for User Story 2

- [X] T021 [P] [US2] Add to `MonicaTests/Data/Contacts/ContactRepositoryTests.swift`: a query is sent trimmed and percent-encoded, at most 255 characters
- [X] T022 [P] [US2] Add to `MonicaTests/People/PeopleViewModelTests.swift` (search part, `pause` injected as a no-op or a controllable continuation): `setQuery` updates `query` at once and loads page 1 with it after the pause; `empty == .noResults` for an empty answer with a query; clearing loads the list without query; a slow answer to "ro" arriving after "ross" is dropped; a new keystroke cancels the pending search; paging continues with the query

### Implementation for User Story 2

- [X] T023 [US2] Add the query to `ContactRepository.page` and `setQuery(_:)` with the injected `pause` (default `Task.sleep(for: .milliseconds(300))`) and latest-only rule to `Monica/People/PeopleViewModel.swift` (research.md R6); make T021 and T022 pass
- [X] T024 [US2] Add the capsule search field to the first section of `Monica/People/PeopleScreen.swift` (magnifying glass, placeholder "Search", label "Search names and nicknames", clear button, `.submitLabel(.search)`, at least 44 pt tall), the "No Results" state with its hint, and its VoiceOver announcement (contracts/ui.md); previews for searching and no results in `Monica/People/PeopleScreen+Previews.swift`

**Checkpoint**: People finds anybody by name or nickname.

---

## Phase 5: User Story 3 - Narrow to favourites or partial contacts (Priority: P2)

**Goal**: Everybody / Favourites / Partial, as the web's three filters, combined with search.

**Independent Test**: Favourites: only the three favourites, starred; Partial: only the three partial
contacts, "Partial contact" on their second line.

### Tests for User Story 3

- [X] T025 [P] [US3] Add to `MonicaTests/Data/Contacts/ContactRepositoryTests.swift`: each `ContactFilter` sends its `filter` value (data-model.md `ContactFilter`)
- [X] T026 [P] [US3] Add to `MonicaTests/People/PeopleViewModelTests.swift`: `filter` starts `.all`; `select(_:)` loads page 1 of that filter with the current query; an answer for a filter no longer selected is dropped; an empty filter gives `.nobody`

### Implementation for User Story 3

- [X] T027 [US3] Add `select(_:)` to `Monica/People/PeopleViewModel.swift` (research.md R7); make T025 and T026 pass
- [X] T028 [US3] Add the segmented `Picker` (Everybody, Favourites, Partial; label "Filter people") under the search field in `Monica/People/PeopleScreen.swift`; previews for Favourites and Partial

**Checkpoint**: the three filters match the web's.

---

## Phase 6: User Story 6 - Read the list offline (Priority: P2)

**Goal**: The people loaded online show at once and offline, with "Not up to date. Last updated…",
searchable by name; the copy is erased with the session.

**Independent Test**: Load People, scroll to the end, go offline (fake instance unreachable), relaunch
the repository on the same store: the same people show, stale; "ross" still finds Ross.

### Tests for User Story 6

- [X] T029 [P] [US6] Add to `MonicaTests/Data/Offline/OfflineMigrationTests.swift`: a store written with `OfflineSchemaV3` (vaults, faces, dashboard sections) opens with V4, keeping every row, with no `CachedContact`
- [X] T030 [P] [US6] Add to `MonicaTests/Data/Contacts/ContactRepositoryTests.swift` (copy part, data-model.md "Refresh rules"): page 1 of a filter is kept with positions 0…n-1 and its `Freshness` (`contacts:<vault>:<filter>`); a second page 1 drops this filter's rows no longer answered, deleting a row no filter holds; page 2 appends positions 100…; a contact in Everybody and Favourites is one `CachedContact` with two positions; a row with a change waiting is never overwritten nor deleted; a query writes nothing; `cachedContacts(vaultID:filter:)` answers rows in position order with their date, nil without `Freshness`; `forget(vaultID:)` deletes the vault's contacts and freshness only; every `CachedContact` carries the five sync fields (data-model.md `CachedContact.localID`, `.serverID`, `.syncState`, `.serverUpdatedAt`, `.syncedAt`)
- [X] T031 [P] [US6] Add to `MonicaTests/Data/Contacts/ContactTests.swift`: `matches(_:query:)` finds "elo" in "Élodie", "pammy" in the nickname "Pammy", and nothing for "zz" (research.md R6)
- [X] T032 [P] [US6] Add to `MonicaTests/People/PeopleViewModelTests.swift` (offline part): the copy shows at once, then the answer replaces it; a failing page 1 with a copy keeps it with `staleSince` = its date; a search offline narrows the copy with `matches` and shows stale; a filter offline shows that filter's copy; `face(of:)` has no photo address for a copy; a 404 calls `forget` on contacts too (and `DashboardViewModel`'s 404 forgets contacts as well)
- [X] T033 [P] [US6] Add to `MonicaTests/Auth/SessionManagerOfflineTests.swift`: `CachedContact` rows are gone after a log-out and after 30 days without contact. *Done instead in `ContactRepositoryTests` (log-out erase) and `OfflineCopyTests` (every model erased, `CachedContact` included).*

### Implementation for User Story 6

- [X] T034 [US6] Add `OfflineSchemaV4` with `CachedContact` (data-model.md `CachedContact`: sync fields, `vaultID`, the `ContactRow` values, `lastSpokeYear/Month/Day`, `allPosition`, `favouritePosition`, `partialPosition`), the lightweight stage V3 → V4 and the `OfflineSchema` / `CachedContact` aliases in `Monica/Data/Offline/OfflineSchema.swift`; make T029 pass
- [X] T035 [US6] Add the copy to `Monica/Data/Contacts/ContactRepository.swift`: keep after each answered page without query through `reconcile` (data-model.md "Refresh rules" 1 to 3), `cachedContacts(vaultID:filter:)`, `forget(vaultID:)`; add `matches(_:query:)` to `Monica/Data/Contacts/Contact.swift`; make T030, T031 and T033 pass
- [X] T036 [US6] Show the copy first, keep it stale on failure, search it offline and forget it on 404 in `Monica/People/PeopleViewModel.swift`; forget contacts with the dashboard on a vault 404 in `Monica/Vaults/DashboardViewModel.swift`; make T032 pass. *The dashboard part was left out on purpose: People forgets on its own 404, and a session end erases the whole copy.*
- [X] T037 [US6] Show `StaleNoticeView` and announce it in `Monica/People/PeopleScreen.swift` as the dashboard does; preview offline (stale, initials)

**Checkpoint**: People is readable offline and erased with the session.

---

## Phase 7: User Story 4 - Jump to a letter (Priority: P2)

**Goal**: The letter index on the right scrolls to a letter's card, by tap, drag or VoiceOver adjust.

**Independent Test**: In the 150-person vault, tap "R": the R section is at the top; with VoiceOver,
swipe up on the index: the next letter is spoken and shown.

### Tests for User Story 4

- [X] T038 [P] [US4] Add to `MonicaTests/People/PeopleViewModelTests.swift` (or a `PeopleUiState` test): `letters` follows the loaded rows, in order, each once; the letter after and before a given one (for the adjustable action) stops at the ends; `groups` ids stay stable when a page appends to the last group

### Implementation for User Story 4

- [X] T039 [US4] Add `nextLetter(after:)` / `previousLetter(before:)` to `Monica/People/PeopleUiState.swift`; make T038 pass
- [X] T040 [US4] Create `Monica/People/LetterIndexView.swift` (research.md R10, contracts/ui.md: `.caption2.weight(.semibold)`, tap and drag pick a letter, one adjustable "Index" element with the current letter as value, 44 pt wide strip, hidden at accessibility sizes and with no rows) and overlay it in `Monica/People/PeopleScreen.swift` driving a `ScrollViewReader` (no animation under Reduce Motion)

**Checkpoint**: any letter is one tap away.

---

## Phase 8: User Story 5 - The People screen's chrome, as it will be (Priority: P3)

**Goal**: Dashboard ↔ People work and keep their state; the vault menu keeps the tab; More, Things,
Knowledge and Add somebody show dimmed; rows do nothing.

**Independent Test**: People → Dashboard → People keeps filter and scroll; the vault menu opens
another vault on People; VoiceOver reads the dimmed controls.

### Tests for User Story 5

- [X] T041 [P] [US5] Add to `MonicaTests/Vaults/` a test of the pure rule choosing the destination when switching vault from a tab (`VaultDestination(id:tab:)` keeps the current tab; same vault does nothing; a vault opened from the list starts on Dashboard)

### Implementation for User Story 5

- [X] T042 [US5] Pass the current tab to `onSwitchVault` in `Monica/Vaults/VaultRoute.swift` and `Monica/Vaults/VaultsScreen.swift`, through the rule tested in T041; make T041 pass
- [X] T043 [US5] Check every inert control against contracts/ui.md "Behaviour" and "VoiceOver" (More, Things, Knowledge, Add somebody disabled and dimmed; rows not buttons; People tab enabled on the dashboard) in `Monica/Vaults/VaultTabBarView.swift`, `Monica/Vaults/VaultTopBarView.swift` and `Monica/People/PeopleRowView.swift`

**Checkpoint**: the vault has its final shape with two working tabs.

---

## Phase 9: Polish & Cross-Cutting Concerns

- [X] T044 [P] Update `docs/architecture.md` (schema V4 and `CachedContact`, `ContactRepository`, `VaultRoute` and the shared top and tab bars, the `People/` folder) and `docs/FEATURES.md` (follow the `feature-documentator` skill)
- [X] T045 Run the `accessibility-reviewer` agent on the change and fix its findings; Accessibility Inspector audit of every state in light and dark and at the largest accessibility size; VoiceOver pass by hand (quickstart.md, "By hand" 9). *Reviewer findings fixed (tab selection cue, wrapping rows, capped index, announcements, escape on `VaultRoute`, search trait, dark previews); the Inspector audit and VoiceOver pass by hand remain.*
- [X] T046 Run the `definition-of-done` skill: `xcodegen generate && swiftformat . && swiftlint --strict`, the unit tests and `scripts/check-coverage.sh` (≥ 80%)
- [ ] T047 Run quickstart.md "By hand" 1 to 8 on the simulator against the fake instance and the local Monica; reinstall and relaunch the app; take screenshots with the `take-screenshot` skill for the pull request

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: none.
- **Foundational (Phase 2)**: after Setup; T002 first (moves files the others touch), then T003–T012.
  T005 needs T003 and T004; T007 needs T006. Blocks every story.
- **US1 (Phase 3)**: after Foundational. MVP.
- **US2, US3 (Phases 4, 5)**: after US1 (they extend its repository, view model and screen); each
  independent of the other.
- **US6 (Phase 6)**: after US1; independent of US2 and US3, though offline search (T036) uses the
  query of US2 when present.
- **US4 (Phase 7)**: after US1.
- **US5 (Phase 8)**: after US1 (it needs `VaultRoute`).
- **Polish (Phase 9)**: after the stories wanted.

### Within Each User Story

- Tests first and failing, then the code that makes them pass.
- Repository → view model → screen → previews.

### Parallel Opportunities

- Phase 2: T003, T004, T006, T008, T009, T010, T011, T012 touch different files.
- US1: T013 and T014 together; T020 beside T017–T019 once the state exists.
- US6: T029–T033 together (five test files).
- After US1, US2/US3 (view model and screen are shared, so one at a time in those files), US4, US5 and
  US6's repository work can be split across people.

---

## Parallel Example: User Story 6

```text
Task: "T029 migration test V3 → V4 in MonicaTests/Data/Offline/OfflineMigrationTests.swift"
Task: "T030 copy rules in MonicaTests/Data/Contacts/ContactRepositoryTests.swift"
Task: "T031 matches in MonicaTests/Data/Contacts/ContactTests.swift"
Task: "T033 erasure in MonicaTests/Auth/SessionManagerOfflineTests.swift"
```

---

## Implementation Strategy

### MVP First (User Story 1)

1. Phase 1 and Phase 2.
2. Phase 3 (US1): the People tab lists everybody, page by page.
3. Stop and check with the fake instance and a local Monica.

### Incremental Delivery

1. US1 → US2 (search) → US3 (filters): the list is useful online.
2. US6 (offline): required by the constitution before the pull request.
3. US4 (index) → US5 (chrome checks) → Polish.

One pull request for the whole feature, as for earlier features; the phases are checkpoints, not
separate merges.
