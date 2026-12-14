# Feature Specification: Vault tab bar without labels

**Feature Branch**: `2026-12-14-remove-tab-bar-labels`

**Created**: 2026-12-14

**Status**: Draft

**Input**: User description: "Do the same thing as Android PR 47, but for iOS, respecting the OS design system" (Android PR 47: remove the labels of the bottom menu, icons only)

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Navigate with icons only (Priority: P1)

A person inside a vault uses the tab bar at the bottom of the screen (Dashboard, People, Things,
Knowledge, and the Add button next to it). Each tab is shown as an icon alone, without the text
under it. The text crowds the bar with long translations and larger text sizes (and is already
dropped at the accessibility sizes), so it is removed, as in the Android app. The bar keeps its
native iOS look: the floating capsule, SF Symbols, the filled symbol for the current tab.

**Why this priority**: It is the whole request, and the tab bar is on every vault screen.

**Independent Test**: Open the app in a vault, look at the tab bar in English and in French: only
icons are visible, nothing is cut or crowded, and each icon still opens its place.

**Acceptance Scenarios**:

1. **Given** a person in a vault, **When** they look at the tab bar, **Then** they see the four tab
   icons and the Add button, and no text under or next to them.
2. **Given** the tab bar, **When** they tap Dashboard, People or Knowledge, **Then** that place opens
   as before and its icon shows it is the current tab.
3. **Given** the Things tab and the Add button, which are not available yet, **When** the bar is
   shown, **Then** they still look dimmed and cannot be chosen, as before.
4. **Given** the app in French, or the system text at any size, **When** the bar is shown, **Then**
   it looks the same and nothing is cut, wrapped or overlapping.

---

### User Story 2 - Still understandable with VoiceOver and Large Content Viewer (Priority: P1)

A person using VoiceOver still hears the name of each tab, whether it is the current one, and
whether it is unavailable, even though the name is no longer written on screen. A person who
turns on the system's Large Content Viewer (a long press on an icon of a bar) still sees the name
and a large icon, as in the native tab bars.

**Why this priority**: Accessibility is mandatory in this project; removing the visible text must
not remove the name.

**Independent Test**: With VoiceOver on, move through the tab bar: each item is announced with its
name and its selected or dimmed state. Long press an icon with the Large Content Viewer on: its
name is shown.

**Acceptance Scenarios**:

1. **Given** VoiceOver is on, **When** focus reaches a tab, **Then** it announces the tab's name (for
   example "People") and whether it is selected.
2. **Given** VoiceOver is on, **When** focus reaches Things or the Add button, **Then** it announces
   the name and that it is unavailable.
3. **Given** the Large Content Viewer is on, **When** a person long presses a tab icon, **Then** its
   name and a large icon are shown.

---

### Edge Cases

- The current tab must still be told apart from the others by more than colour alone: the filled
  symbol is the cue, since the capsule behind it is too faint alone and the bold text is removed.
- Touch targets of the tabs and of the Add button stay at least as large as today.
- The bar looks the same on every vault screen that shows it (Dashboard, People, Contact, Knowledge,
  Note) and keeps its place above the home indicator.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The vault tab bar MUST show no visible text under or next to its icons, at any text
  size.
- **FR-002**: Each tab and the Add button MUST keep a spoken name for VoiceOver, in the language of
  the app (English default, French).
- **FR-003**: The current tab MUST still be visibly different from the others by more than colour
  alone, and MUST still be announced as selected.
- **FR-004**: Unavailable places (Things, Add) MUST still look and be announced as dimmed or
  unavailable.
- **FR-005**: Each tab MUST keep opening the same screen as today, and choosing the current tab MUST
  still change nothing.
- **FR-006**: Each tab MUST keep its name in the Large Content Viewer.
- **FR-007**: Touch targets MUST remain at least 44 points, and the bar MUST keep the native iOS
  look (SF Symbols, system colours and materials, system spacing and Dynamic Type behaviour).
- **FR-008**: The change MUST apply everywhere the vault tab bar is shown.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: On every screen showing the tab bar, in English and French and at every text size, 0
  labels are visible, cut, wrapped or overlapping.
- **SC-002**: With VoiceOver, 100% of the tabs and the Add button are announced with a name and their
  state.
- **SC-003**: People can still reach Dashboard, People and Knowledge in one tap from any vault
  screen showing the bar.

## Assumptions

- "Labels" means the text under each icon of the tab bar in a vault; the icons stay.
- The bar keeps its places and its order; only the visible text goes.
- The accessible and Large Content Viewer names reuse the texts already translated for the labels,
  so no new wording is needed in either language.
- The top bar and the vault switcher are not part of this change.
- The Android app's choice of a bar under the current icon is not copied: on iOS the filled symbol
  and the capsule are the native way to mark the current tab.
