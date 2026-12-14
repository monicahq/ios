# Feature Specification: Remove unused settings entries

**Feature Branch**: `2026-12-14-remove-unused-settings`

**Created**: 2026-12-14

**Status**: Draft

**Input**: User description: "Remove from the settings the Notifications, Export and import tabs, and Billing too"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A settings menu with only useful lines (Priority: P1)

A person opens the settings menu. Today it lists every line of the web app's settings, including
three that lead nowhere in the app: **Notifications** and **Export and import** (both in the "You"
group), and **Billing** (the only line of the "Account" group). They are shown dimmed as "not
available yet". The person no longer sees these three lines, and no longer sees the "Account"
heading, which would be left without any line.

**Why this priority**: It is the whole request. The menu is the entry to every settings screen,
and lines that cannot be opened add noise, one more thing for VoiceOver to read, and a promise the
app does not keep.

**Independent Test**: Open the settings menu in English and in French. Notifications, Export and
import, Billing and the Account heading are gone; every other line and heading is still there, in
the same order, and Profile, Preferences and Logs still open their screens.

**Acceptance Scenarios**:

1. **Given** the settings menu, **When** it is shown, **Then** the "You" group lists Profile,
   Security and access, Preferences and Logs, in that order, with no Notifications and no Export
   and import.
2. **Given** the settings menu, **When** it is shown, **Then** it has no "Account" heading and no
   Billing line, and the groups left are You, Contacts and more, and Possessions.
3. **Given** the settings menu, **When** a person opens Profile, Preferences or Logs, **Then** each
   opens its screen as before.
4. **Given** VoiceOver is on, **When** a person moves through the menu, **Then** it never announces
   Notifications, Export and import, Billing or an empty Account group.
5. **Given** the app in French, or the system text at any size, **When** the menu is shown, **Then**
   it looks as before, minus the removed lines, and nothing is cut or overlapping.

---

### Edge Cases

- Removing the last line of the "Account" group must remove its heading too, so no heading is
  left over an empty group.
- A person who had a settings screen open, or a saved selection, on one of the removed lines never
  ends up on a blank screen; the app opens the first available line instead. (Today none of the
  three can be opened, so this is a safety net only.)
- The other lines that are not available yet (Security and access, Contacts and more, and the rest)
  stay as they are. Only the three named lines are removed.
- The web app's wording, order and grouping stay the reference for everything that is kept.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The settings menu MUST NOT show a Notifications line.
- **FR-002**: The settings menu MUST NOT show an Export and import line.
- **FR-003**: The settings menu MUST NOT show a Billing line.
- **FR-004**: The settings menu MUST NOT show the "Account" group heading, since Billing is its
  only line.
- **FR-005**: Every other group, line, icon, heading and order of the menu MUST stay as it is
  today, and Profile, Preferences and Logs MUST keep opening their screens.
- **FR-006**: The menu MUST stay accessible: group titles stay headings for VoiceOver and the
  remaining lines keep their names, states and touch targets.
- **FR-007**: Texts used only by the removed lines MUST no longer be in the String Catalog, in
  English and in French.
- **FR-008**: The features list and the documents that describe the settings menu MUST say the
  three lines are not part of the app's menu.

### Key Entities

- **Settings group**: a titled set of lines of the settings menu (You, Contacts and more,
  Possessions). A group with no line is not shown.
- **Settings line**: one entry of a group, with a name, an icon and either a screen it opens or the
  "not available yet" state.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The settings menu shows 14 lines in 3 groups instead of 17 lines in 4 groups.
- **SC-002**: In English and in French, none of the words Notifications, Export and import,
  Billing, or the Account heading appear anywhere in the settings menu.
- **SC-003**: Profile, Preferences and Logs open their screens in the same number of taps as
  before.
- **SC-004**: A VoiceOver user no longer meets any of the removed lines or the Account heading while moving through the menu, and reaches its last line in fewer swipes than before.

## Assumptions

- "Settings" means the settings menu the account menu opens (feature 017), and "the Notifications,
  Export and import tabs" are its Notifications and Export and import lines. "Billing" is its
  Billing line.
- The removal is for now: the lines can come back with a later feature when the app has a screen
  for them. The web app still has them, and the goal of matching its features is unchanged.
- No server or stored data is involved: the three lines never opened a screen, so nothing is
  deleted, migrated or synchronised.
- The Android app is a separate project and is not changed here.
