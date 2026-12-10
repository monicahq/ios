# Feature Specification: Account Preferences

**Feature Branch**: `2026-12-10-account-preferences`

**Created**: 2026-12-10

**Status**: Draft

**Input**: User description: "we just merged https://github.com/monicahq/android/pull/35 and i want you
to do the same for ios. we did everything necessary for monica to support that through api"

**Builds on**: `specs/017-settings-menu-profile` (the settings menu, where **Preferences** is listed in
the **You** group and is today greyed out as not available yet) and `specs/004-offline-reading`
(offline copies).

**Same feature on Android**: `../android/specs/018-account-preferences` (monicahq/android#35, merged
2026-12-09). This spec follows it; only what iOS does differently is called out.

**Web app reference** (Monica repo):
- `resources/views/app/settings/account/preferences/index.blade.php` and its partials
  `_readable-addresses`, `_vault-list`, `_timezone` (layout and wording of every part).
- `app/Http/Controllers/App/Settings/Account/Preferences/PreferenceController.php`,
  `TimezoneController.php`, `VaultListController.php`.
- `app/ViewModels/Settings/Account/Preferences/PreferencesViewModel.php` (the options, their examples,
  "Follow the language", the preview sentence), `app/Enums/TimeFormatEnum.php`, `DateFormatEnum.php`,
  `NumberFormatEnum.php`, `app/Helpers/AvailableLocales.php`, `app/Helpers/TimezoneCatalogue.php`.

