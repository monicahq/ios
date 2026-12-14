# UI contract: vault switcher sheet

**Switcher (top bar)**: the same capsule as today (vault square, name on up to two lines, chevron),
now a plain `Button`. Label: the vault's name, or "Switch vault" until it is known. Hint: "Switch
vault". Large Content Viewer unchanged.

**Sheet**: navigation title "Vaults" (heading), "Close" button (cancellation action), a `List`:

| Row | Content | VoiceOver |
|---|---|---|
| Each vault | square, name (wraps), "N contacts · Default", checkmark if current | "name, N contacts, Default", selected if current, button |
| All vaults | archive icon, "All vaults" | "All vaults", button |

**Behaviour**: choosing another vault closes the sheet then switches; the current vault closes the
sheet and stays; "All vaults" closes then opens the vaults list; swipe down, Close or the escape
gesture closes with no change.

**Sizes**: `[.medium, .large]`; `[.large]` at accessibility text sizes; rows at least 44 pt; the
list scrolls.

**States to preview**: one vault; several vaults, current marked; very long name; many vaults;
accessibility size; light, dark, French.
