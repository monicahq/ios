# Implementation Plan: Vault tab bar without labels

**Branch**: `2026-12-14-remove-tab-bar-labels` | **Date**: 2026-12-14 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/021-remove-tab-bar-labels/spec.md`

## Summary

The vault tab bar (`Monica/Vaults/VaultTabBarView.swift`) shows its four tabs as SF Symbols with no
text under them, as the Android app does since its PR 47. One file of UI changes. The spoken names
(`accessibilityLabel`) and the Large Content Viewer names already exist and stay, so VoiceOver and
long-press users lose nothing. The current tab is still marked by its filled symbol and the capsule.
No data, view model, string or network change.

## Technical Context

**Language/Version**: Swift 6 (language mode 6), Xcode 26

**Primary Dependencies**: SwiftUI only. No new package.

**Storage**: N/A

**Testing**: no new unit test, since no view model, repository or non-UI type changes (Principle III
covers non-UI code; Principle IV forbids UI tests). The change is checked by previews and by hand
([quickstart.md](quickstart.md)). The existing suite must still pass.

**Target Platform**: iOS 18+, iPhone

**Project Type**: mobile app (iOS), XcodeGen project

**Performance Goals**: N/A

**Constraints**: WCAG 2.2 AA, native look (SF Symbols, system colours, `Color.ink` and
`Color.hairline` already used), touch targets of at least 44 pt, text size capped at `xxLarge` for the
bar as today.

**Scale/Scope**: one view, one new preview file.

## Constitution Check

| Principle | Check | Status |
|---|---|---|
| I. Simple | Delete the `Text` and its `isAccessibilitySize` branch. Nothing added. | ✅ |
| II. Apple practices | The view stays stateless. System symbols, `accessibilityShowsLargeContentViewer`, the tab bar trait. | ✅ |
| III. Unit tested | No logic changes, so no new test is owed. Existing tests run in the definition of done. | ✅ |
| IV. No UI tests | Previews and a check by hand. | ✅ |
| V. Native | SwiftUI and SF Symbols. | ✅ |
| VI. Multilingual | No new text. The names reuse `dashboard_tab_*`, `dashboard_tabs` and `dashboard_add_contact` (en + fr). | ✅ |
| VII. Accessible | Names kept for VoiceOver and the Large Content Viewer, `.isSelected` kept, filled symbol is the non-colour cue, 54 pt targets. The `accessibility-reviewer` agent and the Inspector audit are run. | ✅ |
| VIII. Offline | Shows no instance data. | ✅ |
| API only | No API use. | ✅ |

Re-check after design: still ✅, no violation to justify.

## Project Structure

### Documentation (this feature)

```text
specs/021-remove-tab-bar-labels/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
└── tasks.md
```

### Source Code (repository root)

```text
Monica/Vaults/
├── VaultTabBarView.swift           # edited: no visible label
└── VaultTabBarView+Previews.swift  # new: light, dark, French, largest text
docs/FEATURES.md                    # one line (feature-documentator)
```

**Structure Decision**: no new folder, type or target. A preview file next to the view follows the
`*+Previews.swift` convention of the project.

## Complexity Tracking

No violation.
