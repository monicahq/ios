# Implementation Plan: Remove unused settings entries

**Branch**: `2026-12-14-remove-unused-settings` | **Date**: 2026-12-14 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/023-remove-unused-settings/spec.md`

## Summary

The settings menu is built from one list, `SettingsGroup.all` in `Monica/Account/SettingsItem.swift`,
and `SettingsMenuView` draws whatever the list holds. Removing the Notifications and Export lines
from the "You" group, and the whole "Account" group (Billing is its only line), is therefore a change
of that list. The view, the view model and the routing do not change, because the heading is drawn by
the group and goes with it. The strings only these lines used are deleted from the String Catalog,
the existing unit test is updated to the new counts, and the features list gets one line. No data,
network or screen change.

## Technical Context

**Language/Version**: Swift 6 (language mode 6), Xcode 26

**Primary Dependencies**: none new

**Storage**: N/A

**Testing**: Swift Testing in `MonicaTests`. `SettingsItemTests` already checks the group ids, the item
count and the available items; it is updated to 3 groups and 14 items, and gains one check that no
group is empty and that none of the three removed ids is listed. No UI test (Principle IV).

**Target Platform**: iOS 18+, iPhone

**Project Type**: mobile app (iOS), XcodeGen project

**Performance Goals**: N/A

**Constraints**: the order, icons, wording and "Not available yet" state of every kept line stay as
they are. Group titles stay VoiceOver headings.

**Scale/Scope**: one data file, one test file, one String Catalog, one docs line.

## Constitution Check

| Principle | Check | Status |
|---|---|---|
| I. Simple | Delete four `SettingsItem`/`SettingsGroup` entries and their strings. Nothing added. | ✅ |
| II. Apple practices | View and view model untouched; the menu stays driven by data. | ✅ |
| III. Unit tested | `SettingsItemTests` updated and extended with one check of the removed ids and of empty groups. | ✅ |
| IV. No UI tests | A check by hand and the existing previews ([quickstart.md](quickstart.md)). | ✅ |
| V. Native | SwiftUI only. | ✅ |
| VI. Multilingual | Four unused keys removed (`settings_notifications`, `settings_export`, `settings_billing`, `settings_group_account`) in English and French. No new text. | ✅ |
| VII. Accessible | Fewer rows and one heading less for VoiceOver; the other rows keep their labels, states and 44 pt targets. The `accessibility-reviewer` agent is run on the change. | ✅ |
| VIII. Offline | Shows no instance data. | ✅ |
| API only | No API use. | ✅ |

Re-check after design: still ✅, no violation to justify.

## Project Structure

### Documentation (this feature)

```text
specs/023-remove-unused-settings/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
└── tasks.md
```

### Source Code (repository root)

```text
Monica/Account/SettingsItem.swift            # edited: three items and one group removed
Monica/Resources/Localizable.xcstrings       # edited: four unused keys removed
MonicaTests/Account/SettingsItemTests.swift  # edited: new counts, removed ids, no empty group
docs/FEATURES.md                             # one line (feature-documentator)
```

**Structure Decision**: no new file, type or target.

## Complexity Tracking

No violation.
