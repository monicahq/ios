# Implementation Plan: Open a Contact From the Vault Dashboard

**Branch**: `2026-12-07-vault-dashboard-contact-links` | **Date**: 2026-12-07 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/013-vault-dashboard-contact-links/spec.md`

## Summary

Make every row of Favourite people and Recently viewed on a vault's dashboard open that contact's page,
the same page People and search open. The row becomes a plain button with a chevron; its tap goes
through a new `onOpen` closure up to `VaultRoute.onOpenContact`, which already pushes the contact on the
vaults' navigation stack. Coming back, the dashboard's existing `.task` loads again (copy first, then the
instance's answer), so Recently viewed shows the visit the server recorded. A small pure guard keeps a
double tap from stacking the same page twice. No API change, no new string, no new stored data.

## Technical Context

**Language/Version**: Swift 6 (language mode 6, warnings as errors)

**Primary Dependencies**: SwiftUI, Observation, Foundation; no new package

**Storage**: the existing offline copy (unchanged)

**Testing**: Swift Testing in `MonicaTests`, with the existing fakes (`DashboardViewModelTests`,
`VaultDestinationTests`); no UI tests

**Target Platform**: iOS 18+, iPhone

**Project Type**: mobile app (XcodeGen project `Monica`)

**Performance Goals**: the page opens on tap with the usual push animation; the dashboard shows its rows
at once when coming back (no spinner)

**Constraints**: readable offline (constitution VIII), WCAG 2.2 AA (VII), no logic in screen views (IV)

**Scale/Scope**: 3 view files, 2 small pure helpers, 3 test additions, docs

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Status |
|-----------|-------|--------|
| Product context | Same behaviour as the web dashboard (rows link to the contact); only the existing public API, no new endpoint | Pass |
| I. Simplicity | Reuses `onOpenContact` and the contact page; two tiny pure helpers, no new type, protocol or target | Pass |
| II. Apple practices | Stateless screen gets a closure; `Button` with `.plain` style; no `!` | Pass |
| III. Unit tested | `opensContacts`, `opening(_:)`, reload-after-contact chained in view model tests | Pass |
| IV. No UI tests | Decisions live in pure functions; previews unchanged in states; checked by hand | Pass |
| V. Native | SwiftUI only | Pass |
| VI. Multilingual | No new user-facing text (Button trait spoken by iOS) | Pass |
| VII. Accessible | One element per row with Button trait, ≥ 44 pt, chevron as non-colour cue, `accessibility-reviewer` + Inspector + VoiceOver | Pass |
| VIII. Offline | Opening offline uses the contact page's existing copy; dashboard keeps its copy on return | Pass |

Post-design re-check: unchanged, all pass. No Complexity Tracking needed.

## Project Structure

### Documentation (this feature)

```text
specs/013-vault-dashboard-contact-links/
├── plan.md              # This file
├── research.md          # R1–R5 decisions
├── data-model.md        # No new stored data; two pure helpers
├── quickstart.md        # Checks and by-hand journey
├── contracts/ui.md      # Person rows as buttons
└── tasks.md             # /speckit-tasks
```

### Source Code (repository root)

```text
Monica/Vaults/
├── DashboardSectionView.swift   # person rows of opening sections become buttons with a chevron; onOpen
├── DashboardScreen.swift        # DashboardScreen and DashboardRoute pass onOpen
├── DashboardUiState.swift       # (or DashboardSectionView's kind extension) DashboardSectionKind.opensContacts
├── VaultRoute.swift             # passes onOpenContact to DashboardRoute; [VaultsDestination].opening(_:)
└── VaultsScreen.swift           # open(contact:in:) uses opening(_:)

MonicaTests/Vaults/
├── DashboardViewModelTests.swift   # loading again after a contact's page: copy kept, new order shown
├── VaultDestinationTests.swift     # opening(_:) appends, ignores the same contact on top
└── (opensContacts test, next to the kind's other tests)

docs/FEATURES.md                     # one line under Vault
specs/006-vault-dashboard/contracts/ui.md   # note that person rows now open the contact (point to 013)
```

**Structure Decision**: single iOS app target `Monica` with tests in `MonicaTests`; the change stays in
`Monica/Vaults`, next to the dashboard it extends.

## Complexity Tracking

None.
