# Implementation Plan: Settings Menu and Profile Screen

**Branch**: `2026-12-08-contact-menu-profile` | **Date**: 2026-12-08 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/017-settings-menu-profile/spec.md`

## Summary

The account button opens a settings menu sliding in from the left (the design's panel), drawn by the
app over the signed-in screens, in place of today's account sheet. It lists the web's 17 settings in
four groups; only Profile is available, the others are greyed and announced as not available yet. The
menu keeps the instance and Log out. Profile is a settings page the menu switches to: names (`PUT
/me`), photo (`POST`/`DELETE /me/photo`, picture prepared on the phone), email change and account
deletion with the password (`PUT /me/email`, `DELETE /me`), all on Monica `main` since
monicahq/monica#8163. The profile is kept in the offline copy (schema V6); photos stay in memory.

## Technical Context

**Language/Version**: Swift 6 (language mode 6, complete concurrency checking), Xcode 26

**Primary Dependencies**: SwiftUI, Observation, SwiftData (offline copy), PhotosUI (`PhotosPicker`),
ImageIO (picture preparation). No new package.

**Storage**: offline copy (SwiftData, encrypted, schema V5 → V6 with `CachedProfile`); Keychain `Session`
(name and email updated after a change); photos in memory only.

**Testing**: Swift Testing in `MonicaTests` against `FakeMonica`; no UI tests.

**Target Platform**: iOS 18+, iPhone

**Project Type**: mobile app (iOS), XcodeGen project

**Performance Goals**: menu opens in one animation frame budget (no network wait); Profile shows the
copy at once (< 1 s offline, SC-004)

**Constraints**: offline readable (Principle VIII); WCAG 2.2 AA; passwords never stored or logged;
picture ≤ 5 MB, JPEG

**Scale/Scope**: 3 new screens/sheets (menu, Profile, deletion sheet), 1 repository, 2 view models
(one new, one extended), ~45 new strings (en + fr)

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Status |
|---|---|---|
| I. Simple | No new target or package. One repository (`ProfileRepository`), one new view model; `AccountViewModel` extended rather than a new menu view model. The menu is a plain overlay, no drawer library. | ✅ |
| II. Apple practices | `@Observable @MainActor` view models with one `state`; stateless `SettingsMenuView`, `ProfileScreen`, `DeleteAccountSheetView`; repository as single source; injected `SessionManager`, `OfflineCopy`, clock; `PhotosPicker`, `.alert` with `SecureField`; no `!`. The side panel is a custom presentation (no system equivalent), chosen to match the requested design (research R1). | ✅ |
| III. Unit tested | Tests for `AccountViewModel`, `ProfileViewModel`, `ProfileRepository`, `preparedPhoto`, `SettingsItem`, schema V6, `SessionManager.accountDeleted/updatePerson`, 429 mapping. | ✅ |
| IV. No UI tests | Every state in `ProfileUiState`/`AccountUiState`, tested; previews light/dark for each screen. | ✅ |
| V. Native | SwiftUI only. | ✅ |
| VI. Multilingual | All new strings en + fr, from `lang/en.json` / `lang/fr_FR.json` when the web has them. | ✅ |
| VII. Accessible | Modal panel with escape, focus management, alternatives to the drag, disabled items with value, headers, 44 pt, Dynamic Type, Reduce Motion; reviewer agent + Inspector audit. | ✅ |
| VIII. Offline | `CachedProfile` with the five sync fields, shown at once with "Not up to date"; erased by the single erasure point; writes reach the instance first. Exceptions used: account deletion and every write (named by the principle). Photos not kept (existing rule, R5). | ✅ |

Re-check after design: still ✅, no violation to justify.

## Project Structure

### Documentation (this feature)

```text
specs/017-settings-menu-profile/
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
├── Account/
│   ├── AccountUiState.swift          # + email, photo, isMenuOpen, page
│   ├── AccountViewModel.swift        # + menu and page events, reloadProfile
│   ├── SettingsItem.swift            # new: groups, items, SettingsPage
│   ├── SettingsMenuView.swift        # new: the panel (stateless)
│   └── AccountSheetView.swift        # removed (replaced by the menu; its alerts/instance sheet move)
├── Profile/                          # new feature folder
│   ├── ProfileUiState.swift
│   ├── ProfileViewModel.swift
│   ├── ProfileScreen.swift           # route + stateless screen
│   ├── ProfileScreen+Previews.swift
│   ├── DeleteAccountSheetView.swift
│   └── PhotoPreparation.swift        # preparedPhoto(_:)
├── Data/Profile/
│   ├── Profile.swift                 # domain value + MeResource decoding
│   └── ProfileRepository.swift
├── Data/Offline/OfflineSchemaV6.swift # CachedProfile, stage V5→V6
├── Data/ApiError.swift               # 429 → tooManyAttempts
├── Auth/AuthError.swift              # + tooManyAttempts
├── Auth/SessionManager.swift         # + accountDeleted(), updatePerson(_:), SignOutReason.accountDeleted
├── Vaults/VaultsScreen.swift         # VaultsRoute: menu overlay, page switch; account button photo
├── Vaults/VaultTopBarView.swift      # account button photo
├── Welcome/WelcomeViewModel.swift    # accountDeleted message
├── Debug/FakeMonica+Profile.swift    # /me routes and switches
├── MonicaApp.swift / RootView.swift  # ProfileRepository wiring
└── Resources/Localizable.xcstrings

MonicaTests/
├── Account/AccountViewModelTests.swift      # extended
├── Account/SettingsItemTests.swift
├── Profile/ProfileViewModelTests.swift
├── Profile/PhotoPreparationTests.swift
├── Data/Profile/ProfileRepositoryTests.swift
├── Offline/…                                # V6 migration and erasure
└── Auth/SessionManagerTests.swift           # extended
```

**Structure Decision**: one folder per feature as in `docs/architecture.md`: the menu stays in
`Account/` (it replaces the account sheet and reuses its view model), Profile gets `Profile/`, its data
`Data/Profile/`.

## Complexity Tracking

No violation.
