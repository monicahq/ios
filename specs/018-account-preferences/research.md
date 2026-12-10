# Research: Account Preferences

Nothing was left as NEEDS CLARIFICATION. The three scope questions were answered for Android and
carried over in the spec. Where a decision is the same as Android's
(`../android/specs/018-account-preferences/research.md`), it says so. Only the iOS choices are argued
again here.

## R1. What the API offers (monicahq/monica#8176, merged 2026-12-10)

**Decision**: use the merged API as it is (see [contracts/monica-api.md](contracts/monica-api.md)):
`GET /me` (now with `uses_readable_addresses`), `PUT /me/preferences`, `GET /languages`,
`GET /timezones`, `PUT /me/timezone`, `PUT /me/vault-list`. No Monica change is needed.

Two facts read from Monica's code, not only its documentation:

- The API answers in the language the request announces (`SetApiLocale` →
  `LocaleResolution::forApi`: `Accept-Language` first, then the user's `locale`, then the instance's).
  `URLSession` sends `Accept-Language` from the app's preferred localizations. So city and country
  names, refusal messages and `is_default` come back in **the app's language**.
- `is_default` in `/languages` marks the language the request was answered in. It is not always the
  instance's configured default. The web works the same way: a person whose `locale` is null reads the
  page in the language their browser announces.

**Consequence**: when `locale` is null, the Language row shows the `is_default` entry, as the web
shows that person the language they are reading in. If no entry is marked, it shows the code from
`Accept-Language`. The examples for "Follow the language" use that entry's formats.

## R2. Where the preferences are kept, and the offline copy

**Decision**: `Profile` gets one optional field, `preferences: AccountPreferences?`, decoded by
`ProfileDocument` from every user answer. `AccountPreferences` holds `locale`, `timeFormat`,
`dateFormat`, `numberFormat`, `usesReadableAddresses` (nil on an older instance), `showsVaultList` and
`timezone`. It also holds `language: Language?` and `zone: TimeZoneEntry?`, the descriptions of the
current language and zone, copied from the lists when they arrive. Offline, these keep the language
label, the "Follow the language" examples and the zone's place readable. The two lists themselves
stay in memory: offline nothing can be changed, so they are not needed.

The profile is already kept as JSON in `CachedProfile` (schema V6, with the five sync fields), so the
preferences join it. **No schema change**: a profile kept before this feature has no `preferences`
key and decodes it as nil, and the screen then waits for the instance. The copy is erased with the
others by the single erasure point (session end, 30 days), with no new code.

**Alternatives rejected**: a `CachedPreferences` model and schema V7 (a table and a migration for
seven values that come from the same `/me` answer, against Principle I). Keeping the preferences in
the Keychain `Session` (it is not the offline copy, and its erasure rules differ).

## R3. One repository

**Decision**: `ProfileRepository` gains `savePreferences(_ change: PreferencesChange)`,
`saveTimezone(_:)`, `saveVaultList(shown:)`, `languages()` and `timezones()`. It also gains
`remember(language:zone:)`, which writes the current descriptions into the copy. The three writes
answer with the user object, so they go through the existing `keep(_:)`. `keep` carries the stored
`language` and `zone` over when the code or zone did not change. `PreferencesViewModel` is new.

**Rationale**: the same as Android R5. It is the repository of the signed-in person, and the writes
answer with that person. A second repository would duplicate `keep`, the copy row and the session
checks.

## R4. Detecting an older instance

**Decision** (same as Android R6): if `uses_readable_addresses` is absent from the user answer
(`usesReadableAddresses == nil`), the instance does not have #8176. A 404 from `/languages`,
`/timezones` or `/me/preferences` means the same. In that case the five rows and the search are
disabled with "Update your Monica instance to change this here.". The Vaults switch and "Use my
device" keep working, because their endpoints are older.

## R5. Time zones: the instance's list, searched on the phone

