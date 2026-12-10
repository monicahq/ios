# Implementation Plan: Account Preferences

**Branch**: `2026-12-10-account-preferences` | **Date**: 2026-12-10 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/018-account-preferences/spec.md`

## Summary

The settings menu's **Preferences** item opens a new settings page, as Profile does. It shows and
changes the account's language, time, date and number formats, links, list of vaults and time zone,
with the web's wording and examples. Each change is saved at once through the API merged in
monicahq/monica#8176 (`PUT /me/preferences`, `GET /languages`, `GET /timezones`) and the older
`PUT /me/timezone` and `PUT /me/vault-list`. The time zone is chosen by searching the instance's list
on the phone, or with "Use my device". The preferences are kept inside the profile already stored in
the offline copy, so there is no schema change. Examples and the preview are computed on the phone
with Foundation formatters. An older instance keeps only the switch and "Use my device". The app only
manages these preferences; it keeps following the phone.

## Technical Context

**Language/Version**: Swift 6 (language mode 6, complete concurrency checking), Xcode 26

**Primary Dependencies**: SwiftUI, Observation, SwiftData (existing offline copy), Foundation
(`DateFormatter`, `NumberFormatter`, `TimeZone`). No new package.

**Storage**: the offline copy's `CachedProfile` JSON gains `preferences` (optional, so schema V6 is
unchanged). The language and time zone lists stay in memory.

**Testing**: Swift Testing in `MonicaTests` against `FakeMonica`, with an injected clock and device
zone. No UI tests.

**Target Platform**: iOS 18+, iPhone

**Project Type**: mobile app (iOS), XcodeGen project

**Performance Goals**: the page shows the copy at once; the time zone search filters about 400 zones
on each keystroke without a visible delay; a zone is found and saved in under 20 s (SC-003)

**Constraints**: readable offline (Principle VIII); WCAG 2.2 AA; no rule duplicated from the server;
the app's own language and formats are unchanged (FR-011)

**Scale/Scope**: 1 page, 5 choice sheets, 1 new view model, 1 extended repository, about 55 strings
(en + fr), almost all from the web's `lang/fr_FR.json`

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Status |
|---|---|---|
| I. Simple | No new target, package or schema. `ProfileRepository` is extended instead of adding a second repository (R3), and the preferences ride in the existing profile JSON (R2). One new view model. | ✅ |
| II. Apple practices | `@Observable @MainActor` `PreferencesViewModel` with one `state`; a stateless `PreferencesScreen` and sheets; injected repository, clock and device zone; Foundation formatters; system `List`, `Toggle`, `.sheet`, `.alert`, `TimelineView`; no `!`. | ✅ |
| III. Unit tested | Tests for the view model (every state and event), the UI state's derived values, the pure formatting and search functions, the repository's new calls and `keep` carry-over, decoding (old copies included), the menu item and the fake's routes. | ✅ |
| IV. No UI tests | Every state in the UI contract comes from a view model test; previews in light and dark for each state and sheet. | ✅ |
| V. Native | SwiftUI only. | ✅ |
| VI. Multilingual | Every string in en + fr, reusing the web's texts and translations (R13); examples use Foundation formatters, never hand-built strings. | ✅ |
| VII. Accessible | Headings, rows read as one element, selected traits, a toggle that keeps its value, language names read in their own language, announcements, 44 pt, Dynamic Type, contrast, Reduce Motion; reviewer agent and Inspector audit. | ✅ |
| VIII. Offline | Shown at once from the copy, with "Not up to date"; every change is online only and disabled offline; the copy is erased by the existing single erasure point; the five sync fields are already on `CachedProfile`. | ✅ |
| API only | Uses only the documented endpoints; an older instance is detected by an attribute's absence and a 404, with no workaround (R4). | ✅ |

Re-check after design: still ✅, with no violation to justify.

## Project Structure

### Documentation (this feature)

```text
specs/018-account-preferences/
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
├── Account/SettingsItem.swift            # SettingsPage.preferences; the item gets its page
├── Data/Preferences/                     # new
│   ├── AccountPreferences.swift          # AccountPreferences, TimeFormat, DateFormat, NumberFormat,
│   │                                     #   Language, TimeZoneEntry, PreferencesChange, decoding
│   └── PreferenceFormats.swift           # examples, preview, offset, clock, search (pure)
├── Data/Profile/Profile.swift            # + preferences: AccountPreferences?
├── Data/Profile/ProfileRepository.swift  # + savePreferences, saveTimezone, saveVaultList,
│                                         #   languages, timezones, remember; keep carries over
├── Preferences/                          # new feature folder
│   ├── PreferencesUiState.swift
│   ├── PreferencesViewModel.swift
│   ├── PreferencesScreen.swift           # route + stateless screen
│   ├── PreferencesChoiceSheetView.swift
│   ├── PreferencesTimezoneView.swift
│   └── PreferencesScreen+Previews.swift
├── Vaults/VaultsRoute.swift              # case .preferences → PreferencesRoute
├── RootView.swift / MonicaApp.swift      # makePreferences
├── Debug/FakeMonica+Preferences.swift    # new routes, Person preferences, older-instance switch
├── Debug/FakeMonica+Profile.swift        # meJSON writes the preference attributes
└── Resources/Localizable.xcstrings

MonicaTests/
├── Preferences/PreferencesViewModelTests.swift
├── Preferences/PreferencesUiStateTests.swift
├── Data/Preferences/PreferenceFormatsTests.swift
├── Data/Preferences/AccountPreferencesTests.swift      # decoding, old copies, change encoding
├── Data/Profile/ProfileRepositoryPreferencesTests.swift
└── Account/SettingsItemTests.swift                     # extended
```

**Structure Decision**: one folder per feature (`docs/architecture.md`). The page gets
`Preferences/`, and its data types and pure functions get `Data/Preferences/`. Storage and calls stay
in `ProfileRepository`, because they read and write the same person (R3). The page reuses Profile's
`ProfileCardView`, `ProfileNoticeView`, `AccountButton` and `StaleNoticeView` as they are.

## Complexity Tracking

No violation.
