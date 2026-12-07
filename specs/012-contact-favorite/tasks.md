---
description: "Tasks: mark a contact as a favourite from their page"
---

# Tasks: Mark a contact as a favourite from their page

**Input**: Design documents from `specs/012-contact-favorite/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/ (monica-api.md, ui.md), quickstart.md

**Tests**: required by the constitution (principle III, every repository and view model is unit
tested; principle IV, no UI tests). Write each test task before the code it covers and see it fail.

**Organization**: by user story (spec.md). US1 and US2 are both P1; US2 builds on US1's event.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: the user story it serves (US1, US2, US3)

---

## Phase 1: Setup

**Purpose**: nothing to install: no package, target or schema change (plan.md, Complexity Tracking).

- [X] T001 Run `xcodegen generate` and the unit tests once on the branch to start from green (commands in specs/012-contact-favorite/quickstart.md)

---

## Phase 2: Foundational (blocking prerequisites)

**Purpose**: the fake instance answers the new endpoint, so every story can be tested against it.

- [X] T002 Add `favourite` to `FakeMonica.ContactRoute` and answer `PUT /api/v1/vaults/{v}/contacts/{c}/favourite` in Monica/Debug/FakeMonica+ContactPage.swift as specs/012-contact-favorite/contracts/monica-api.md "Fake instance" says: auth check, 404 for an unknown vault or contact, `.notConnectedToInternet` when `failingContactRoutes` holds `.favourite`, 422 without a boolean `favourite`, otherwise rewrite `"is_favourite"` in the sheet's `contact` JSON (and the same id's `isFavourite` in `settings.contacts`) and answer 200 `{"data": <contact>}`; it needs `inout Settings`
- [X] T003 Route `PUT` requests under `/api/v1/vaults/{v}/contacts/{c}/favourite` to the handler of T002 inside `state.withLock` in Monica/Debug/FakeMonica+Vaults.swift (or wherever `contactPage(_:route:settings:)` is dispatched), before the `405` default
- [X] T004 Fake route tests in MonicaTests/Data/ContactPage/ContactPageRepositoryFavouriteTests.swift (new file, `@MainActor struct`, `Harness`): a PUT then a GET of the contact reads the new `is_favourite`; unknown contact answers 404; failing route fails offline

**Checkpoint**: the fake instance can mark and unmark a favourite.

---

## Phase 3: User Story 1 - Mark or unmark a favourite with the star (Priority: P1) 🎯 MVP

**Goal**: the star is always shown and a tap sets the opposite state on the instance, the star changing once confirmed.

**Independent Test**: on the page of a non-favourite, tap the outlined star: it fills, and the instance (web) has the mark; tap again: it is taken off (spec.md, US1).

### Tests for User Story 1 (write first, see them fail)

- [X] T005 [P] [US1] Repository tests in MonicaTests/Data/ContactPage/ContactPageRepositoryFavouriteTests.swift: `setFavourite(true, vaultID:contactID:)` sends one `PUT …/contacts/rossgeller/favourite` with JSON body `{"favourite":true}` and returns a summary with `isFavourite == true`; `false` sends `false`; the contact part of the copy (`cachedPart(.contact, …)`) holds the answer, with `serverUpdatedAt` from `updated_at` (data-model.md, `CachedContactPart`); ids are percent-encoded as for the GET
- [X] T006 [P] [US1] View model tests in MonicaTests/ContactPage/ContactViewModelFavouriteTests.swift (new file): after `load()`, `toggleFavourite()` on Ross ends with `state.contact` fresh and favourite and `state.favourite == .done(isFavourite: true)`; on Chandler ends not favourite with `.done(isFavourite: false)`; while the request is under way `state.favourite == .saving(wanted:)` (use the fake's delay or `override`); a second `toggleFavourite()` during `.saving` sends nothing more; `toggleFavourite()` before the contact is loaded does nothing; `load()` afterwards leaves `state.favourite` untouched (data-model.md, `FavouriteChange` and its state transitions)

### Implementation for User Story 1

- [X] T007 [US1] Add `setFavourite(_ favourite: Bool, vaultID: String, contactID: String) async throws(ApiError) -> ContactSummary` to Monica/Data/ContactPage/ContactPageRepository.swift: encode `{"favourite": …}`, `sessionManager.authorized("PUT", path, json:)`, decode `ApiDocument<ContactSummaryResource>`, `keep(.contact(summary), …, serverUpdatedAt:)` from `updated_at`, return the summary (research.md R1, R3); reuse a `send` helper beside `get` rather than duplicating error mapping
- [X] T008 [US1] Add `FavouriteChange` (`.saving(wanted: Bool)`, `.done(isFavourite: Bool)`, `.failed(FavouriteFailure)`) and `FavouriteFailure` (`.offline`, `.other(AuthError)`) and `var favourite: FavouriteChange?` to Monica/ContactPage/ContactUiState.swift, as defined in data-model.md `FavouriteChange`; plus `isSavingFavourite: Bool` for the view
- [X] T009 [US1] Add `toggleFavourite() async` to Monica/ContactPage/ContactViewModel.swift, success path and guards of data-model.md "State transitions": guard a loaded contact and not `.saving`, set `.saving(wanted: !isFavourite)`, call `repository.setFavourite`, then `state.contact = .loaded(summary, staleSince: nil)` and `.done(isFavourite:)`; leave a `catch` that sets `favourite = nil` for now (US2 fills it)
- [X] T010 [P] [US1] Add the strings `contact_add_to_favourites %@`, `contact_remove_from_favourites %@`, `contact_marked_favourite`, `contact_no_longer_favourite` in English and French to Monica/Resources/Localizable.xcstrings, wording of specs/012-contact-favorite/contracts/ui.md "Strings"
- [X] T011 [US1] Make the star a button always drawn in Monica/ContactPage/ContactHeaderView.swift as specs/012-contact-favorite/contracts/ui.md "Looks" and "VoiceOver": filled or outlined by `summary.isFavourite`, `ProgressView` and disabled while `isSaving`, 44 × 44 pt target, its own accessibility element after the face (label add/remove with the name, `.isSelected` when a favourite), cross-fade disabled with `accessibilityReduceMotion`; new inputs `isSaving: Bool`, `onToggleFavourite: () -> Void`; the face keeps its label
- [X] T012 [US1] Wire it in Monica/ContactPage/ContactScreen.swift: `onToggleFavourite` closure on `ContactScreen`, passed to the header with `state.isSavingFavourite`; the entry view calls `Task { await viewModel.toggleFavourite() }` (research.md R7); announce `contact_marked_favourite` / `contact_no_longer_favourite` on `state.favourite` becoming `.done`
- [X] T013 [P] [US1] Previews in Monica/ContactPage/ContactScreen+Previews.swift: not a favourite (outlined), favourite (filled), saving, in light and dark

**Checkpoint**: US1 works end to end against the fake instance; T005 and T006 pass.

---

## Phase 4: User Story 2 - The change fails, nothing is lost (Priority: P1)

**Goal**: any failure keeps the star and says why in words.

**Independent Test**: offline on a contact's page, tap the star: it stays, and the card says Monica cannot be reached (spec.md, US2).

### Tests for User Story 2 (write first, see them fail)

- [X] T014 [P] [US2] Repository tests in MonicaTests/Data/ContactPage/ContactPageRepositoryFavouriteTests.swift: failing route throws `.failed(.unreachable)` and leaves the copy as it was; unknown contact throws `.notFound`; a 422 (via `settings.override`) throws neither `.notFound` nor a success
- [X] T015 [P] [US2] View model tests in MonicaTests/ContactPage/ContactViewModelFavouriteTests.swift, one per row of research.md R5: offline → `.failed(.offline)` and the star unchanged; offline with the copy shown (stale) → same; 404 → `state.contact == .notFound` and the copy forgotten; session refused (`refusesRenewal`) → `favourite == nil`; other error → `.failed(.other(_))`; `dismissFavouriteMessage()` → nil; a new `toggleFavourite()` after a failure replaces the message with `.saving`

### Implementation for User Story 2

- [X] T016 [US2] Fill the `catch` of `toggleFavourite()` and add `dismissFavouriteMessage()` in Monica/ContactPage/ContactViewModel.swift with the mapping of research.md R5 (same switch shape as `openFile`)
- [X] T017 [P] [US2] Add `contact_favourite_offline` and `contact_favourite_failed` in English and French to Monica/Resources/Localizable.xcstrings (contracts/ui.md "Strings")
- [X] T018 [US2] Show the failure card in Monica/ContactPage/ContactScreen.swift under the quick actions, built like the existing `noApp` card (text plus 44 pt Dismiss), driven by `state.favourite == .failed`; `onDismissFavouriteMessage` closure wired to the view model; announce the message when it appears (contracts/ui.md "Failure message")
- [X] T019 [P] [US2] Previews of both failure cards (offline, other) in light and dark in Monica/ContactPage/ContactScreen+Previews.swift

**Checkpoint**: US1 and US2 pass; no failure leaves a star the instance did not confirm.

---

## Phase 5: User Story 3 - Favourites are the same everywhere in the app (Priority: P2)

**Goal**: the list and the dashboard agree with the mark on their next load (FR-008, research.md R4).

**Independent Test**: mark Ross on his page, go back: the list shows him with the mark and in the Favourites filter (spec.md, US3).

- [X] T020 [US3] Journey test in MonicaTests/ContactPage/ContactViewModelFavouriteTests.swift: `toggleFavourite()` on Ross, then the contact list repository (`ContactRepository`) asked with the `favourites` filter lists Ross; unmark him, ask again: he is gone (relies on T002 updating `settings.contacts`)
- [ ] T021 [US3] Check by hand (quickstart.md step 4) that the People screen and the dashboard reload from the instance when shown again after the contact's page; if one only shows its copy, make it reload on appear in its view model and add the matching test — otherwise no code change

**Checkpoint**: all three stories pass independently.

---

## Phase 6: Polish & cross-cutting concerns

- [X] T022 [P] Update the header comment of `ContactViewModel` ("Nothing is written to the instance") and of `ContactHeaderView` in Monica/ContactPage/ to say the star now changes the mark
- [X] T023 [P] Add the feature to docs/FEATURES.md with the `feature-documentator` skill
- [X] T024 Run the `accessibility-reviewer` agent on the change and fix its findings in Monica/ContactPage/ContactHeaderView.swift and Monica/ContactPage/ContactScreen.swift; check the outlined star's contrast (3:1) in light and dark
- [X] T025 Definition of done (`definition-of-done` skill): `xcodegen generate && swiftformat . && swiftlint --strict`, unit tests, `scripts/check-coverage.sh` ≥ 80% (LocalizationParityTests covers the new keys)
- [ ] T026 Check by hand on the simulator following specs/012-contact-favorite/quickstart.md (VoiceOver, largest text, dark, Reduce Motion, Accessibility Inspector audit) and take screenshots for the pull request with the `take-screenshot` skill

---

## Dependencies & execution order

- **Setup (T001)** → **Foundational (T002–T004)** → **US1 (T005–T013)** → **US2 (T014–T019)** → **US3 (T020–T021)** → **Polish (T022–T026)**.
- US2 extends US1's `toggleFavourite()` and screen; it cannot ship without US1. US3 needs only T002 and T007/T009.
- Within US1: T005, T006 (tests) first; T007 → T009 (repository before view model); T008 before T009 and T011; T011 before T012.

## Parallel opportunities

- US1: T005, T006, T010 together (different files); then T013 alongside T011/T012 once the header's inputs exist.
- US2: T014, T015, T017 together; T019 alongside T018.
- Polish: T022 and T023 together.

## Implementation strategy

1. **MVP**: Phases 1–3 (US1). The star works when everything goes well; failures only clear the progress.
2. **Ship-ready**: add Phase 4 (US2). Both P1 stories must be in the pull request: the constitution
   forbids a star that hides a failed write.
3. **Then** Phase 5 (US3, mostly verification) and Phase 6, then the pull request.
