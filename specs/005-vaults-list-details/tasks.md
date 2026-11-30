---
description: "Task list for Vault Card Details"
---

# Tasks: Vault Card Details

**Input**: Design documents from `specs/005-vaults-list-details/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/vault-card.md, quickstart.md

**Tests**: Required by the constitution (principle III): every repository, view model and non-UI type
gets Swift Testing tests in `MonicaTests`, against `FakeMonica` and temporary stores. Test tasks come
before the code they cover. No UI tests (principle IV).

**Organization**: Tasks are grouped by user story so each story can be implemented and checked on its
own.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: The user story the task belongs to (US1, US2, US3)

---

## Phase 1: Setup

**Purpose**: Start from a project that builds.

- [X] T001 Run `xcodegen generate` and the unit tests once on branch `2026-11-30-vaults-list-details` to confirm a green start (see `CLAUDE.md`, "Before considering a change done")

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The model, the fake instance, the shared relative time and the strings that every story
uses.

**⚠️ CRITICAL**: No user story work can begin until this phase is complete.

- [X] T002 [P] Write decoding tests in `MonicaTests/Data/Vaults/VaultTests.swift`: a vault resource with `last_visited_at`, `faces` (with and without `avatar_url`, one invalid address) and `upcoming_reminder_count` maps to data-model.md `Vault.lastVisitedAt`, `Vault.faces`, `Vault.upcomingReminderCount` and `Face.id`, `Face.name`, `Face.avatarURL`; a resource without the three attributes (older instance) gives nil for all three; `last_visited_at: null` with `faces: []` gives nil date and empty faces
- [X] T003 Add `Face` and the three optional fields to `Vault`, and `FaceAttributes` plus the three optional keys to `VaultAttributes`, in `Monica/Data/Vaults/Vault.swift` (research.md R2; data-model.md `Vault.lastVisitedAt`, `Vault.faces`, `Vault.upcomingReminderCount`, `Face.avatarURL`); make T002 pass
- [X] T004 [P] Extend the fake instance in `Monica/Debug/FakeMonica.swift` and `Monica/Debug/FakeMonica+Vaults.swift` (research.md R11): per-vault `lastVisitedAt`, `faces`, `upcomingReminderCount`; a setting to omit them (older instance); answer `sort=recent` in the instance's order (last visit first, never opened last, then position) and record the query; serve `GET /api/v1/vaults/{v}/contacts/{c}/avatar` from a dictionary of bytes with `Content-Type`, 404 otherwise; add `Answer.data(Int, Data, contentType: String)`
- [X] T005 [P] Write `MonicaTests/Offline/RelativeTimeTests.swift` (English and French: minutes, hours, days, yesterday, a future date and under a minute give "now") and update `MonicaTests/Offline/StaleNoticeTests.swift` for the named style (research.md R8)
- [X] T006 Create `Monica/Offline/RelativeTime.swift` with `relativeTime(_:now:locale:)` (`.full`, `.named`, future or under a minute → "now") and `localizedBundle(for:)` moved from `Monica/Offline/StaleNotice.swift`; make `staleNoticeText` and `staleAnnouncement` use them; make T005 pass
- [X] T007 [P] Add the six keys of research.md R9 (`vault_opened`, `vault_not_opened`, `vault_nobody_yet`, `vault_more_faces %lld` plural, `vault_dates_this_month`, `vault_dates_this_month_spoken %lld` plural) in English and French to `Monica/Resources/Localizable.xcstrings`, with the web's words from `../monica/lang/en.json` and `fr.json`

**Checkpoint**: the model decodes the new attributes, the fake instance answers them, texts exist.

---

## Phase 3: User Story 1 - See which vaults I use and what is coming up (Priority: P1) 🎯 MVP

**Goal**: Vaults in the web order, each card with its opened line and its "Dates this month" count,
read as one button by VoiceOver.

**Independent Test**: Against the fake instance (and by hand against a real one), three vaults come in
the `recent` order, each card shows "Opened …" or "Not opened yet" and the dates count; an older
instance shows today's cards in its own order.

### Tests for User Story 1

- [X] T008 [P] [US1] Add tests to `MonicaTests/Data/Vaults/VaultRepositoryTests.swift`: every page request carries `sort=recent`; the list keeps the instance's order; an older instance's answer (no new attributes) loads as today
- [X] T009 [P] [US1] Write `MonicaTests/Vaults/VaultCardTests.swift` for the opened line and the dates: visited two hours ago → "Opened 2 hours ago"; never visited with `faces` → "Not opened yet"; visit in the future → "Opened now"; dates 2 and 0 shown; no `faces` (older instance) → no opened line, contacts line shown, no dates even when a count is said; spoken label "name, opened line, Default vault, N contacts, N dates this month" in English and French, skipping what is not shown (data-model.md `VaultCard.openedLine`, `VaultCard.showsContactsLine`, `VaultCard.datesThisMonth`, `VaultCard.spokenLabel`)

### Implementation for User Story 1

- [X] T010 [US1] Add `sort=recent` to the page request of `vaults()` in `Monica/Data/Vaults/VaultRepository.swift` and update its doc comment (research.md R1); make T008 pass
- [X] T011 [US1] Create `Monica/Vaults/VaultCard.swift`: `struct VaultCard` built by `VaultCard(vault:now:locale:)` with `openedLine`, `showsContactsLine`, `datesThisMonth`, `spokenLabel` (and the face fields of US2 left for T022), using `relativeTime` and `localizedBundle(for:)` (research.md R6; data-model.md `VaultCard`); make T009 pass
- [X] T012 [US1] Draw the opened line under the name and the footer (hairline, large count, "Dates this month") from `VaultCard` in `Monica/Vaults/VaultCardView.swift`; set the card's `.accessibilityLabel` to `spokenLabel` and keep it one button; keep today's card when `showsContactsLine` (contracts/vault-card.md)
- [X] T013 [US1] Give `VaultsScreen` a `now: Date` parameter passed to each card (the route passes `.now`) in `Monica/Vaults/VaultsScreen.swift`; add previews in light and dark: opened recently, never opened, dates 0 and 12, older instance, accessibility text size

**Checkpoint**: US1 works on its own: order, opened lines and dates, with VoiceOver.

---

## Phase 4: User Story 2 - Recognise a vault by the people in it (Priority: P1)

**Goal**: Up to four faces per card (photo or initials), "and N more", "Nobody in it yet"; photos
fetched with the session, only from the instance, kept in memory for an hour.

**Independent Test**: With a fake vault of six contacts, two with photo bytes, the view model ends with
two avatars and the card shows four faces and "and 2 more"; an empty vault says "Nobody in it yet".

### Tests for User Story 2

- [X] T014 [P] [US2] Write `MonicaTests/Auth/SessionManagerImageTests.swift`: `authorizedImage(at:)` sends the token and `Accept: image/*` to an address under the instance; refuses an address on another origin or outside the instance's path without any request; renews and retries once on 401; a second 401 ends the session; a session changed meanwhile throws `cancelled` (research.md R3)
- [X] T015 [P] [US2] Write `MonicaTests/Data/Contacts/AvatarRepositoryTests.swift`: a 200 image is returned and kept; asked again within the hour, no new request; after an hour, fetched again; the 201st entry drops the oldest; 404, failure and a non-image `Content-Type` return nil and are not kept; another session owner or no session empties the cache (data-model.md avatar cache rules; research.md R4)
- [X] T016 [P] [US2] Add face cases to `MonicaTests/Vaults/VaultCardTests.swift`: six contacts → four faces and `moreFaces` 2; three contacts → three faces, no more; `faces: []` → `isNobodyYet`; no `faces` → no faces, no nobody line, no more (data-model.md `VaultCard.faces`, `VaultCard.moreFaces`, `VaultCard.isNobodyYet`)
- [X] T017 [P] [US2] Add photo tests to `MonicaTests/Vaults/VaultsViewModelTests.swift`: `faceAddresses` lists the loaded list's addresses once, in order; `loadAvatars()` fills `avatars` for photos the fake serves and leaves out 404s; a second call does not request what is already in `avatars`; nothing is requested for faces without address (data-model.md `VaultsUiState.avatars`, `VaultsUiState.faceAddresses`)

### Implementation for User Story 2

- [X] T018 [US2] Add an `accept` parameter (default `application/json`) to `MonicaClient.send` in `Monica/Auth/MonicaClient.swift`
- [X] T019 [US2] Add `authorizedImage(at:)` to `Monica/Auth/SessionManager.swift`, sharing one private request path with `authorized` (URL, accept), refusing addresses not under the instance before any request (research.md R3); make T014 pass
- [X] T020 [US2] Create `Monica/Data/Contacts/AvatarRepository.swift` (`@MainActor final class`, injected `SessionManager` and clock): `avatar(at:) async -> Data?` with the in-memory rules of data-model.md (1 hour, 200, owner check via `Session.copyOwner`, failures not kept); make T015 pass
- [X] T021 [US2] Add `avatars` and the derived `faceAddresses` to `Monica/Vaults/VaultsUiState.swift`, and `loadAvatars()` (task group, results added as they arrive) with an injected `AvatarRepository` to `Monica/Vaults/VaultsViewModel.swift` (research.md R5); make T017 pass
- [X] T022 [US2] Add `faces`, `moreFaces`, `isNobodyYet` to `Monica/Vaults/VaultCard.swift`; make T016 pass
- [X] T023 [US2] Create `FaceView` and the faces row in `Monica/Vaults/VaultCardView.swift`: overlapping `@ScaledMetric` 32 pt circles, photo decoded with `UIImage(data:)` or initials (`personInitials`, ink on hairline) or `person.fill`, outlined in `hairlineStrong`, hidden from VoiceOver; "and N more" or "Nobody in it yet"; at accessibility sizes the text goes under the faces (contracts/vault-card.md)
- [X] T024 [US2] Create `AvatarRepository` once in `Monica/MonicaApp.swift`, pass it to `VaultsViewModel`, pass `state.avatars` to the cards, and run `.task(id: viewModel.state.faceAddresses) { await viewModel.loadAvatars() }` in `VaultsRoute` in `Monica/Vaults/VaultsScreen.swift`; update every `VaultsViewModel(` call in tests and previews
- [X] T025 [US2] Measure the face outline (`hairlineStrong` on `groupedCard`) and the initials (`ink` on `hairline`) in light and dark; if the outline is under 3:1, add a `FaceOutline` colour set in `Monica/Resources/Assets.xcassets/Colors/` with measured values and use it (research.md R10)
- [X] T026 [US2] Add previews to `Monica/Vaults/VaultsScreen.swift` in light and dark: photos, initials only, a name without initials, nobody yet, more than four, accessibility text size

**Checkpoint**: US1 and US2 both work: faces with photos online.

---

## Phase 5: User Story 3 - The same card offline (Priority: P2)

**Goal**: The copy keeps order, opened time, faces (no address) and dates; a copy written before the
upgrade opens without loss.

**Independent Test**: A test store of schema V1 opens as V2 with its vaults intact; a list kept then
read back offline gives the same cards, faces without address, under the "not up to date" notice.

### Tests for User Story 3

- [X] T027 [P] [US3] Write `MonicaTests/Data/Offline/OfflineMigrationTests.swift`: a store written with `OfflineSchemaV1` (a `CopyInfo` for the owner and two `CachedVault` rows) in a temporary folder opens through `OfflineCopy.open` with the same owner, keeps both rows and their order, and reads the three new properties as nil (FR-012a; research.md R7)
- [X] T028 [P] [US3] Add copy tests to `MonicaTests/Data/Vaults/VaultRepositoryTests.swift`: after `vaults()`, `cachedVaults()` gives the same order, `lastVisitedAt`, `upcomingReminderCount` and faces with ids and names but `avatarURL` nil; `vault(id:)` keeps them too; a row with a change waiting is untouched (data-model.md `CachedVault.faces`, `Face.avatarURL`)
- [X] T029 [P] [US3] Add an offline test to `MonicaTests/Vaults/VaultsViewModelTests.swift`: with a copy and an unreachable fake, the list shows the copy's details, `staleSince` is set, `faceAddresses` is empty and `loadAvatars()` sends no request

### Implementation for User Story 3

- [X] T030 [US3] Add `OfflineSchemaV2` (version 2.0.0) to `Monica/Data/Offline/OfflineSchema.swift`: `CachedVault` with the three optional properties and the `Codable` `CachedFace { id, name }`, `CopyInfo` and `Freshness` reused from V1 (frozen); `OfflineMigrationPlan` with `[V1, V2]` and one lightweight stage; typealiases to V2; update the file's comment (data-model.md `CachedVault.lastVisitedAt`, `CachedVault.upcomingReminderCount`, `CachedVault.faces`)
- [X] T031 [US3] Open the store with `OfflineSchemaV2` in `Monica/Data/Offline/OfflineCopy.swift`; make T027 pass (if reusing V1's unchanged models fails the migration, redeclare them in V2 and note it in research.md R7)
- [X] T032 [US3] Copy the three fields in `CachedVault.init(_:position:at:)`, `refresh(with:position:at:)` and `vault` in `Monica/Data/Vaults/VaultRepository.swift`, faces read back with `avatarURL` nil; make T028 and T029 pass

**Checkpoint**: all three stories work, online and offline.

---

## Phase 6: Polish & Cross-Cutting Concerns

- [X] T033 [P] Update `docs/architecture.md`: offline copy at schema V2 (how to add a version), photos in memory only through `AvatarRepository` and `SessionManager.authorizedImage`, `Data/Contacts/`
- [X] T034 [P] Update `specs/003-vaults-list/spec.md` FR-011 and its order assumption with a note pointing to this feature, and `specs/004-offline-reading/contracts/offline-copy.md` with the schema V2 and "no photo on the phone"
- [X] T035 Add the feature to `docs/FEATURES.md` with the `feature-documentator` skill
- [X] T036 Run the `accessibility-reviewer` agent on the changed screens and fix its confirmed findings in `Monica/Vaults/`
- [X] T037 Run `xcodegen generate && swiftformat . && swiftlint --strict`, the unit tests and `scripts/check-coverage.sh build/unit-tests.xcresult` (at least 80%) as in `CLAUDE.md`
- [ ] T038 Check by hand on the simulator with the steps of `specs/005-vaults-list-details/quickstart.md` (VoiceOver, accessibility text sizes, dark, French, offline, upgrade over `main`, older instance, account switch) and run the Accessibility Inspector audit; take screenshots with the `take-screenshot` skill for the pull request *(Open: the simulator has no signed-in session, and this needs an account on an instance that includes Monica PR #8062. The branch build is installed and launches.)*

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: none.
- **Foundational (Phase 2)**: after Setup; blocks every story.
- **US1 (Phase 3)**: after Phase 2.
- **US2 (Phase 4)**: after Phase 2; T022 and T023 extend files US1 creates (`VaultCard.swift`, `VaultCardView.swift`), so in practice after T011 and T012.
- **US3 (Phase 5)**: after Phase 2 for the schema and the copy (T027, T028, T030 to T032); T029 also needs T021 (`faceAddresses`, `loadAvatars()`) from US2.
- **Polish (Phase 6)**: after the stories delivered.

### Within Each Story

- Tests first, failing; then the code that makes them pass.
- Data (repository, schema) before view model, view model before views.

### Parallel Opportunities

- Phase 2: T002, T004, T005, T007 in parallel (different files); T003 after T002, T006 after T005.
- US1: T008 and T009 in parallel.
- US2: T014, T015, T016, T017 in parallel; T018 → T019 → T020 in sequence (each uses the previous).
- US3: T027, T028, T029 in parallel; US3 can run alongside US2 (different files) once US1 is in.
- Polish: T033 and T034 in parallel.

## Parallel Example: User Story 2

```text
Task: "T014 SessionManagerImageTests in MonicaTests/Auth/SessionManagerImageTests.swift"
Task: "T015 AvatarRepositoryTests in MonicaTests/Data/Contacts/AvatarRepositoryTests.swift"
Task: "T016 face cases in MonicaTests/Vaults/VaultCardTests.swift"
Task: "T017 photo tests in MonicaTests/Vaults/VaultsViewModelTests.swift"
```

## Implementation Strategy

### MVP First (User Story 1 only)

1. Phase 1 and Phase 2.
2. Phase 3 (US1): order, opened line, dates.
3. Stop and check against the fake instance and a real one.

### Incremental Delivery

1. US1: the order and the dates make the list useful daily.
2. US2: faces and photos, the most visible part of the design.
3. US3: the same details offline, with the copy's migration.
4. Polish, then one pull request for the feature, as on Android.
