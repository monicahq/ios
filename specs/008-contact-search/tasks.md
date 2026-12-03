---
description: "Task list for Contact Search"
---

# Tasks: Contact Search

**Input**: Design documents from `specs/008-contact-search/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/monica-api.md, contracts/ui.md

**Tests**: Required. Constitution Principle III says every view model, repository and non-UI type is
unit tested in the same change (Swift Testing, fakes, no real delays). Principle IV rules out UI
tests. Test tasks come before the code they cover.

**Organization**: Grouped by user story (spec.md: US1 P1, US2 P2, US3 P3).

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: the user story it serves (US1, US2, US3)

---

## Phase 1: Setup

**Purpose**: the folders and the strings every phase uses

- [X] T001 Create the folders `Monica/Search/`, `Monica/Data/Search/`, `MonicaTests/Search/` and `MonicaTests/Data/Search/`, and run `xcodegen generate` so the project picks them up
- [X] T002 Add every key of research.md R15 to `Monica/Resources/Localizable.xcstrings` in English and French, copying French from `../monica/lang/fr_FR.json` where the web has the text (including `search_unavailable_body`). Make `search_count_vault %lld %@` and `search_count_account %lld %@` plural variations in both languages, and use the singular "Archivé" for `search_archived`

---

## Phase 2: Foundational (blocking)

**Purpose**: the domain values, the decoding, the request and the fake instance that every story uses

**⚠️ CRITICAL**: no story starts before this phase is done

### Tests first

- [X] T003 [P] Write `MonicaTests/Search/SearchTextTests.swift` covering `searchWords` (spaces, tabs, empties), `isLongEnough` ("d", " d ", "d.", "dw", "42", "é1"), `matchesEveryWord` (any order, case and accents ignored, a missing word fails) and `highlighted` (bold runs on every occurrence of every word, "elodie" bolds "Élodie", no run without a match, original text unchanged)
- [X] T004 [P] Write `MonicaTests/Data/Search/SearchDecodingTests.swift` for the answer of contracts/monica-api.md: a full answer, empty `data`, `matched` null, `excerpt` null, a non-`contact` result skipped, a non-`people` group ignored, unknown fields ignored, a missing `id` failing
- [X] T005 [P] Write `MonicaTests/Data/Search/SearchRepositoryTests.swift` against `FakeMonica`: the exact path and query items (`group=people`, `per_page=25`, `scope`, `page`, trimmed query, `+` sent as `%2B`, vault id percent-encoded), `nextPage` and `total` read, 403 → `.failed(.notAllowed)`, 404 → `.notFound`, 422 → `.invalid`, 503 → `.failed(.unavailable)`, network failure → `.failed(.unreachable)`, and nothing written to the offline copy after an answer
- [X] T006 [P] Add 503 cases to `MonicaTests/Data/ApiErrorTests.swift` (`decoded()` → `.failed(.unavailable)`), and to the `SessionManager` tests in `MonicaTests/Auth/` (`authorizedGet` → `.unavailable`), plus a check that `AuthError.unavailable.isNetwork` is false and that its message is `auth_error_unavailable`

### Implementation

- [X] T007 Add `case unavailable` to `AuthError` with message `auth_error_unavailable` in `Monica/Auth/AuthError.swift`. Map status 503 to it in `Response.decoded()` in `Monica/Data/ApiError.swift` and in `SessionManager.authorizedGet` in `Monica/Auth/SessionManager.swift` (research.md R5). Fix any exhaustive `switch` on `AuthError` the compiler points to
- [X] T008 [P] Create `Monica/Search/SearchText.swift` with `searchWords`, `isLongEnough`, `matchesEveryWord` and `highlighted(_:words:) -> AttributedString` (bold via `inlinePresentationIntent = .stronglyEmphasized`, ranges from `range(of:options: [.caseInsensitive, .diacriticInsensitive])`), as research.md R6 describes
- [X] T009 [P] Create `Monica/Data/Search/Search.swift` with `SearchScope` (data-model.md `SearchScope`, raw value = API `scope`), `PersonFound` and `Match` (data-model.md `PersonFound.id`, `.name`, `.vaultID`, `.vaultName`, `.isArchived`, `.matched`, and `Match.label`, `Match.excerpt`), and `SearchPage` (data-model.md `SearchPage.people`, `.total`, `.nextPage`)
- [X] T010 Create `Monica/Data/Search/SearchResource.swift`: `Decodable` types for the answer (data-model.md "Decoding"), keeping only the `people` group and `type == "contact"` results, and turning them into a `SearchPage`; empty `data` → `SearchPage(people: [], total: 0, nextPage: nil)`
- [X] T011 Create `Monica/Data/Search/SearchRepository.swift`: a `@MainActor final class` with `people(vaultID:query:scope:page:) async throws(ApiError) -> SearchPage`, building the request of contracts/monica-api.md and reading it through `sessionManager.authorized` and `decoded()`, the same way `ContactRepository.page` does (`perPage = 25`, `longestQuery = 255`). It keeps nothing
- [X] T012 Add `isArchived` to `FakeMonica.Contact` in `Monica/Debug/FakeMonica+Contacts.swift`, `searchUnavailable` to `FakeMonica.Settings` in `Monica/Debug/FakeMonica.swift`, and create `Monica/Debug/FakeMonica+Search.swift` answering `GET /api/v1/vaults/{v}/search` as contracts/monica-api.md "Fake instance" describes (name match → `matched` null, column match → label and value, every vault for `scope=account`, 25 a page with `next_page`, 422 under two letters or digits, 503 when `searchUnavailable`). Hook it into the fake's router next to the contacts route
- [X] T013 Build `SearchRepository` in `Monica/MonicaApp.swift` and pass it to `RootView` in `Monica/RootView.swift` (stored, not yet used)

**Checkpoint**: T003–T006 pass; the app builds.

---

## Phase 3: User Story 1 - Find a contact from anything written on them (P1) 🎯 MVP

**Goal**: the dashboard's search button opens the Search screen; typing finds people online, with
where the words were found, in bold, paged.

**Independent test**: in a vault where Dwight's employer is "Schrute Farms", search "farms" → Dwight
with "Employer · Schrute Farms"; "dwight" → no second line (spec US1).

### Tests first

- [X] T014 [P] [US1] Write `MonicaTests/Search/SearchUiStateTests.swift` covering `words`, `hasMore` (only `found` with a `nextPage`, no `pageFailed`, not loading), `countLine` (singular and plural, vault scope, trimmed query), `nothingHint` for the vault scope, and `announcement` for `idle`, `tooShort`, `found` and `nothing` (data-model.md "Derived values")
- [X] T015 [P] [US1] Add `rowLabel` cases to `MonicaTests/Search/SearchTextTests.swift`: name only; archived; found with label and excerpt; label only; with a vault name (research.md R11)
- [X] T016 [US1] Write `MonicaTests/Search/SearchViewModelTests.swift` (with `MonicaTests/Search/Harness+Search.swift` building the view model on `FakeMonica` with a no-op `pause`, as `Harness+People.swift` does). Cover:
  - the start state: `idle`, `.vault`
  - `setQuery` to empty → `idle`, too short → `tooShort` with no request, a long-enough text → `searching` then `found`
  - a text over 255 characters capped (data-model.md `SearchUiState.query`)
  - fast typing asking once, and an older answer dropped (a delayed fake answer overtaken by a newer text)
  - `searchNow()` asking without the pause
  - refining a search keeps the rows with `isSearching` true
  - `nothing`; 422 → `tooShort`; 403/404/429 → `failed` and `tryAgain()`
  - `sessionEnded` leaving the state unchanged
  - `loadMore` appending page 2 without duplicates and doing nothing without `nextPage`; a failed page → `pageFailed` with the rows kept, then `retryPage()`
- [X] T017 [P] [US1] Add to `MonicaTests/Vaults/VaultDestinationTests.swift`: a path holding a vault then its search; switching vaults from the vault resetting the path to `[.vault(next)]`

### Implementation

- [X] T018 [P] [US1] Add `rowLabel(name:isArchived:vaultName:matched:) -> String` to `Monica/Search/SearchText.swift` using `search_archived`, `search_row_vault`, `search_row_found` and `search_row_found_label`
- [X] T019 [US1] Create `Monica/Search/SearchUiState.swift` with `SearchUiState` and `SearchPhase` exactly as data-model.md "View state" lists them (`SearchUiState.vaultID`, `.query`, `.scope`, `.phase`, `.isSearching`, `.isLoadingMore`, `.pageFailed`) and the derived `words`, `hasMore`, `showsVault`, `countLine`, `nothingHint` and `announcement`. The `offline`, `needsConnection`, `unavailable` and `failed` announcements can return their texts already, since the strings exist from T002
- [X] T020 [US1] Create `Monica/Search/SearchViewModel.swift`, an `@MainActor @Observable final class` with `init(vaultID:search:contacts:vaults:pause:)`. Implement:
  - `setQuery`, `searchNow`, `select(_:)`, `tryAgain`, `loadMore` and `retryPage`, plus `searchFinished()` for tests
  - the debounce with `PeopleViewModel.searchPause`, the cancelled `Task` and the `generation` check (research.md R3)
  - the transitions table of data-model.md for the online answers
  - for now, `unreachable`/`timeout` → `failed(error)`; US2 replaces this
- [X] T021 [P] [US1] Create `Monica/Search/SearchRowView.swift` as contracts/ui.md "A row" describes:
  - `FaceView(face: Face(id:name:), photo: nil, size: 40)`, hidden from VoiceOver
  - the name and the second line through `highlighted`, the "Archived" capsule with a border, and the vault line when `showsVault`
  - one accessibility element labelled with `rowLabel`, with no button trait
  - a layout for accessibility text sizes
- [X] T022 [US1] Create `Monica/Search/SearchScreen.swift` with:
  - `SearchRoute`, which owns the view model and posts `state.announcement` on change
  - a stateless `SearchScreen(state:onQuery:onSubmit:onScope:onTryAgain:onLoadMore:onRetryPage:)` laid out as contracts/ui.md describes
  - the bar: `.toolbar(.visible, for: .navigationBar)`, large title `search_title`, and `.searchable(text:isPresented:placement: .navigationBarDrawer(displayMode: .always), prompt:)` presented on appear, with the field labelled `search_field_label`
  - input handling: `.onSubmit(of: .search)`, `.scrollDismissesKeyboard(.immediately)` and `.autocorrectionDisabled()`
  - the segmented `Picker` in a top `safeAreaInset`, labelled `search_scope_label`
  - a `List` with the count line header and rows, `loadMore` when one of the last five rows appears, and a Try Again row for `pageFailed`
  - `ContentUnavailableView` for `idle`, `tooShort`, `searching`, `nothing` and `failed` (research.md R8–R10, R12)
- [X] T023 [US1] Add `SearchDestination(vaultID:)` and `enum VaultsDestination { case vault(VaultDestination), search(SearchDestination) }` in `Monica/Vaults/VaultRoute.swift`, and give `VaultRoute` and `DashboardRoute` an `onSearch` closure (research.md R7)
- [X] T024 [US1] In `Monica/Vaults/VaultTopBarView.swift`, give `VaultTopBarButton` an optional `action`: nil keeps today's disabled button. In `Monica/Vaults/DashboardScreen.swift`, pass `onSearch` to the magnifying-glass button so it is enabled
- [X] T025 [US1] In `Monica/Vaults/VaultsScreen.swift`:
  - change `path` to `[VaultsDestination]` and wrap the existing appends as `.vault(...)`
  - keep the switching (`path = [.vault(next)]`) and `onAllVaults`
  - make `onSearch` append `.search(SearchDestination(vaultID:))`
  - add a `navigationDestination` for `.search` building `SearchRoute` from a new `makeSearch` closure
- [X] T026 [US1] Pass `makeSearch` from `Monica/RootView.swift` to `VaultsRoute`, building `SearchViewModel(vaultID:search:contacts:vaults:)` from the repositories
- [X] T027 [P] [US1] Create `Monica/Search/SearchScreen+Previews.swift` with previews of `idle`, `tooShort`, `searching`, `found` (with archived, a matched label with and without excerpt, a page loading, a page failed) and `nothing`, in light, dark, `.accessibility5` and French

**Checkpoint**: T014–T017 pass; on the simulator the search button opens the screen and finds Dwight (quickstart.md, steps 1–3 and 7).

---

## Phase 4: User Story 2 - Search offline, and when the instance cannot answer (P2)

**Goal**: with no network, search the people kept by People with a partial-results notice. A 503 shows the web's "Search is unavailable right now".

**Independent test**: People opened online, then offline: "pam" finds Pam under the notice; "farms" says nobody kept matches; Try Again online shows Dwight; a 503 shows the web's notice (spec US2).

### Tests first

- [X] T028 [P] [US2] Add `keptPeople(vaultID:)` cases to `MonicaTests/Data/Contacts/ContactRepositoryTests.swift`:
  - nil when no list was ever kept
  - a contact listed by Everybody and Favourites returned once
  - only the vault's contacts for a vault id, and every vault's for nil
  - `updatedAt` = the oldest `Freshness` of the lists read
  - nothing written
- [X] T029 [P] [US2] Add `offlineMatches` cases to `MonicaTests/Search/SearchTextTests.swift`:
  - every word in the name, nickname or detail, in any order, ignoring accents
  - no match
  - sorting by name
  - the vault name from the given map, and empty when it is unknown
  - `matched` always nil and `isArchived` false
- [X] T030 [US2] Add to `MonicaTests/Search/SearchViewModelTests.swift`:
  - unreachable with a kept copy → `offline(people, since)` with the copy's date
  - an offline search with no match → `offline([], since)`
  - unreachable with no copy → `needsConnection`, text kept
  - timeout behaving like unreachable
  - 503 → `unavailable`
  - `tryAgain()` back online replacing `offline` with `found`
  - a page failing on the network while scrolling online keeping the rows (`pageFailed`) without switching to offline
  - any non-network error never reading the copy
- [X] T031 [P] [US2] Add to `MonicaTests/Search/SearchUiStateTests.swift`: `announcement` for `offline` (notice, and the no-match line when empty), `needsConnection`, `unavailable` and `failed`

### Implementation

- [X] T032 [P] [US2] Add `KeptPerson` (data-model.md `KeptPerson.vaultID`, `KeptPerson.row`) to `Monica/Data/Contacts/Contact.swift`, and `keptPeople(vaultID: String?) -> Cached<[KeptPerson]>?` to `Monica/Data/Contacts/ContactRepository.swift`, reading `CachedContact` (one per contact) and the oldest `Freshness` whose kind starts with `contacts:<vault>:` for the vaults read (research.md R4). It does not write
- [X] T033 [P] [US2] Add `offlineMatches(_ kept: [KeptPerson], words: [String], vaultNames: [String: String]) -> [PersonFound]` to `Monica/Search/SearchText.swift`. It matches name, nickname and `detail` with `matchesEveryWord`, sorts with `localizedStandardCompare`, sets no `matched`, and sets `isArchived` false (data-model.md "Validation rules")
- [X] T034 [US2] In `Monica/Search/SearchViewModel.swift`:
  - on `.failed(e)` where `e.isNetwork`, read `contacts.keptPeople(vaultID: scope == .vault ? vaultID : nil)` and the vault names from `vaults.cachedVaults()`
  - set `offline(offlineMatches(...), since: updatedAt)`, or `needsConnection` when the copy is nil
  - map `.failed(.unavailable)` → `unavailable`
  - keep `loadMore` failures as `pageFailed`
- [X] T035 [US2] In `Monica/Search/SearchScreen.swift`, draw:
  - `offline`: the notice row (`icloud.slash` + `search_offline_notice` with `relativeTime`, inside a `TimelineView(.everyMinute)` as `StaleNoticeView` does), then the rows, or the no-match line with Try Again
  - `needsConnection`, `unavailable` and `failed`: `ContentUnavailableView` with Try Again (contracts/ui.md)
- [X] T036 [P] [US2] Add previews of `offline` (with results, no match), `needsConnection` and `unavailable` to `Monica/Search/SearchScreen+Previews.swift`, in light, dark, `.accessibility5` and French

**Checkpoint**: T028–T031 pass; quickstart.md steps 5–6 behave as described.

---

## Phase 5: User Story 3 - Search every vault (P3)

**Goal**: "Every vault" searches the whole account and shows each person's vault.

**Independent test**: Pam in "Family", searching from "Work": nothing in this vault; "Every vault" → Pam with "Family" (spec US3).

### Tests first

- [X] T037 [P] [US3] Add to `MonicaTests/Search/SearchViewModelTests.swift`:
  - `select(.account)` asking again at once with `scope=account` for the current text
  - `select` on the same scope doing nothing
  - an empty text asking nothing
  - the offline account scope reading every vault's copy
- [X] T038 [P] [US3] Add to `MonicaTests/Search/SearchUiStateTests.swift`: `showsVault` true only for `.account`, `countLine` "in every vault", `nothingHint` for the account scope
- [X] T039 [P] [US3] Add account-scope cases to `MonicaTests/Data/Search/SearchRepositoryTests.swift`: `scope=account` sent, and people from two vaults with their vault names

### Implementation

- [X] T040 [US3] Make sure in `Monica/Search/SearchViewModel.swift` that `select(_:)` cancels any pending pause and asks at once when the text is long enough (and keeps `idle`/`tooShort` otherwise)
- [X] T041 [US3] Show the vault line in `Monica/Search/SearchRowView.swift` when `state.showsVault` (online and offline). Pass it from `Monica/Search/SearchScreen.swift`
- [X] T042 [P] [US3] Add previews of "Every vault" results and its empty state to `Monica/Search/SearchScreen+Previews.swift`

**Checkpoint**: T037–T039 pass; quickstart.md step 4 behaves as described.

---

## Phase 6: Polish & cross-cutting

- [X] T043 [P] Update `docs/architecture.md` with `SearchRepository` (nothing kept, the server-search exception), `AuthError.unavailable` and `VaultsDestination`
- [X] T044 [P] Add the feature to `docs/FEATURES.md` with the `feature-documentator` skill
- [X] T045 Run the `accessibility-reviewer` agent on the change and fix what it reports in `Monica/Search/` and `Monica/Vaults/`
- [X] T046 Run the `definition-of-done` checks:
  - `xcodegen generate && swiftformat . && swiftlint --strict`
  - the `MonicaTests` run into `build/unit-tests.xcresult`
  - `scripts/check-coverage.sh build/unit-tests.xcresult` (≥ 80%)
  - `LocalizationParityTests` green
- [ ] T047 Check by hand on the iPhone 17 simulator (iOS 26.1), following quickstart.md:
  - steps 1–8
  - the Accessibility Inspector audit in light and dark
  - VoiceOver: rows, announcements, the segmented control
  - the largest accessibility text size, and French
  - then reinstall and relaunch the app
- [ ] T048 Take the pull request's screenshots with the `take-screenshot` skill (idle, results, every vault, offline, unavailable)

---

## Dependencies & execution order

- **Setup (T001–T002)** → **Foundational (T003–T013)** → stories.
- **US1 (T014–T027)** depends on Foundational only. It is the MVP.
- **US2 (T028–T036)** depends on US1's view model and screen (T019–T022): it replaces the
  network-error branch and adds phases to the same files.
- **US3 (T037–T042)** depends on US1. It can run alongside US2, except for the shared files
  `SearchViewModel.swift`, `SearchScreen.swift` and `SearchScreen+Previews.swift`, which are edited
  one after the other.
- **Polish (T043–T048)** comes after the stories delivered.
- Within each phase, tests come first and must fail, then the implementation makes them pass.

### Within a story

- Models and pure functions before the view model, the view model before the screen, the screen
  before navigation and wiring.

## Parallel examples

- **Foundational**: T003, T004, T005 and T006 together, then T008 and T009 together (T010 needs
  T009; T011 needs T010).
- **US1**: T014, T015 and T017 together. T018 and T021 alongside T019 once the tests exist. T027
  once T022 builds.
- **US2**: T028, T029 and T031 together, then T032 and T033 together, before T034.
- **US3**: T037, T038 and T039 together.

## Implementation strategy

1. **MVP**: Setup, Foundational, then US1. Stop and check on the simulator (quickstart.md, steps
   1–3 and 7). This alone delivers searching by a detail online.
2. **US2**: offline search and the unavailable state, which also brings the 503 message to every
   screen through Foundational's T007.
3. **US3**: every vault.
4. **Polish**: docs, accessibility review, definition of done, the check by hand, screenshots. Then
   one pull request (`commits` skill).
