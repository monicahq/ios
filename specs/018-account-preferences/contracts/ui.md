# Contract: the Preferences page

The page follows the Profile page: the same bar, a scroll view of `ProfileCardView` groups, and the
same notices. Only its content is new.

## Layout (top to bottom, scrolling)

1. **Bar**: the `AccountButton` (initials or photo, opens the settings menu) and the title
   "Preferences" (header trait, focused for VoiceOver when the page opens, as on Profile).
2. `StaleNoticeView` when the page shows the copy.
3. **Note** (R12), secondary text.
4. **Language and formats** (card title, heading). There are five rows. Each one is a full-width
   button with the title, the current value on its own line, and the description, plus a disclosure
   chevron:
   - Language → the current label (read in its own language, R11).
   - Time format → "24-hour" / "12-hour".
   - Date format → "Year first · 2026-12-21", or "Follow the language · 21/12/2026".
   - Number format → "Space and comma · 1 234,56", and so on.
   - Links → "Readable names" / "Identifiers".
   - The preview "It is 14:05 on 21/12/2026 where you are, in Français." (redrawn each minute).
   - When the rows cannot be used, one line says why: the update line, or the connection line.
   - The notice or refusal of this group.
5. **Vaults** (heading, with a help button "Help about the list of vaults", ⓘ, 44 pt). One `Toggle`
   "Show the list of vaults" with its description, then the notice or refusal.
6. **Time zone** (heading, with a help button "Help about the time zone"):
   - The caption "Your time zone", the zone id, ":offset · :clock now", and the sentence "Set to
     :place. Dates and reminders are written in :timezone." (or the fallback without a place).
   - A search field "Search a city or a country", with the hint "Type a city, or a country to see its
     cities." and a clear button "Clear the search" while text is typed.
   - Results in line under the field (at most 8). Each one is a button: the name ("Lisbon,
     Portugal"), then the zone, clock and offset; the current one has a checkmark and the selected
     trait. When nothing matches: "No city by that name. Try the country instead.".
   - A "Use my device" button (bordered).
   - The notice or refusal of this group.

## Choice sheets (R9)

A sheet with a `NavigationStack`, the title of the web's menu ("Interface language", "Time format",
"Date format", "Number format", "Links") and a Cancel button. A `List` holds one row per option: the
label, then the example (monospaced, secondary) and a checkmark on the current option. Date and number
start with "Follow the language" and the language's example. Languages show their label and region.
Picking an option saves it and closes the sheet. Medium and large detents, with large at the
accessibility text sizes.

## Help

A help button opens an `.alert` with the web's question as the title, its answer as the message, and
an OK button.

## States

| State | Shows |
|---|---|
| Nothing kept, loading | `ProgressView`, announced |
| Nothing kept, failed | the error with Try again, as on the other pages |
| Ready, online | everything enabled according to the `can…` values |
| Ready, copy (offline) | the stale notice; every control disabled; the connection line under each group |
| Sending (one group) | that group's controls disabled, and a small `ProgressView` in its title row |
| Saved | the web's confirmation (two sentences for formats and the time zone) under the group, announced |
| Refused or failed | the message under the group, error style, announced; the previous value shown |
| Older instance | Language and formats and the search disabled with the update line; Vaults and Use my device on |

## Accessibility

- The card titles carry the header trait. Each row is one element: "Date format, Year first ·
  2026-12-21, The order the parts of a date are written in.", with the button trait. When the row is
  disabled, it is announced as dimmed and the reason is the visible line.
- The toggle keeps its On/Off value when it is disabled.
- The options in a sheet are buttons with the selected trait on the current one. A label and its
  example are read as one element.
- Each search result is one button: "Lisbon, Portugal, Europe/Lisbon, 14:05, +00:00", plus
  "Selected" for the current one. The number of results is announced politely as the query changes.
- Language names are read in their own language (R11).
- Targets are at least 44 pt. Texts wrap at the largest accessibility size and the page scrolls; a row
  puts its value under its title, never beside it. Contrast is checked in light and dark, and disabled
  explanations keep 4.5:1 (secondary colour, not faded). The only motion is the system's (sheet,
  alert), which follows Reduce Motion.
- Notices and refusals are announced once, without moving the focus.

## Previews (light and dark)

Online; offline copy; older instance; each sheet; search with results; search with no result; a
refusal shown; a group sending; a notice shown; the largest accessibility size in French.
