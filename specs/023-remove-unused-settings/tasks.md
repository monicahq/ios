---
description: "Tasks for Remove unused settings entries"
---

# Tasks: Remove unused settings entries

**Input**: Design documents from `specs/023-remove-unused-settings/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, quickstart.md

**Tests**: `SettingsItemTests` is updated and extended (plan.md, R4). No UI tests (Principle IV): a
check by hand.

**Organization**: one user story. The view and the view model do not change.

## Phase 1: User Story 1 - A settings menu with only useful lines (Priority: P1) 🎯 MVP

**Independent Test**: quickstart steps 1 to 5.

- [X] T001 [US1] In `Monica/Account/SettingsItem.swift`, remove the `notifications` and `export` items
  from the `you` group and the whole `account` group (its only item is `billing`), as in the After
  column of [data-model.md](data-model.md). Update the doc comment of `SettingsGroup.all` if it
  mentions the removed lines.
- [X] T002 [P] [US1] In `Monica/Resources/Localizable.xcstrings`, delete the keys
  `settings_notifications`, `settings_export`, `settings_billing` and `settings_group_account`
  (English and French), after a search shows nothing else uses them.
- [X] T003 [P] [US1] In `MonicaTests/Account/SettingsItemTests.swift`, change the group ids to
  `["you", "contacts", "possessions"]` and the item count to 14, and add a test that none of
  `notifications`, `export` and `billing` is listed and that every group has at least one item.

**Checkpoint**: the menu lists 14 lines in 3 groups and the unit tests pass.

## Phase 2: Polish

- [ ] T004 Check by hand (quickstart steps 2 to 5): menu content in English and French, Profile,
  Preferences and Logs still open, largest text size, VoiceOver. Run the `accessibility-reviewer`
  agent on the change.
- [X] T005 Add one line to `docs/FEATURES.md` (`feature-documentator` skill).
- [ ] T006 Run the definition of done (`definition-of-done` skill): format, SwiftLint, unit tests,
  coverage, and the release build.

## Dependencies

T001 → T003 (the test checks the new list). T002 is independent. T004 needs T001 and T002. T005 and
T006 come last.
