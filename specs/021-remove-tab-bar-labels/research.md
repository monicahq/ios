# Research: Vault tab bar without labels

## R1. Icon-only bar on iOS

- **Decision**: keep the existing custom bar and remove the `Text` under each symbol.
- **Rationale**: the bar is a custom row, not a `TabView`, because a `TabView` cannot show a tab that
  cannot be chosen (specs/007-contacts-list/research.md, R8). The text is already hidden at
  accessibility text sizes, so removing it everywhere gives one layout at every size. Apple's tab bars
  accept icon-only items when each has an accessibility label and a Large Content Viewer entry.
- **Alternatives**: a `TabView` with `Label` and `.labelStyle(.iconOnly)` (rejected: R8); keeping the
  text in French only (rejected: inconsistent).

## R2. Marking the current tab

- **Decision**: keep the filled symbol (`house.fill`) plus the `Color.hairline` capsule; drop the
  heavier text weight.
- **Rationale**: the filled symbol is the native iOS cue for a selected tab and is not colour alone
  (WCAG 1.4.1, already the rule in the code). Android's added bar is a Material pattern and is not
  copied.
- **Alternatives**: an underline bar (rejected: not an iOS pattern).

## R3. Names kept

- **Decision**: leave `accessibilityLabel`, `.isSelected` and `accessibilityShowsLargeContentViewer`
  as they are; they already carry the same strings as the removed text.
- **Rationale**: nothing to add means no new string and no translation work.

## R4. Tests

- **Decision**: no new unit test; add previews (light, dark, French, largest text, a dimmed tab).
- **Rationale**: no logic changes and UI tests are forbidden. The selected-state rule is two lines in
  the view.