**What the web page holds**:
1. Section **Language and formats**, each row saved as soon as it is changed ("Your preferences are
   saved." / "They follow you to every device you sign in from."):
   - **Language** — "The language the application is shown in." One of the languages the instance
     offers, each with its region.
   - **Time format** — "How a time of day is written." 24-hour (14:00) or 12-hour (2:00 PM).
   - **Date format** — "The order the parts of a date are written in." Follow the language, Day
     first, Month first, Year first, Month spelled out, each shown with an example.
   - **Number format** — "The separators between the thousands and before the decimals." Follow the
     language, Comma and dot, Dot and comma, Space and comma, No separator, each with an example.
   - **Links** — "What a link to a vault or a person is written with. Turning names off keeps the
     ones you have already saved working." Readable names or Identifiers, each with an example.
   - A preview line: "It is :time on :date where you are, in :language."
2. Section **Vaults** — switch **Show the list of vaults** ("When this is off, you go straight to your
   default vault."), help "Why would I turn this off?" ("If you keep everything in one vault, the list
   holds a single card you click every time. While it is off, your default vault cannot be
   deleted."), messages "The list of vaults is shown again." / "You now go straight to your default
   vault."
3. Section **Time zone** — help "Does this move my reminders?" ("No. Your time zone decides how dates
   and times are written for you. Each reminder keeps the time zone it was created with…"), a search
   "Search a city or a country" ("Type a city, or a country to see its cities.", "No city by that
   name. Try the country instead."), the current zone with its offset and clock ("Your time zone",
   ":offset · :clock now"), a world map to click, a sentence describing the zone, "Use my device",
   messages "Your time zone is saved." / "Dates and times now read the way they do where you are."

**API** (`resources/docs/api/03-profile.php`; the missing parts were added by **monicahq/monica#8176**,
merged 2026-12-10): `GET /me` returns `locale`, `timezone`, `time_format`, `date_format`,
`number_format`, `shows_vault_list` and now `uses_readable_addresses`; `PUT /me/preferences` changes
the language, time, date and number formats and the links style (each optional, a format sent as none
follows the language again); `GET /languages` lists the instance's languages with what "Follow the
language" means for each; `GET /timezones` lists the zones of the web's search with city and country
in the request's language; `PUT /me/timezone` and `PUT /me/vault-list` already existed. No other Monica
change is needed for this feature.

## Clarifications

### Decisions carried over from the Android spec (Session 2026-12-09, same product owner)

- Q: Should the app itself follow these preferences (its language, formats, time zone, vault list), or
  only manage them? → A: Manage only. The screen reads and changes the account's preferences, which
  apply wherever the instance uses them (the web, emails). The app keeps following the phone for its
  own language and formats; applying them in the app is a later feature.
- Q: Which ways of choosing the time zone does the app offer (the web has search, a world map and "Use
  my device")? → A: Search a city or a country, and "Use my device" taking the phone's zone. No world
  map.
- Q: Include the web's **Links** preference, which only affects web addresses? → A: Include it.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - See my preferences (Priority: P1)

From the settings menu, the person taps **Preferences** (no longer greyed out). The screen shows, as
the web does, the sections Language and formats, Vaults and Time zone, with the current value of every
preference and the preview line.

**Why this priority**: The way into every other story; on its own it already tells the person how
their account is set.

**Independent Test**: Open the menu, tap Preferences, compare each value with the web page of the same
account.

**Acceptance Scenarios**:

1. **Given** a signed-in person, **When** they open the settings menu, **Then** Preferences is enabled
   and tapping it closes the menu and opens the Preferences screen, Preferences highlighted as the open
   item.
2. **Given** the screen opens, **Then** it shows Language, Time format, Date format, Number format,
   Links, the preview line, Show the list of vaults and the time zone, each with the value the web
   shows for that account and the web's wording, in English and French.
3. **Given** the screen, **Then** a short note says these preferences apply to Monica on the web and
   to the emails it sends, while this app follows the phone's language and formats.

---

### User Story 2 - Change my language and formats (Priority: P1)

The person taps a row of Language and formats, sees the choices with their examples, picks one, and it
is saved at once. The preview line changes to match.

**Why this priority**: The core of the page.

**Independent Test**: Change the date format to Year first, see the preview change and the
confirmation; reload the web page and see Year first.

**Acceptance Scenarios**:

1. **Given** the Language row, **When** it is tapped, **Then** the languages the instance offers are
   listed by label with their region, the current one marked, and choosing one saves it.
2. **Given** the Time, Date or Number format row, **When** it is tapped, **Then** every choice is
   shown with its example (Date and Number also with "Follow the language" and that language's
   example), the current one marked, and choosing one saves it.
3. **Given** the Links row, **When** it is tapped, **Then** Readable names and Identifiers are shown
   with their example addresses and choosing one saves it.
4. **Given** a choice is saved, **Then** "Your preferences are saved." and "They follow you to every
   device you sign in from." are shown and announced, and the preview line reads the new value.
5. **Given** the instance refuses the change, **Then** its message is shown and announced and the
   previous value stays shown.

---

### User Story 3 - Choose my time zone (Priority: P2)

In Time zone, the person sees their current zone, its offset and its clock. They search a city or a
country and pick a result, or tap "Use my device" to take the phone's zone. It is saved at once.

**Why this priority**: Matters to anyone who moves or travels; less often changed than formats.

**Independent Test**: Search "Lisbon", pick it, see "Your time zone is saved." and Europe/Lisbon as
current; tap "Use my device" and see the phone's zone become current.

**Acceptance Scenarios**:

1. **Given** the section, **Then** it shows "Your time zone", the zone, ":offset · :clock now" and the
   sentence describing it, as the web does.
2. **Given** a search of a city, **When** results show, **Then** each gives the city and country, the
   zone, its offset and its clock, the current one marked; a country lists its cities; nothing found
   says "No city by that name. Try the country instead."
3. **Given** a result or "Use my device" is chosen, **Then** the zone is saved, "Your time zone is
   saved." and "Dates and times now read the way they do where you are." are shown and announced, and
   the preview line follows.
4. **Given** the phone's zone is one the instance refuses, **Then** the instance's message is shown and
   the person can search instead.
5. **Given** the help "Does this move my reminders?", **When** it is opened, **Then** the web's answer
   is shown.

---

### User Story 4 - Show or skip the list of vaults (Priority: P3)

In Vaults, the person turns **Show the list of vaults** on or off. It is saved at once, with the web's
message.

**Why this priority**: Useful mostly to people with one vault; it changes the web, not this app.

**Independent Test**: Turn it off, see "You now go straight to your default vault."; turn it on, see
"The list of vaults is shown again."; check the web follows.

**Acceptance Scenarios**:

1. **Given** the switch, **When** it is turned off or on, **Then** it is saved and the matching web
   message is shown and announced.
2. **Given** the help "Why would I turn this off?", **When** it is opened, **Then** the web's answer is
   shown.
3. **Given** the instance refuses, **Then** the switch goes back to its previous position and the
   message is shown.

---

### User Story 5 - Read my preferences offline (Priority: P3)

Without a connection, the Preferences screen shows the last copy of the preferences, says it is not up
to date and since when. Every change stays online.

**Why this priority**: Required by the constitution (Principle VIII) for every screen showing instance
data.

**Independent Test**: Open Preferences once online, go offline, reopen it, see the copy and the notice;
see that changes are disabled and that a connection is needed.

**Acceptance Scenarios**:

1. **Given** a copy and no connection, **When** Preferences opens, **Then** it shows the copy at once
   and the "Not up to date. Last updated…" notice.
2. **Given** no connection, **When** a change is tried, **Then** it is disabled with a line saying a
   connection is needed, and the shown value does not change.
3. **Given** no copy and no connection, **Then** the connection error is shown as on other screens,
   with a way to try again.

---

### Edge Cases

- The instance does not have monicahq/monica#8176 yet (older Monica): Vaults and "Use my device" still
  work; the Language and formats rows and the time zone search show their values but say the instance
  must be updated, and cannot be used.
- A preference changed on the web meanwhile: the screen shows the instance's value on next open or
  refresh.
- Two changes in quick succession: each is saved in order and the screen ends on the last one chosen;
  a failed one does not undo the others.
- The account language is one the app does not ship (for instance German): it is listed and chosen
  normally; the app itself stays in the phone's language, as the note says.
- The phone's zone is an alias or offset zone the instance refuses: its message says so and search
  remains.
- The current zone or language is not in the lists (removed from the instance): it is still shown as
  current, by its code.
- The person switches instance: the screen shows the preferences of the current instance's person only,
  and the offline copy of one session is never shown in another.
- The session expires or is revoked while on Preferences: the app behaves as on every other screen.
- Largest Dynamic Type size, long language and city names, right-to-left examples: everything wraps,
  nothing is cut, VoiceOver reads each value whole.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The settings menu's **Preferences** item MUST be enabled and open the Preferences screen,
  highlighted as the open item; the screen's bar MUST carry the title "Preferences" and the same
  initials button as Profile to open the menu.
- **FR-002**: The screen MUST show the sections Language and formats, Vaults and Time zone, in the
  web's order, with the web's titles, descriptions, help texts and messages in English and French,
  reusing the web's translations.
- **FR-003**: The screen MUST say that these preferences apply to Monica on the web and to the emails
  it sends, and that this app follows the phone's language and formats.
- **FR-004**: Language, Time format, Date format, Number format and Links MUST each open a choice
  listing every option of the web with its example, the current one marked, and MUST save the chosen
  option at once, keeping every other preference unchanged.
- **FR-005**: The preview line MUST show the current time and date in the person's time zone, written
  with their chosen formats and language, and MUST follow every saved change.
- **FR-006**: The Vaults switch MUST save at once and show the web's message for the new state.
- **FR-007**: The time zone MUST be chosen by searching a city or a country, or with "Use my device"
  taking the phone's zone; it MUST be saved at once. Each result MUST show city and country, zone,
  offset and clock. No map is shown.
- **FR-008**: Every save MUST show and announce the web's confirmation; every refusal MUST show and
  announce the instance's message and keep the previous value shown.
- **FR-009**: When the instance lacks the new preferences, languages and time zones capabilities, the
  Language and formats rows and the time zone search MUST show their values, be disabled, and say the
  instance must be updated; the Vaults switch and "Use my device" keep working.
- **FR-010**: The screen MUST follow the offline rules: show the last copy at once with the "Not up to
  date. Last updated…" notice; every change stays online, is disabled offline, and says a connection is
  needed. The copy is erased with the others at every session end and after 30 days without contact.
- **FR-011**: Changing these preferences MUST NOT change the app's own language, formats, time zone or
  start screen.
- **FR-012**: Every part of the screen and of its choices MUST meet the constitution's accessibility
  rules: headings, a label, trait and value or state for every row, option and switch (the selected
  option and the switch's On/Off included), announced confirmations and refusals, language names read
  in their own language, 44 by 44 pt targets, contrast in light and dark, the largest Dynamic Type
  size, Reduce Motion.

### Key Entities

- **Preferences (of the person)**: language, time format, date format or none, number format or none,
  links style, whether the list of vaults is shown, time zone. Belong to the person signed in on one
  instance; kept as part of the offline copy.
- **Language**: a code the instance offers, its label, its region, and the date and number formats it
  follows by default; one is the instance's default.
- **Time zone**: a zone the instance offers, its city and country, its offset and current clock.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: From the list of vaults, a person reaches Preferences in 2 taps and changes any
  preference in 2 more.
- **SC-002**: 100% of the preferences of the web page, except the world map, can be read and changed
  from the phone on an instance with the current Monica version, and each change is visible on the web
  right after.
- **SC-003**: A person finds and saves a time zone by city in under 20 seconds.
- **SC-004**: With VoiceOver, every row, option, switch, search result and confirmation is announced
  with a label, a trait and a value or state, and every change can be completed.
- **SC-005**: Offline, the screen shows the last values at once with the notice, and no change is lost
  silently.

## Assumptions

- The Monica side is done (monicahq/monica#8176, merged); FR-009 covers instances that do not run it
  yet.
- Each change is saved at once, as on the web; there is no Save button.
- The time zones offered are the ones the instance lists, with city and country in the request's
  language. A zone the instance refuses is reported with its message.
- The web's world map is left out on purpose (imprecise and hard to make accessible on a phone);
  search covers the same need.
- The Links style changes only web addresses; it is offered for parity and has no effect in the app.
- Applying these preferences inside the app (its language, formats, time zone, opening the default
  vault directly) is a later feature.
- The choices follow iOS conventions (for instance a list of options with a checkmark rather than
  Android's bottom sheet of radio buttons); the content and wording are the same as on Android and the
  web.
- Unit tests cover the Preferences view model (load, each change, each refusal, offline, missing
  capabilities, the preview, the zone search and "Use my device") and the repository; screens stay
  stateless and are checked with previews and by hand (no UI tests).
