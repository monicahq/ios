# Implementation Plan: Full-width vault switcher

**Branch**: `2026-12-14-vault-switcher-full-width` | **Date**: 2026-12-14 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/010-vault-switcher-full-width/spec.md`

## Summary

The vault switcher of the shared top bar (`VaultTopBarView`, used by the dashboard, People and
Knowledge) stops opening the system `Menu`, a small card that cuts long names, and opens a native
sheet instead: a navigation title, a Close button, one row per vault (name, "N contacts · Default",
a checkmark on the current vault) and an "All vaults" row. The sheet uses the screen's full width and
follows the app's existing sheet pattern (`PreferencesChoiceSheetView`: `[.medium, .large]` detents,
`[.large]` at accessibility text sizes). What the rows say is a pure function of the vaults and the
current vault, unit tested; what a choice does (switch, stay, all vaults) already lives in
`VaultDestination.switching(to:on:)` and the routes, and does not change. No data, API or offline
change.

## Technical Context

**Language/Version**: Swift 6 language mode, Xcode (latest stable)

**Primary Dependencies**: SwiftUI (`sheet`, `presentationDetents`, `NavigationStack`, `List`); no new
package

**Storage**: N/A (the vaults come from the existing offline copy through the screens' state)

**Testing**: Swift Testing in `MonicaTests`; no UI tests

**Target Platform**: iOS 18+, iPhone

**Project Type**: mobile app (native iOS)

**Performance Goals**: the sheet opens instantly (no request of its own)

**Constraints**: WCAG 2.2 AA; English and French; no `!`; same content as today's menu

**Scale/Scope**: one new view, one new pure file, one edited view, two new strings

## Constitution Check

| Principle | How the plan meets it |
|---|---|
| Product context | Same word ("vault"), no API involved |
| I. Simplicity | No package, protocol or target. The top bar stays stateless but for the sheet's presented flag; the three screens and their routes are untouched. One pure type for the rows |
| II. Apple practices | System sheet, detents, `List`, standard toolbar close button, system text styles, SF Symbols; HIG's guidance for choosing among items |
| III. Unit tested | `VaultSwitcherRow` derivation (name, subtitle with and without "Default", current mark, order, empty and single vault); the choice already covered by `VaultDestinationTests`. See research R3 for what has no test and why |
| IV. No UI tests | Previews of the sheet (light, dark, French, accessibility size, long name, many vaults); checked by hand |
| V. Native | SwiftUI only |
| VI. Multilingual | Two new keys (title, close) in en and fr; existing keys reused for the rest |
| VII. Accessible | Heading title, one element per row with selected trait and spoken subtitle, 44 pt rows, Close button, escape action, wrapping names, accessibility detents, system focus handling; reviewer agent, Inspector, VoiceOver by hand |
| VIII. Offline | Vaults come from the same copy; no new data. No exception used |

**Result**: PASS before and after design. No complexity to justify.

## Project Structure

### Documentation (this feature)

```text
specs/010-vault-switcher-full-width/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/ui.md
├── checklists/requirements.md
└── tasks.md             # /speckit-tasks
```

### Source Code (repository root)

```text
Monica/
├── Vaults/
│   ├── VaultTopBarView.swift            # EDIT: Button opening the sheet instead of Menu
│   ├── VaultSwitcherSheetView.swift     # NEW: the stateless sheet
│   ├── VaultSwitcherRow.swift           # NEW: pure rows (title, subtitle, isCurrent)
│   └── VaultSwitcherSheetView+Previews.swift  # NEW
└── Resources/Localizable.xcstrings      # 2 new keys, en + fr
MonicaTests/Vaults/VaultSwitcherRowTests.swift   # NEW
docs/FEATURES.md                          # one line
```

**Structure Decision**: next to the top bar, in `Monica/Vaults`. The presented flag is a local
`@State` of the top bar: it is pure presentation, shared by three screens whose view models should
not each learn about it (research R2).

## Complexity Tracking

No violation.
