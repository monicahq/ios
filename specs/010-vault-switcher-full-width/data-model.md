# Data Model: Full-width vault switcher

No stored data. One derived value.

## VaultSwitcherRow (pure, not stored)

| Field | Meaning |
|---|---|
| `vault` | the vault (id, name, colour, contact count, default mark) |
| `isCurrent` | the vault is the one shown by the screen |

`rows(vaults:current:)` keeps the vaults' order. `subtitle` is built from the vault, as the old menu's `vaultSubtitle` did: "N contacts", then " · Default" when `isDefault`.

No state transition: choosing a row leads to `VaultDestination.switching(to:on:)`.
