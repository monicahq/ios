---

description: "Tasks to open a contact from the vault dashboard"
---

# Tasks: Open a Contact From the Vault Dashboard

**Input**: Design documents from `specs/013-vault-dashboard-contact-links/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/ui.md, quickstart.md

**Tests**: Required by the constitution (Principle III): every pure helper and view model behaviour
gets Swift Testing tests in `MonicaTests`, written before the code they cover. No UI tests (IV).

**Organization**: Tasks are grouped by user story. US1 and US2 share the same row code (the two
sections are the same kind of list), so the shared wiring is in Foundational.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1, US2, US3)

## Phase 1: Setup

- [X] T001 Run `xcodegen generate` and the unit tests once on branch `2026-12-07-vault-dashboard-contact-links` to confirm a green start (commands in `specs/013-vault-dashboard-contact-links/quickstart.md`)

---

## Phase 2: Foundational (shared by every story)

**Purpose**: the two pure helpers and the closure path from a dashboard row to `VaultRoute.onOpenContact`.

### Tests first

- [X] T002 [P] Create `MonicaTests/Vaults/DashboardUiStateTests.swift` with a test that `DashboardSectionKind.opensContacts` (data-model.md, `DashboardSectionKind.opensContacts`) is true for `.favourites` and `.recent` and false for `.timeline` and `.attention`; it fails to build until T004
- [X] T003 [P] Add tests to `MonicaTests/Vaults/VaultDestinationTests.swift` for `[VaultsDestination].opening(_:)` (data-model.md, `[VaultsDestination].opening(_:)`): the contact is appended above a vault, above search and above another contact; the path is unchanged when the same contact (same vault and contact id) is already on top; a different contact on top still appends

### Implementation

- [X] T004 [P] Add `var opensContacts: Bool` to `DashboardSectionKind` in `Monica/Vaults/DashboardUiState.swift`, with a doc comment pointing to `specs/013-vault-dashboard-contact-links/research.md` R2 (makes T002 pass)
- [X] T005 [P] Add `func opening(_ contact: ContactDestination) -> [VaultsDestination]` to the `[VaultsDestination]` extension in `Monica/Vaults/VaultRoute.swift` (research.md R4), and make `open(contact:in:)` in `Monica/Vaults/VaultsScreen.swift` set `path = path.opening(...)` (makes T003 pass)
- [X] T006 Add `let onOpen: (String) -> Void` to `DashboardSectionView` in `Monica/Vaults/DashboardSectionView.swift`; pass it from `DashboardScreen` (new `onOpenContact: (String) -> Void` with a no-op default so previews keep compiling) and `DashboardRoute` in `Monica/Vaults/DashboardScreen.swift`; pass `onOpenContact` from `VaultRoute` to `DashboardRoute` in `Monica/Vaults/VaultRoute.swift` and update `VaultRoute.onOpenContact`'s doc comment ("from People or the dashboard")

**Checkpoint**: builds; T002 and T003 pass; rows still look and behave as before.

---

## Phase 3: User Story 1 - Open a favourite from the dashboard (Priority: P1) 🎯 MVP

**Goal**: tapping a Favourite people row opens that contact's page; Back returns to the dashboard as left.

**Independent Test**: tap the first favourite → their page; Back → same scroll and folds (quickstart step 1).

- [X] T007 [US1] In `rows(_:)` of `Monica/Vaults/DashboardSectionView.swift`, when `kind.opensContacts`, wrap each `.people` row in `Button { onOpen(person.id) } label: { … }` with `.buttonStyle(.plain)` and a full-width `contentShape`; keep it one VoiceOver element (name, "when", Button trait) as in `specs/013-vault-dashboard-contact-links/contracts/ui.md`; Timeline and Needs your attention rows stay inert
- [X] T008 [US1] Add the trailing `chevron.right` (footnote semibold, `Color.groupedMuted`, `accessibilityHidden(true)`) to the row of an opening section, after the "when", staying on the trailing edge at accessibility sizes, in `Monica/Vaults/DashboardSectionView.swift` (contracts/ui.md, research.md R5)
- [ ] T009 [US1] Check the previews in `Monica/Vaults/DashboardScreen+Previews.swift` (light, dark, largest accessibility size) show the chevron on Favourite people and Recently viewed rows only

**Checkpoint**: US1 works by hand (quickstart steps 1, 3, 4).

---

## Phase 4: User Story 2 - Go back to somebody I just looked at (Priority: P1)

**Goal**: Recently viewed rows open the contact (done by T007, same row code); coming back, the dashboard loads again and shows the instance's new order without a spinner.

**Independent Test**: tap the second recently viewed person, Back → they are first, "Today" (quickstart step 2).

- [X] T010 [US2] Add a test to `MonicaTests/Vaults/DashboardViewModelTests.swift`: load with a Recently viewed answer [Nora, Chandler]; change the fake's answer to [Chandler, Nora]; hold the second load's answer (as `the copy shows at once, before the instance answers` does) and check `.recent` is `.loaded([Nora, Chandler], staleSince: nil)` meanwhile, never `.loading`; release it and check `.recent` lists Chandler first (research.md R3, spec FR-005)
- [X] T011 [US2] (T010 passed: no change needed) If T010 fails, fix `loadSection` in `Monica/Vaults/DashboardViewModel.swift` so a reload keeps the shown section until the instance answers; otherwise no production change (research.md R3 expects none)

**Checkpoint**: US1 and US2 both work; Recently viewed reflects the visit on return.

---

## Phase 5: User Story 3 - Open a contact from the offline dashboard (Priority: P2)

**Goal**: offline, a row opens the contact's page from its copy or the connection error; the dashboard keeps its copy and order on return.

**Independent Test**: airplane mode, relaunch, tap a contact opened before → their page, "Not up to date" (quickstart step 5).

- [X] T012 [US3] Add a test to `MonicaTests/Vaults/DashboardViewModelTests.swift`: offline with a kept copy, load twice (as after coming back from a contact's page) and check every section stays `.loaded` from the copy with its `staleSince` and the same Recently viewed order (spec US3 scenario 3)

**Checkpoint**: all stories work; the contact page's own offline behaviour is unchanged (`specs/009-contact-view`).

---

## Phase 6: Polish & Cross-Cutting Concerns

- [X] T013 [P] Update `specs/006-vault-dashboard/contracts/ui.md`: replace "Rows are not tappable (no target screen yet), so they draw no chevron." with a note that Favourite people and Recently viewed rows open the contact and draw a chevron, see `specs/013-vault-dashboard-contact-links/contracts/ui.md`
- [X] T014 [P] Add a line to `docs/FEATURES.md` with the `feature-documentator` skill: "Vault: Tapping a person under Favourite people or Recently viewed on the dashboard opens their page."
- [X] T015 Run the `accessibility-reviewer` agent on the change and fix what it finds in `Monica/Vaults/DashboardSectionView.swift`
- [X] T016 Follow the `definition-of-done` skill: `xcodegen generate && swiftformat . && swiftlint --strict`, unit tests, `scripts/check-coverage.sh` (≥ 80%)
- [ ] T017 Reinstall and relaunch the app on the simulator and run every by-hand step of `specs/013-vault-dashboard-contact-links/quickstart.md`, VoiceOver and the Accessibility Inspector audit included; take screenshots with the `take-screenshot` skill for the pull request

---

## Dependencies & Execution Order

- **Setup (T001)** → **Foundational (T002–T006)** → **US1 (T007–T009)** → **US2 (T010–T011)** and **US3 (T012)** → **Polish (T013–T017)**
- US2's tap comes from T007 (shared row code); its own tasks are about reloading, independent of US1's look.
- US3 needs only Foundational and T007; T010 and T012 edit the same test file, so they run one after the other.

### Parallel opportunities

- T002 and T003 (two test files); then T004 and T005 (two source files).
- T013 and T014 (docs) while T015 runs.

```text
Together: T002 (DashboardUiStateTests.swift)  |  T003 (VaultDestinationTests.swift)
Together: T004 (DashboardUiState.swift)       |  T005 (VaultRoute.swift + VaultsScreen.swift)
```

## Implementation Strategy

1. **MVP**: Setup + Foundational + US1 → favourites open their page; validate by hand.
2. **US2**: the reload test guards Recently viewed's new order (no production change expected).
3. **US3**: the offline test guards the copy on return.
4. **Polish**: docs, accessibility review, definition of done, by-hand checks, then a pull request with the `pull-requests` skill.
