# Research: Full-width vault switcher

## R1. A sheet, not a hand-drawn full-width menu

- **Decision**: the switcher opens a system sheet with `[.medium, .large]` detents (`[.large]` at
  accessibility sizes).
- **Rationale**: Android PR #45 stretches a card under the top bar. On iPhone the HIG offers menus
  (small, system drawn, truncating) and sheets for choosing among items; a sheet spans the width,
  gives names room to wrap, and the app already uses this pattern for choices
  (`PreferencesChoiceSheetView`), so VoiceOver, Reduce Motion, dismissal and Dark Mode come for free.
- **Alternatives considered**: a `popover` (iPhone adapts it to a sheet anyway); an overlay drawn
  under the top bar (not native, needs its own focus, escape and dismissal handling); keeping the
  `Menu` (the problem to solve).

## R2. Where the presented flag lives

- **Decision**: `@State private var isShowingVaults` in `VaultTopBarView`.
- **Rationale**: it is one transient presentation bit, identical on three screens. Putting it in
  three view models would triplicate state and tests for no decision. Every decision (rows, what a
  choice does) is outside the view.
- **Alternatives considered**: a flag in each view model (three copies, principle I).

## R3. What gets a unit test

- **Decision**: a pure `VaultSwitcherRow` built from `[Vault]` and the current id, tested for text,
  order and current mark. The choice's effect is `VaultDestination.switching(to:on:)`, already tested
  ("choosing the vault shown changes nothing").
- **Rationale**: constitution IV: views stay thin. Opening and closing the sheet is SwiftUI
  presentation with no logic; it is covered by previews and the hand check, not a test.
- **Alternatives considered**: a view model for the sheet (no state or decision to hold).

## R4. Choosing closes the sheet first

- **Decision**: the row sets the flag to false then calls the closure.
- **Rationale**: the route replaces the navigation path on a switch; dismissing first avoids a sheet
  left over a replaced screen.

## R5. Wording

- **Decision**: reuse `dashboard_all_vaults`, `vault_contacts %lld`, `vault_default`,
  `dashboard_switch_vault` (accessibility hint). New: `vault_switcher_title` ("Vaults" / "Coffres")
  and `vault_switcher_close` ("Close" / "Fermer"). French follows the existing catalog's word for
  vault.
