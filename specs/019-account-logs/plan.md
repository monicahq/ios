# Implementation Plan: Account Logs

**Branch**: `2026-12-10-account-logs` | **Date**: 2026-12-10 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/019-account-logs/spec.md`

## Summary

The settings menu's **Logs** item opens a new settings page, as Profile and Preferences do. The page
shows the web's two sections:

- **Activity**: the account log, newest first, loaded 50 at a time as the person scrolls, with
  repeated rows dropped.
- **Emails sent**: the five most recent emails with their delivery status, plus **Browse all emails**,
  which opens a full list that is also paged.

An email opens on its own screen, and its copy (HTML the instance has already cleaned) is turned into
plain text by a pure function, with no web view. Everything is read only, through the existing
`GET /logs`, `GET /emails-sent` and `GET /emails-sent/{id}`. The offline copy gains one model in
schema V7, `CachedAccountPart`, which keeps the first page of Activity, the five recent emails, and up
to 20 email copies that were opened. The copy is erased by the existing single erasure point.

## Technical Context

**Language/Version**: Swift 6 (language mode 6, complete concurrency checking), Xcode 26

**Primary Dependencies**: SwiftUI, Observation, SwiftData (the existing offline copy), Foundation
(`RelativeDateTimeFormatter` through `relativeTime`, `DateFormatter`). There is no new package.

**Storage**: offline schema V7, with the new `CachedAccountPart` and a lightweight stage from V6
(research R3). Later pages stay in memory.

**Testing**: Swift Testing in `MonicaTests` against `FakeMonica`, with an injected clock. There are
no UI tests.

**Target Platform**: iOS 18+, iPhone

**Project Type**: mobile app (iOS), XcodeGen project

**Performance Goals**: the page shows its copy at once, and the next page is asked before the end of
the list is reached. Scrolling 200 entries never blocks the screen (SC-004).

**Constraints**:

- Readable offline (Principle VIII).
- WCAG 2.2 AA.
- No web view (Principle V).
- Nothing written to the instance (FR-007).
- No status computed again on the phone (research R1).

**Scale/Scope**: one page and two pushed screens, three view models, one repository, one shared paged
list, one text converter, one schema version, and about 28 strings (en + fr), 22 of them from the
web's `lang/fr_FR.json`.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Status |
|---|---|---|
| I. Simple | One repository for the page. One model for three kinds of kept part. `PagedList` has two real consumers (Activity and the full email list). The email text is a small pure function rather than an HTML engine. The schema stage is lightweight. | ✅ |
| II. Apple practices | Three `@Observable @MainActor` view models, each with one `state`. Stateless screens. Injected repository and clock. `NavigationStack` with typed destinations, `List`, `.refreshable`. No `!`. | ✅ |
| III. Unit tested | Tests cover every state and event of the three view models, `PagedList` (repeats, completeness), `EmailText` (tags, entities, blocks, whitespace), decoding (null fields, unknown status, a row that cannot be read), the repository (copy written and read, limit of 20, 404 deletes), the V6 → V7 migration, the menu item and the fake's routes. | ✅ |
| IV. No UI tests | Every state in [contracts/ui.md](contracts/ui.md) comes from a view model test. There are previews in light and dark for each state. | ✅ |
| V. Native | SwiftUI `Text` for the copy. No `WKWebView`, and no `NSAttributedString` HTML import (research R6). | ✅ |
| VI. Multilingual | Every string is in en + fr, reusing the web's texts and translations (R10). Dates are formatted with Foundation in the phone's locale (R5). | ✅ |
| VII. Accessible | Headings, rows read as one element with the exact date, a status that is a word (never colour alone), an announced footer with a Try again reachable without scrolling gestures, 44 pt targets, Dynamic Type, contrast of the status capsules. The reviewer agent and the Inspector audit are run. | ✅ |
| VIII. Offline | The copy shows at once with "Not up to date". Each record carries the five sync fields. The copy is erased by `OfflineCopy.erase()` with no new code. Later pages say a connection is needed. The email copies are capped at 20. The page writes nothing, so no exception is needed. | ✅ |
| API only | Only existing, documented endpoints are used. No Monica change is needed. | ✅ |

Re-check after design: still ✅, with no violation to justify.

## Project Structure

### Documentation (this feature)

```text
specs/019-account-logs/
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
├── Account/SettingsItem.swift              # SettingsPage.logs; the Logs item gets its page
├── Data/Logs/                              # new
│   ├── LogEntry.swift                      # LogEntry, EmailSent, EmailDeliveryStatus, KeptActivity,
│   │                                       #   KeptEmails, decoding
│   ├── PagedList.swift                     # append without repeats, completeness (pure)
│   ├── EmailText.swift                     # HTML copy → plain text (pure)
│   └── AccountLogsRepository.swift         # the three calls, the copy, the limit of 20
├── Data/Offline/OfflineSchemaV7.swift      # new: CachedAccountPart
├── Data/Offline/OfflineSchema.swift        # OfflineSchema = V7, the stage V6 → V7, typealias
├── Logs/                                   # new feature folder
│   ├── LogsUiState.swift                   # LogsUiState, EmailsUiState, EmailUiState, Footer, labels
│   ├── LogsViewModel.swift
│   ├── EmailsViewModel.swift
│   ├── EmailViewModel.swift
│   ├── LogsScreen.swift                    # LogsRoute + stateless LogsScreen, LogsDestination
│   ├── LogRowView.swift
│   ├── EmailRowView.swift                  # the row and the status capsule
│   ├── EmailsScreen.swift
│   ├── EmailScreen.swift
│   └── LogsScreen+Previews.swift
├── Vaults/VaultsRoute.swift                # case .logs → LogsRoute
├── RootView.swift / MonicaApp.swift        # makeLogs, makeEmails, makeEmail
├── Debug/FakeMonica+Logs.swift             # new routes and cases (research R11)
├── Debug/FakeMonica.swift                  # dispatch to the new routes
└── Resources/Localizable.xcstrings

MonicaTests/
├── Logs/LogsViewModelTests.swift
├── Logs/LogsViewModelOfflineTests.swift
├── Logs/EmailsViewModelTests.swift
├── Logs/EmailViewModelTests.swift
├── Logs/LogsUiStateTests.swift
├── Data/Logs/PagedListTests.swift
├── Data/Logs/EmailTextTests.swift
├── Data/Logs/LogDecodingTests.swift
├── Data/Logs/AccountLogsRepositoryTests.swift
├── Data/Offline/OfflineSchemaV7Tests.swift
└── Account/SettingsItemTests.swift         # extended
```

**Structure Decision**: one folder per feature (`docs/architecture.md`). The screens go in `Logs/`,
and the data types, the pure functions and the repository go in `Data/Logs/`. The page reuses
`ProfileCardView`, `AccountButton` and `StaleNoticeView` from Profile and the offline folder as they
are.

## Complexity Tracking

No violation.
