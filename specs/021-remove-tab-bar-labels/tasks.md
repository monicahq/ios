---
description: "Tasks for Vault tab bar without labels"
---

# Tasks: Vault tab bar without labels

**Input**: Design documents from `specs/021-remove-tab-bar-labels/`

**Prerequisites**: plan.md, spec.md, research.md, quickstart.md

**Tests**: No new unit test: no view model, repository or non-UI logic changes (plan.md). No UI tests
(Principle IV): previews and a check by hand.

**Organization**: one view changes. US2 (names kept) is already satisfied by the existing code and is
verified, never removed, in the same commit as US1.

## Phase 1: User Story 1 - Navigate with icons only (Priority: P1) 🎯 MVP

**Independent Test**: quickstart steps 1 to 3.

- [X] T001 [US1] In `Monica/Vaults/VaultTabBarView.swift`, remove the `Text(title)` and its
  `isAccessibilitySize` branch from `tab(_:symbol:tab:)`, the `VStack` around the symbol, and the
  unused `dynamicTypeSize` environment property. Keep the filled symbol, the capsule, the 54 pt
  minimum height, `.accessibilityLabel`, `.isSelected` and the Large Content Viewer. Update the
  comment about the selected tab (filled symbol, no heavier label).
- [X] T002 [P] [US1] Create `Monica/Vaults/VaultTabBarView+Previews.swift` (SPDX header) with previews
  of `VaultTabBarView`: People selected in light, dark, French, and `.dynamicTypeSize(.accessibility5)`.

**Checkpoint**: the bar is icon-only and still navigates.

## Phase 2: User Story 2 - Names for VoiceOver and Large Content Viewer (Priority: P1)

- [ ] T003 [US2] Check by hand, with VoiceOver and the Large Content Viewer (quickstart steps 4 and 5),
  that every tab and the Add button keep their name and state. Run the `accessibility-reviewer` agent
  on the change and the Accessibility Inspector audit (quickstart step 6).

## Phase 3: Polish

- [X] T004 Add one line to `docs/FEATURES.md` (`feature-documentator` skill).
- [ ] T005 Run the definition of done (`definition-of-done` skill): format, SwiftLint, unit tests,
  coverage, and the release build.

## Dependencies

T001 → T003. T002 is independent of T001's code but previews need it to show the result. T004 and T005
come last.
