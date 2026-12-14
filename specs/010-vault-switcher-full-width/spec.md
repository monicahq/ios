# Feature Specification: Full-width vault switcher

**Feature Branch**: `2026-12-14-vault-switcher-full-width`

**Created**: 2026-12-14

**Status**: Draft

**Input**: User description: "implemente https://github.com/monicahq/android/pull/45 mais pour ios en
respectant le design language de l'os"

**Builds on**: `specs/006-vault-dashboard` and `specs/007-contacts-list`, whose vault screens share
one floating top bar with the vault switcher in its middle.

**Android reference**: pull request `monicahq/android#45`, spec `022-vault-switcher-full-width`. The
Android menu was a small floating card narrower than the screen; it now spans the whole width, right
under the top bar. The goal is the same here: the list of vaults must use the width of the screen
instead of hanging as a narrow pop-up under the switcher. How it is drawn follows iOS, not Android
(see Assumptions).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Pick a vault from a list as wide as the screen (Priority: P1)

Inside a vault, a person taps the vault's name in the middle of the top bar. A list of the account's
vaults opens and uses the whole width of the screen, edge to edge, instead of a narrow pop-up
anchored under the switcher. Vault names are easier to read and to tap, and long names are no longer
cut short.

**Why this priority**: This is the whole request. The narrow pop-up is the only thing changing.

**Independent Test**: Open a vault, tap the switcher, and check that the list touches both side edges
of the screen on an iPhone in portrait and in landscape.

**Acceptance Scenarios**:

1. **Given** a person is in a vault, **When** they tap the switcher, **Then** the list of vaults
   opens and spans the full width of the screen.
2. **Given** the list is open, **When** the person looks at it, **Then** it shows the same content as
   the current menu: every vault of the account with its name, its number of contacts and
   "Default" when it is the default one, the current vault marked, and the "All vaults" entry.
3. **Given** the list is open, **When** the person taps a vault, **Then** that vault opens and the
   list closes. **When** they tap "All vaults", **Then** the list of vaults opens and the list
   closes.
4. **Given** the list is open, **When** the person dismisses it the way iOS dismisses such a surface
   (swipe down, tap its close button, or the system's escape gesture), **Then** it closes and
   nothing changes.
5. **Given** the person taps the current vault, **When** the list closes, **Then** they stay where
   they are, on the same screen.

---

### User Story 2 - Works at every size and setting (Priority: P2)

The wider list stays usable with large text, long vault names, many vaults, VoiceOver, either
orientation and every vault screen.

**Why this priority**: A wider list must not trade readability or accessibility for looks.

**Independent Test**: Set text to the largest accessibility size, create a vault with a very long
name and more vaults than fit on screen, then open the list in portrait and landscape, in light and
dark, with VoiceOver on.

**Acceptance Scenarios**:

1. **Given** a vault with a very long name, **When** the list is open, **Then** the name uses the
   extra width and wraps on several lines rather than being cut, without hiding the current-vault
   mark.
2. **Given** more vaults than fit on screen, **When** the list is open, **Then** the person can
   scroll to reach every vault and "All vaults".
3. **Given** VoiceOver is on, **When** the list opens, **Then** focus moves into it, each entry is
   read with its name, contact count, "Default" if it applies and whether it is the current vault,
   and closing it returns focus to the switcher.
4. **Given** the largest text size, **When** the list is open, **Then** nothing overlaps or is cut
   and every entry stays reachable.

---

### Edge Cases

- The account has a single vault: the list still opens, with that vault marked and "All vaults".
- The vaults are not known yet (switcher without a name): opening it shows what is available,
  without error.
- The device is rotated while the list is open: it stays open and adapts to the new width.
- Offline: the vaults shown are the offline copy's, exactly as today.
- The list is opened from the dashboard, People and Knowledge: it looks and behaves the same on each.
- Choosing a vault while another sheet or push is in progress must not open two vaults.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The vault switcher MUST open a list of vaults that uses the full width of the screen
  on every vault screen where the switcher appears (dashboard, People, Knowledge).
- **FR-002**: The list MUST keep today's content and order: the account's vaults in the vaults list's
  order, each with its name, its number of contacts and "Default" when applicable, then "All vaults".
- **FR-003**: The current vault MUST be marked with more than colour (a checkmark and a spoken
  state).
- **FR-004**: Choosing a vault MUST open it and close the list; choosing "All vaults" MUST open the
  vaults list and close the list; dismissing the list MUST change nothing.
- **FR-005**: A vault name too long for one line MUST wrap, never being cut at the cost of the
  current-vault mark.
- **FR-006**: The list MUST scroll when its content is taller than the space available.
- **FR-007**: The list MUST look and behave like a native iOS surface (system materials, standard
  dismissal, standard list rows) and follow the system's light and dark appearance.
- **FR-008**: The list MUST meet the project's accessibility rules at any text size: a title as
  heading, a label and a selected state per vault, touch targets of at least 44 by 44 pt, VoiceOver
  focus moving into the list on open and back to the switcher on close, an explicit close control
  for people who cannot swipe, and Reduce Motion respected.
- **FR-009**: Every text MUST be in the String Catalog in English and French; wording reuses the
  existing keys ("All vaults", the contacts count, "Default") and adds only what a title and a close
  control need.
- **FR-010**: Opening, choosing a vault, choosing "All vaults" and dismissing MUST be covered by unit
  tests of what drives the screen.

### Key Entities *(include if feature involves data)*

- **Vault switcher**: the control in the middle of the top bar of a vault screen, showing the current
  vault and opening the list.
- **Vault list**: the surface opened by the switcher, holding the account's vaults and "All vaults".

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: On an iPhone in portrait and in landscape, the open list touches both side edges of the
  screen, with no gap on either side.
- **SC-002**: A person can open any vault in two taps from any vault screen, as before, with no
  action lost.
- **SC-003**: At the largest accessibility text size, with VoiceOver on, every entry can be reached,
  read and activated, and a very long vault name is read in full on screen.
- **SC-004**: The list reads correctly in light and dark appearance and passes the Accessibility
  Inspector audit with no issue.
- **SC-005**: No vault screen shows the old narrow pop-up any more.

## Assumptions

- **Following the iOS design language rather than copying Android.** The Android change stretches a
  floating card under the top bar to the screen's width. iOS has no full-width anchored pop-up on
  iPhone: its native surfaces for a choice among several items are the sheet and the context menu,
  and the system's menu is always a small card. So the list opens as a native sheet that spans the
  screen's width (with a title, a close control, and the system's grab handle and detents), which
  gives the same benefit: room for long names and for the contacts count. A full-width menu drawn by
  hand would not follow the system and is rejected.
- "Full width" means the width of the app's window, so it also holds in split view on an iPad.
- The switcher keeps its place and look in the top bar; only what it opens changes.
- The vaults shown, their order, the subtitles and how the current vault is marked are unchanged
  in substance.
- This is a presentation change: no API, data or offline-reading change. The vaults come from the
  offline copy exactly as today.
- Applies to every screen using the shared vault top bar.
