---
description: "Task list for Full-width vault switcher"
---

# Tasks: Full-width vault switcher

**Input**: Design documents from `specs/010-vault-switcher-full-width/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/ui.md

**Tests**: Required (constitution III). The row derivation is tested before the code. No UI tests
(constitution IV): the sheet is covered by previews and a hand check.

**Organization**: US1 (P1) is the sheet with the same content; US2 (P2) is its behaviour at every
size and setting, and the checks.

## Format: `[ID] [P?] [Story] Description`

---

## Phase 1: Setup

- [X] T001 Add `vault_switcher_title` ("Vaults" / "Coffres") and `vault_switcher_close` ("Close" / "Fermer") to `Monica/Resources/Localizable.xcstrings` in English and French, manual extraction state like the neighbouring keys (research.md R5)

---

## Phase 2: User Story 1 - Pick a vault from a list as wide as the screen (P1) 🎯 MVP

**Goal**: the switcher opens a full-width native sheet with the same content as the old menu.

**Independent Test**: open a vault, tap the switcher on the dashboard, People and Knowledge: a sheet
spans the screen, the current vault is checked, choosing a vault, "All vaults" or dismissing behaves
as in spec.md US1.

### Tests

- [X] T002 [P] [US1] Write `MonicaTests/Vaults/VaultSwitcherRowTests.swift` for `VaultSwitcherRow.rows(vaults:current:)` (data-model.md `VaultSwitcherRow`): order kept, only the current vault `isCurrent`, no vault current when the id is nil or unknown, `isDefault` carried, empty list gives no rows, one vault gives one row. It fails until T003

### Implementation

- [X] T003 [US1] Create `Monica/Vaults/VaultSwitcherRow.swift`: the pure `VaultSwitcherRow` (`id`, `name`, `contactCount`, `isDefault`, `isCurrent`) and `static func rows(vaults: [Vault], current: String?) -> [VaultSwitcherRow]`
- [X] T004 [US1] Move the subtitle ("N contacts", then " · Default") of `VaultTopBarView.vaultSubtitle` onto `VaultSwitcherRow` as `subtitle` (same strings `vault_contacts %lld`, `vault_default`) and test it in `MonicaTests/Vaults/VaultSwitcherRowTests.swift` with and without the default mark
- [X] T005 [US1] Create `Monica/Vaults/VaultSwitcherSheetView.swift` per contracts/ui.md: stateless, takes `rows`, `onChoose: (String) -> Void`, `onAllVaults: () -> Void`, `onClose: () -> Void`; a `NavigationStack` with title `vault_switcher_title`, a `List` of rows (`VaultSquare`, wrapping name, subtitle, checkmark hidden from accessibility when current), a final "All vaults" row (`dashboard_all_vaults`, `archivebox`), Close in the cancellation toolbar slot, `.presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.medium, .large])`, rows at least 44 pt, one combined accessibility element per row with the selected trait on the current vault; model it on `Monica/Preferences/PreferencesChoiceSheetView.swift`
- [X] T006 [US1] Edit `Monica/Vaults/VaultTopBarView.swift`: replace the `Menu` of `vaultMenu` by a `Button` with the same label capsule, accessibility label, hint and Large Content Viewer, setting a local `@State isShowingVaults`; present `VaultSwitcherSheetView` with `.sheet`; a row sets the flag to false then calls `onSwitchVault` or `onAllVaults` (research.md R4); remove the old subtitle helper
- [X] T007 [P] [US1] Create `Monica/Vaults/VaultSwitcherSheetView+Previews.swift`: one vault; several vaults with the current marked; a very long name; many vaults; accessibility text size; each in light, dark and French

**Checkpoint**: a sheet replaces the menu on all three screens; tests of rows pass

---

## Phase 3: User Story 2 - Works at every size and setting (P2)

**Goal**: the sheet stays usable with large text, long names, many vaults, VoiceOver, rotation.

**Independent Test**: spec.md US2 scenarios on the simulator.

- [x] T008 [US2] Run the `accessibility-reviewer` agent on `VaultSwitcherSheetView.swift` and `VaultTopBarView.swift` and fix every finding
- [ ] T009 [US2] Check by hand on an iPhone 17 simulator: largest accessibility text size, very long name, more vaults than fit, landscape and rotation with the sheet open, light and dark, French, Reduce Motion, Accessibility Inspector audit, and VoiceOver (focus enters the sheet, rows read name, count, Default and selected, closing returns focus to the switcher, escape gesture closes). Note the results for the pull request
- [ ] T010 [US2] Check the sheet from the dashboard, People and Knowledge, offline (the copy's vaults) and with one vault only

---

## Phase 4: Polish & cross-cutting

- [X] T011 [P] Add one line to `docs/FEATURES.md` with the `feature-documentator` skill
- [ ] T012 [P] Take screenshots (light, dark, accessibility size) with the `take-screenshot` skill for the pull request
- [x] T013 Follow the `definition-of-done` skill: `xcodegen generate && swiftformat . && swiftlint --strict`, unit tests, `scripts/check-coverage.sh` (80%), release build

---

## Dependencies & Execution Order

- T001 first (strings used by T005). T002 before T003 (test first). T003 → T004 → T005 → T006.
  T007 after T005, parallel with T006.
- Phase 3 after Phase 2; Phase 4 after Phase 3.

## Parallel Opportunities

- T002 with T001; T007 with T006; T011 with T012.

## Implementation Strategy

MVP is Phase 2 alone (the sheet with the same content). Phase 3 verifies it at every size before the
pull request.