**Decision** (same as Android R2): `GET /timezones` is read once per visit and kept in memory. The
app filters it as the web's `timezone-picker.js` does: a zone matches when the lowercased query
appears in the lowercased `"city country timezone"`. An empty query shows no results, and there are
at most 8 results (the web's limit). Each result's offset is written as the web's `P` format
(`+01:00`, `-03:30`, `+00:00`) from `TimeZone(identifier:)?.secondsFromGMT(for:)`. Its clock is
written in the person's time format. A zone iOS does not know shows no offset or clock, but it can
still be chosen.

**Rationale**: these are exactly the zones the instance accepts, with the web's names in the app's
language, and the search is instant, as on the web.

## R6. "Use my device"

**Decision**: the button sends `TimeZone.current.identifier`, read through an injected
`deviceTimeZone: () -> String`, so tests can set it, to `PUT /me/timezone`. If the instance refuses
it, its 422 message under `timezone` is shown and the search remains.

## R7. Saving at once, one change per section

**Decision** (same as Android R7): each choice sends one request. While a section's request is in
flight, that section's controls are disabled (`running`), so changes go out in order and none is
lost. On success, the answer replaces the shown values (through `keep`) and the confirmation is
shown. On refusal, the previous values stay and the instance's message is shown. The Vaults switch
moves at once and moves back on refusal. A choice sheet closes as soon as an option is picked.

**Alternatives rejected**: queuing changes during a request (more state for a rare case). A Save
button (the web saves at once).

## R8. Examples and the preview, computed on the phone

**Decision**: pure functions in `Data/Preferences/PreferenceFormats.swift`, mirroring the web's
enums, with Foundation formatters (Principle VI):

- time: 24 → `HH:mm` (`14:00`), 12 → `h:mm a` with `en_US_POSIX` (`2:00 PM`). The web's `g:i A`
  does not translate AM/PM, and neither does the app.
- date: `d/m/Y` → `dd/MM/yyyy`, `m/d/Y` → `MM/dd/yyyy`, `Y-m-d` → `yyyy-MM-dd`, `j F Y` →
  `d MMMM yyyy`. These use a `DateFormatter` with a fixed `dateFormat` and the account language's
  `Locale(identifier:)` (Monica's codes, such as `fr_FR`, are valid identifiers). The example date is
  the 21st of the current month, as on the web.
- numbers: 1234.56 with two decimals, through a `NumberFormatter` whose separators are those of the
  format (`1,234.56`, `1.234,56`, `1 234,56` with a no-break space, `1234.56`).
- "Follow the language" uses the language's `date_format` and `number_format` from `/languages`.
- The preview line, "It is :time on :date where you are, in :language.", is computed for a given
  instant in the person's zone.

The screen redraws the preview and clocks each minute with a `TimelineView(.everyMinute)`, passing
the date to these functions. The view keeps no state of its own, and tests pass fixed dates.

**Rationale**: the web computes these on the server, and the app needs them before and after each
change. They are formatting, not business rules. If the server computed them, it would need an
endpoint for examples.

## R9. How a choice is presented on iOS

**Decision**: each Language and formats row is a button that opens a **sheet**: a `NavigationStack`
with the web's menu title ("Interface language", "Time format", …), a `List` of options (label,
example under it in a monospaced secondary style, a checkmark on the current one), and a Cancel
button. Choosing an option saves it and closes the sheet. The sheet is driven by `state.sheet`, so
the view model opens and closes it and tests cover it.

**Rationale**: this is the iOS pattern for a short list of exclusive options (as in Settings), with
the label, the example and a checkmark. It is the same flow as Android's bottom sheet, so the state
model is shared. A `Picker(.navigationLink)` was rejected: it moves its selection before the instance
answers, and it cannot show a two-line option with an example, or "Follow the language", without
fighting the control.

## R10. Confirmations, refusals and announcements

**Decision**: as on Profile (`ProfileNoticeView`), a confirmation shows under its section and is
announced once with the app's `Announcements` helper (polite). A refusal shows under its section in
the error style and is announced. When the person changes something else, the view model clears it.
The texts are the web's (spec, "What the web page holds").

## R11. Language names read in their own language

**Decision**: each language label in the row and in the sheet is a `Text(AttributedString)` whose
`accessibilitySpeechLanguage` is the language's code (with `_` replaced by `-`). VoiceOver then reads
"Français" with a French voice (WCAG 3.1.2, Language of Parts).

## R12. The note that the app follows the phone

**Decision** (same as Android R9): one line at the top of the page, in a new string: "These
preferences apply to Monica on the web and to the emails it sends. This app follows your phone's
language and formats." / "Ces préférences s’appliquent à Monica sur le web et aux e-mails qu’il
envoie. Cette application suit la langue et les formats de votre téléphone."

## R13. Strings

**Decision**: every text of the page reuses the web's English and its `lang/fr_FR.json`
translation. All of them were checked to exist there: titles, descriptions, options, help questions
and answers, messages, search texts, "Use my device", "Clear the search", "Help about the time zone",
the zone sentences, "Interface language". The new strings are the note (R12), "Update your Monica
instance to change this here.", "Help about the list of vaults", and the line saying a connection is
needed, if Profile's existing string does not fit. `LocalizationParityTests` checks that both
languages have every key.

## R14. Navigation

**Decision**: `SettingsPage` gains `.preferences`, and the menu item `preferences` gets
`page: .preferences`. `VaultsRoute` switches to a `PreferencesRoute` as it does for Profile, with the
same `AccountButton` bar. The screen is created by a `makePreferences` closure passed down from
`MonicaApp` through `RootView`. `SettingsItemTests` asserts that the item is available.

## R15. The fake instance

**Decision**: `FakeMonica.Person` gains the preferences (with the defaults of a new web account) and
a switch `hasPreferencesAPI` (false: no `uses_readable_addresses`, and 404 on the three new routes).
`FakeMonica+Preferences.swift` answers `PUT /me/preferences`, `PUT /me/timezone`, `PUT /me/vault-list`,
`GET /languages` (`en`, `fr_FR`, `de_DE`) and `GET /timezones` (a dozen zones, including one with no
country). It refuses unknown values with the web's messages. `meJSON` writes the new attributes. The
unit tests and the Debug sign-in use the same fake.

## R16. MCP

No MCP tool, as on Android (R11). This concerns Monica only and needs no app work.
