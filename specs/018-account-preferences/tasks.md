---
description: "Tasks for the account preferences"
---

# Tasks: Account Preferences

**Input**: Design documents from `specs/018-account-preferences/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/monica-api.md, contracts/ui.md

**Tests**: Required by the constitution (Principle III). Every view model, repository, pure function
and non-UI type gets Swift Testing tests in `MonicaTests` against `FakeMonica`, written in the same
task as the code. There are no UI tests (Principle IV).

**Organization**: one phase per user story of spec.md. The types, the decoding, the copy and the
repository's reading are foundational, because every story reads them. Each later story adds its own
writes, state, events and part of the screen.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: US1 see, US2 language and formats, US3 time zone, US4 vault list, US5 offline

---

## Phase 1: Setup

- [X] T001 Create the folders `Monica/Preferences/`, `Monica/Data/Preferences/`, `MonicaTests/Preferences/` and `MonicaTests/Data/Preferences/`, then run `xcodegen generate` (XcodeGen picks up every file under `Monica/` and `MonicaTests/`, so `project.yml` does not change)

---

## Phase 2: Foundational (blocks every story)

- [X] T002 [P] Add the types of data-model.md in `Monica/Data/Preferences/AccountPreferences.swift`: `TimeFormat`, `DateFormat` and `NumberFormat` (API raw values, an unknown value decoding as data-model.md `AccountPreferences.timeFormat`, `.dateFormat` and `.numberFormat` say), `AccountPreferences` (data-model.md `AccountPreferences.locale`, `.timeFormat`, `.dateFormat`, `.numberFormat`, `.usesReadableAddresses`, `.showsVaultList`, `.timezone`, `.language`, `.zone`, plus `isAvailable`), `Language` (data-model.md `Language.code`, `.label`, `.region`, `.dateFormat`, `.numberFormat`, `.isDefault`), `TimeZoneEntry` (data-model.md `TimeZoneEntry.timezone`, `.city`, `.country`, with `name` and `searchText`), the `GET /languages` and `GET /timezones` documents of contracts/monica-api.md, and `PreferencesChange` with its one-key JSON body (data-model.md `PreferencesChange`, an explicit `null` for Follow the language). Tests go in `MonicaTests/Data/Preferences/AccountPreferencesTests.swift`: every enum value, unknown values, the two lists, `name` with and without a country, `searchText`, and the body of each change including `null`
- [X] T003 Add `preferences: AccountPreferences?` to `Profile` in `Monica/Data/Profile/Profile.swift`. Decode it in `ProfileDocument` from the user attributes of contracts/monica-api.md (an absent `uses_readable_addresses` gives nil, an absent `shows_vault_list` gives true, an absent `timezone` gives `"UTC"`) and add those keys to `ProfileAttributes`. Tests go in `MonicaTests/Data/Profile/ProfileTests.swift`: a full answer, an older instance without `uses_readable_addresses`, null formats, and a profile JSON kept before this feature (no `preferences` key) that still decodes with `preferences == nil` (research R2)
- [X] T004 Extend the fake instance. In `Monica/Debug/FakeMonica+Profile.swift`, add to `Person` the preferences (`locale: String? = nil`, `timeFormat = "24"`, `dateFormat: String? = nil`, `numberFormat: String? = nil`, `usesReadableAddresses = true`, `showsVaultList = true`, `timezone = "Europe/Paris"`) and a switch `hasPreferencesAPI = true`; make `meJSON` write them, leaving out `uses_readable_addresses` when the switch is off. Create `Monica/Debug/FakeMonica+Preferences.swift` answering `PUT /me/preferences`, `PUT /me/timezone`, `PUT /me/vault-list`, `GET /languages` (`de_DE`, `en`, `fr_FR`, `is_default` on `en`) and `GET /timezones` (about 12 zones, among them `Europe/Lisbon`, `Europe/Paris`, `America/New_York`, `Asia/Kolkata` (+05:30) and one with an empty country). It refuses unknown values with 422 under the field, as Monica's validators do (`timezone:all` for the zone), and answers 404 on the three new routes when `hasPreferencesAPI` is off (research R15). Route it from `Monica/Debug/FakeMonica.swift` next to `profile(_:settings:)`
- [X] T005 Extend `ProfileRepository` in `Monica/Data/Profile/ProfileRepository.swift` with `languages() async throws(ApiError) -> [Language]`, `timezones() async throws(ApiError) -> [TimeZoneEntry]` (both use `sessionManager.authorized("GET", "/api/v1/languages" | "/api/v1/timezones", …)`) and `remember(language: Language?, zone: TimeZoneEntry?)`, which writes the descriptions into the kept profile. Make `keep(_:)` carry the stored `preferences.language` over while `locale` is unchanged and `preferences.zone` while `timezone` is unchanged (data-model.md `AccountPreferences.language`, `AccountPreferences.zone`; research R3). Tests go in `MonicaTests/Data/Profile/ProfileRepositoryPreferencesTests.swift`: the two lists read from the fake, a 404 on an older fake, `remember` kept in the copy, the carry-over kept on an unchanged answer and dropped when the locale or zone changes
- [X] T006 [P] Add `SettingsPage.preferences` and give the `preferences` item `page: .preferences` in `Monica/Account/SettingsItem.swift` (research R14); update `MonicaTests/Account/SettingsItemTests.swift` (Preferences available, the other 15 unavailable items unchanged)

**Checkpoint**: the preferences are decoded, kept offline, readable from the repository and the fake.

---

## Phase 3: User Story 1 - See my preferences (Priority: P1) 🎯 MVP

**Goal**: Preferences opens from the menu and shows every value, the preview and the note, in English
and French.

**Independent Test**: open the menu, tap Preferences, and compare each value with the web page (or
with the fake's `Person`).

- [X] T007 [P] [US1] Write the pure functions of data-model.md "Pure functions" in `Monica/Data/Preferences/PreferenceFormats.swift` (research R8): `timeExample`, `dateExample` (the 21st of the current month, in the language's `Locale`), `numberExample` (1234.56 through a `NumberFormatter` with the format's separators, a no-break space for `space_comma`), the date and time written in a zone, `offset(of:at:)` in the web's `P` format, `clock(of:format:at:)`, and `preview(_:at:)` returning time, date and language label (Follow the language uses data-model.md `Language.dateFormat` and `Language.numberFormat`). Tests go in `MonicaTests/Data/Preferences/PreferenceFormatsTests.swift` with fixed dates: every time, date and number example; `j F Y` in `fr_FR` and `en`; offsets `+01:00`, `-03:00`, `+05:30` and `+00:00`, including a summer date; the 12-hour clock with untranslated AM/PM; the preview with Follow the language; an unknown zone
- [X] T008 [US1] Create `PreferencesUiState` in `Monica/Preferences/PreferencesUiState.swift`, with the fields and derived values of data-model.md `PreferencesUiState` that this story needs (`preferences`, `staleSince`, `loadError`, `languages`, `zones`, `listsMissing`, `isOnline`, `isAvailable`, `currentLanguage`, `place`, `unavailableReason`), the row values of contracts/ui.md (Date format → "Year first · 2026-12-21"), and the note (research R12). Tests go in `MonicaTests/Preferences/PreferencesUiStateTests.swift`: `currentLanguage` from the stored entry, from the list, from `is_default` when `locale` is nil, and from the code when it is in no list; `place` and its fallback; each row value; `unavailableReason` for an older instance
- [X] T009 [US1] Create `PreferencesViewModel` (`@MainActor @Observable`, injected `ProfileRepository`, `now: () -> Date`, `deviceTimeZone: () -> String`) in `Monica/Preferences/PreferencesViewModel.swift`. It starts from `repository.cached()`. `load()` calls `profile()`, then `languages()` and `timezones()` with `async let`, then `remember(language:zone:)`. A 404 on a list sets `listsMissing`. A failed refresh sets `staleSince` from the copy, or `loadError` when nothing was kept. An ended session or a cancelled task changes nothing (the same `catch` as `ProfileViewModel.load()`). Tests go in `MonicaTests/Preferences/PreferencesViewModelTests.swift`: the copy shown at once; the loaded values; the lists loaded; the older fake (`isAvailable` false); a failure with nothing kept
- [X] T010 [US1] Create `PreferencesRoute` and the stateless `PreferencesScreen` in `Monica/Preferences/PreferencesScreen.swift`, following contracts/ui.md "Layout": the `AccountButton` bar titled "Preferences", focused for VoiceOver on appear as on Profile; `StaleNoticeView`; the note; the Language and formats card (five full-width rows reading as one element, with the value on its own line and the preview inside a `TimelineView(.everyMinute)`); the Vaults card with its `Toggle` shown read-only for now; the Time zone card showing the current zone, its offset and clock, and the sentence; loading and failure states as on Profile. It reuses `ProfileCardView`, `ProfileNoticeView` and `StaleNoticeView`. Language labels use `accessibilitySpeechLanguage` (research R11)
- [X] T011 [US1] Show the page from the menu: in `Monica/Vaults/VaultsRoute.swift`, `case .preferences` shows `PreferencesRoute(viewModel: makePreferences(), account: account.state.badge, onAccount: { account.openMenu() })`; add a `makePreferences` closure to `VaultsRoute` and `Monica/RootView.swift`, built in `Monica/MonicaApp.swift` from the shared `profileRepository` (FR-001)
- [X] T012 [US1] Add the strings of this story to `Monica/Resources/Localizable.xcstrings` in English and French, from the web's `lang/fr_FR.json` (research R13): page and section titles, row titles and descriptions, option labels, the preview sentence, "Your time zone", ":offset · :clock now", the two zone sentences, and the new note and update line
- [X] T013 [P] [US1] Add previews in `Monica/Preferences/PreferencesScreen+Previews.swift`, in light and dark, from sample states: online, an older instance, loading, a failure, and the largest accessibility size in French

**Checkpoint**: Preferences opens from the menu and reads correctly (the MVP).

---

## Phase 4: User Story 2 - Change my language and formats (Priority: P1)

**Goal**: each Language and formats row opens its choices, and picking one saves it at once.

**Independent Test**: pick Year first; the sheet closes, "Your preferences are saved." shows, and the
preview writes `2026-12-21`.

- [X] T014 [US2] Add `savePreferences(_ change: PreferencesChange) async throws(ApiError) -> Profile` (`PUT /api/v1/me/preferences`, through `keep`) to `Monica/Data/Profile/ProfileRepository.swift`, with tests in `MonicaTests/Data/Profile/ProfileRepositoryPreferencesTests.swift`: each change saved and kept, `null` back to Follow the language, a 422 refusal, a 404
- [X] T015 [US2] Add to `PreferencesUiState` the fields `sheet`, `running`, `notice` and `failure`, `canChangeFormats`, and `options(for:now:)` (every option with its label, example and `isSelected`; Follow the language first for date and number; languages with their region) from data-model.md `PreferencesUiState`, with tests in `MonicaTests/Preferences/PreferencesUiStateTests.swift`
- [X] T016 [US2] Add the events `openSheet(_:)`, `closeSheet()`, `choose(_ change:)` and `dismissFailure()` to `PreferencesViewModel`, following data-model.md "State transitions" (sheet closed, `running = .formats`, `.preferencesSaved`, the refusal under `.formats` with the instance's message, values unchanged). Tests go in `MonicaTests/Preferences/PreferencesViewModelTests.swift`: each of the five rows saved, the preview after a change, a refusal, a 404 (sets `listsMissing`), a choice ignored while running or unavailable
- [X] T017 [US2] Create `PreferencesChoiceSheetView` in `Monica/Preferences/PreferencesChoiceSheetView.swift` (contracts/ui.md "Choice sheets", research R9): a `NavigationStack` with the web's menu title and Cancel, and a `List` of options (label and monospaced example read as one element, a checkmark, the selected trait). Present it from `PreferencesScreen` with `.sheet(item:)` driven by `state.sheet`. Make the rows tappable when `canChangeFormats` is true, show the group's progress, notice and refusal, and announce the notice and refusal with `Monica/Theme/Announcements.swift`
- [X] T018 [US2] Add the strings of this story (sheet titles "Interface language", "Time format", "Date format", "Number format", "Links", Cancel if it is not shared, "Your preferences are saved.", "They follow you to every device you sign in from.") in English and French to `Monica/Resources/Localizable.xcstrings`, and previews for each sheet, a sending group, a notice and a refusal in `Monica/Preferences/PreferencesScreen+Previews.swift`

**Checkpoint**: every Language and formats preference can be changed.

---

## Phase 5: User Story 3 - Choose my time zone (Priority: P2)

**Goal**: search a city or a country, or use the device's zone, and save it at once.

**Independent Test**: search `lis`, pick Lisbon, Portugal, and see "Your time zone is saved." with
Europe/Lisbon; tap Use my device and see the simulator's zone.

- [X] T019 [P] [US3] Add `search(_ zones:query:)` (the web's lowercased substring match on data-model.md `TimeZoneEntry.searchText`, at most 8 results, none for a blank query; research R5) to `Monica/Data/Preferences/PreferenceFormats.swift`, with tests in `MonicaTests/Data/Preferences/PreferenceFormatsTests.swift`: a city, a country listing its cities, a zone id, case, a blank query, the limit of 8, nothing found
- [X] T020 [US3] Add `saveTimezone(_ timezone: String) async throws(ApiError) -> Profile` (`PUT /api/v1/me/timezone`, through `keep`) to `Monica/Data/Profile/ProfileRepository.swift`, with tests in `MonicaTests/Data/Profile/ProfileRepositoryPreferencesTests.swift`: saved and kept, a 422 under `timezone`, and on an older fake as well
- [X] T021 [US3] Add `query`, `help`, `canSearch`, `canUseDevice`, `results` and `noResults` to `PreferencesUiState`, and the events `change(query:)`, `pick(_ zone:)`, `useDevice()`, `openHelp(_:)` and `closeHelp()` to `PreferencesViewModel` (data-model.md "State transitions": `running = .timezone`, query cleared, `.timezoneSaved`, `zone` remembered or found in `zones` for the device's zone, refusal under `.timezone`). Tests go in `MonicaTests/Preferences/PreferencesUiStateTests.swift` and `MonicaTests/Preferences/PreferencesViewModelTests.swift`: a search with results and with none, a pick saved, Use my device with an injected zone, a device zone refused, Use my device on an older fake, the search disabled there, and the help opened and closed
- [X] T022 [US3] Create `PreferencesTimezoneView` in `Monica/Preferences/PreferencesTimezoneView.swift` (contracts/ui.md, Time zone): the current zone, the search field with its hint and clear button, results in line (each one button with the selected trait on the current zone, and the count announced politely), "No city by that name. Try the country instead.", "Use my device", the help button (44 pt) opening an `.alert`, and the group's progress, notice and refusal. Use it in `PreferencesScreen`
- [X] T023 [US3] Add the strings of this story ("Search a city or a country", its hint, "Clear the search", the no-result line, "Use my device", "Your time zone is saved.", "Dates and times now read the way they do where you are.", "Help about the time zone", "Does this move my reminders?" and its answer) in English and French to `Monica/Resources/Localizable.xcstrings`, and previews for a search with results and with none in `Monica/Preferences/PreferencesScreen+Previews.swift`

**Checkpoint**: the time zone can be found and saved by search or from the device.

---

## Phase 6: User Story 4 - Show or skip the list of vaults (Priority: P3)

**Goal**: the Vaults switch saves at once, with the web's message.

**Independent Test**: turn it off and see "You now go straight to your default vault."; turn it on
and see "The list of vaults is shown again.".

- [X] T024 [US4] Add `saveVaultList(shown: Bool) async throws(ApiError) -> Profile` (`PUT /api/v1/me/vault-list` with a JSON boolean, through `keep`) to `Monica/Data/Profile/ProfileRepository.swift`, with tests in `MonicaTests/Data/Profile/ProfileRepositoryPreferencesTests.swift`
- [X] T025 [US4] Add `canChangeVaultList` to `PreferencesUiState`, and the event `setVaultList(_ shown:)` to `PreferencesViewModel` (data-model.md `AccountPreferences.showsVaultList`: the value flips at once and flips back on refusal; `.vaultListShown` or `.vaultListHidden`), with tests in `MonicaTests/Preferences/PreferencesViewModelTests.swift`: off, on, a refusal flipping back, and allowed on an older fake
- [X] T026 [US4] Make the Vaults card's `Toggle` change the value in `Monica/Preferences/PreferencesScreen.swift`, with the help button "Help about the list of vaults" opening its `.alert` and the group's progress, notice and refusal. Add the strings ("Why would I turn this off?" and its answer, the two messages, "Help about the list of vaults") in English and French to `Monica/Resources/Localizable.xcstrings`

**Checkpoint**: every preference of the web page except the map can be changed.

---

## Phase 7: User Story 5 - Read my preferences offline (Priority: P3)

**Goal**: offline, the copy shows at once with the notice, and every change is disabled.

**Independent Test**: open Preferences online, go offline, and reopen it: the copy shows with "Not up
to date. Last updated…", and the controls are disabled with the connection line.

- [X] T027 [US5] Write the offline journey tests in `MonicaTests/Preferences/PreferencesViewModelTests.swift` against the fake switched offline: the copy shown with `staleSince`; every `can…` false; `choose`, `setVaultList`, `pick` and `useDevice` ignored with values unchanged; the connection line from `unavailableReason`; a retry once the fake is back online clearing `staleSince`; and `OfflineCopy.erase()` leaving no preferences (FR-010). Fix the view model and state if a test fails
- [X] T028 [US5] In `Monica/Preferences/PreferencesScreen.swift`, show the connection line under each group while offline, keep the toggle's value while it is disabled, and add the "offline copy" preview in light and dark to `Monica/Preferences/PreferencesScreen+Previews.swift`. Reuse Profile's connection string when its wording fits, otherwise add one in English and French

**Checkpoint**: every story works and can be tested on its own.

---

## Phase 8: Polish & cross-cutting

- [X] T029 [P] Add the feature to `docs/FEATURES.md` (`feature-documentator` skill), and update `docs/architecture.md` only if a convention changed (the preferences kept inside the profile copy)
- [X] T030 Run the `accessibility-reviewer` agent on the change and fix its findings. Then run the Accessibility Inspector audit on the page and on one sheet in light and dark, and check with VoiceOver following quickstart.md "Accessibility"
- [X] T031 Run the definition of done: `xcodegen generate && swiftformat . && swiftlint --strict`, the `MonicaTests` run and `scripts/check-coverage.sh` (80% or more), and `LocalizationParityTests` green
- [X] T032 Check by hand on the simulator, following quickstart.md (the fake instance, then `monica.test` with #8176 against the web page), reinstall and relaunch the app, and take screenshots for the pull request (`take-screenshot` skill)

---

## Dependencies & execution order

- **Setup (T001)** → **Foundational (T002–T006)**. T002 and T006 can run in parallel. T003 needs T002;
  T004 and T005 need T003.
- **US1 (T007–T013)** needs the foundational phase. Every later story needs US1, because it extends
  its state, view model and screen.
- **US2, US3 and US4** each need only US1. They touch the same files (`PreferencesUiState`,
  `PreferencesViewModel`, `ProfileRepository`, the screen and the strings), so they are best done one
  after another: US2 → US3 → US4.
- **US5** needs US1 and checks US2 to US4 offline, so it comes after them.
- **Polish** comes last.

## Parallel opportunities

- Foundational: T002 ∥ T006.
- US1: T007 (pure functions) ∥ T008 once T002 is done; T013 (previews) once T010 is done.
- US3: T019 (search) ∥ T020 (repository).
- Polish: T029 ∥ T030.

## Implementation strategy

1. **MVP**: Setup, then Foundational, then US1. Preferences opens and reads every value correctly.
2. Add US2 (the core of the page), then US3, then US4. After each one, run the tests and check by
   hand.
3. US5 makes the offline behaviour explicit and tested, then the polish phase and the pull request.
