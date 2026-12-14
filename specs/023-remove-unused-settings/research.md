# Research: Remove unused settings entries

## R1. Where the menu comes from

- **Decision**: remove the entries from `SettingsGroup.all`; leave `SettingsMenuView` as it is.
- **Rationale**: the view loops over `SettingsGroup.all` and draws each group's heading and rows
  itself, so a removed group leaves no heading and no gap. A guard that hides empty groups would be
  code for a case that cannot happen once the list is right.
- **Alternatives**: filter the list at display time (rejected: keeps dead entries); a flag on
  `SettingsItem` to hide an item (rejected: one more concept for three lines).

## R2. The edge case about a removed page

- **Decision**: no code for it.
- **Rationale**: `SettingsPage` only has `profile`, `preferences` and `logs`. The three removed lines
  had `page: nil`, so no state, saved selection or route can point at them. The edge case of the spec
  holds by construction.
- **Alternatives**: none needed.

## R3. Strings

- **Decision**: delete `settings_notifications`, `settings_export`, `settings_billing` and
  `settings_group_account` from `Localizable.xcstrings`.
- **Rationale**: they are used only by the removed entries (checked with a search of `Monica/` and
  `MonicaTests/`), and unused keys are noise for translators. Entries return with their own feature,
  which adds its strings then.
- **Alternatives**: keep them for later (rejected: the catalog stays in sync with the code).

## R4. Tests

- **Decision**: update `SettingsItemTests` (3 groups, 14 items) and add one test that none of the
  removed ids is listed and that no group is empty.
- **Rationale**: the existing tests pin the old counts and fail otherwise. The empty-group check is the
  one regression the spec names (FR-004) and types would not catch.
- **Alternatives**: no new test (rejected: FR-004 would be unchecked).

## R5. Documents

- **Decision**: add one line to `docs/FEATURES.md`. Leave `specs/017-settings-menu-profile` as the
  record of what that feature built.
- **Rationale**: FEATURES.md is the chronological list of changes; older specs are history.
