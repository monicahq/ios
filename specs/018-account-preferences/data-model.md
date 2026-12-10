# Data Model: Account Preferences

Monica needs no change: every column exists, and the API is merged (monicahq/monica#8176). The offline
copy needs no schema change either (research R2).

## `AccountPreferences` (in `Profile.preferences`, so in the `CachedProfile` JSON)

| Field | Type | From | Notes |
|---|---|---|---|
| `locale` | `String?` | `attributes.locale` | nil: the language the request is answered in (`is_default`, R1) |
| `timeFormat` | `TimeFormat` | `time_format` | `.twentyFour` (`"24"`), `.twelve` (`"12"`); unknown → `.twentyFour` (the web's default) |
| `dateFormat` | `DateFormat?` | `date_format` | `.dayFirst` `d/m/Y`, `.monthFirst` `m/d/Y`, `.yearFirst` `Y-m-d`, `.monthSpelled` `j F Y`; nil = Follow the language; unknown → nil |
| `numberFormat` | `NumberFormat?` | `number_format` | `.commaDot`, `.dotComma`, `.spaceComma`, `.noSeparator`; nil = Follow the language; unknown → nil |
| `usesReadableAddresses` | `Bool?` | `uses_readable_addresses` | nil: older instance (R4) |
| `showsVaultList` | `Bool` | `shows_vault_list` | absent → true |
| `timezone` | `String` | `timezone` | absent → `"UTC"` |
| `language` | `Language?` | the `/languages` entry for `locale` | copied by `remember`; for the label and "Follow the language" offline |
| `zone` | `TimeZoneEntry?` | the `/timezones` entry for `timezone` | copied by `remember`; for the place sentence offline |

`Codable`, `Equatable`, `Sendable`. The raw values of the three enums are the API's, so they encode as
the API writes them. `ProfileDocument` sets `preferences` from every user answer. `ProfileRepository.keep`
keeps the stored `language` when `locale` did not change, and the stored `zone` when `timezone` did
not change.

`isAvailable` (derived): `usesReadableAddresses != nil`.

## `Language`

`code`, `label`, `region`, `dateFormat: DateFormat` (unknown → `.dayFirst`), `numberFormat:
NumberFormat` (unknown → `.commaDot`), `isDefault`. Decoded from `GET /languages`, sorted as the
instance sends it.

## `TimeZoneEntry`

`timezone`, `city`, `country` (may be empty). Derived: `name` (`city` alone when the country is empty,
otherwise `"city, country"`) and `searchText` (`"city country timezone"`, lowercased). The offset and
clock are computed when the entry is shown (R5).

## `PreferencesChange`

What one choice sends to `PUT /me/preferences`. It is an enum with one case per field:
`.locale(String)`, `.timeFormat(TimeFormat)`, `.dateFormat(DateFormat?)`, `.numberFormat(NumberFormat?)`,
`.readableAddresses(Bool)`. It encodes as a one-key JSON object, and a nil format becomes an explicit
`null` (Follow the language).

## Pure functions (`Data/Preferences/PreferenceFormats.swift`, unit tested)

- `timeExample(_ format:)`, `dateExample(_ format:, language:, now:)`, `numberExample(_ format:)`
- `written(_ date:, time:, in zone:)`, `written(_ date:, date format:, language:, in zone:)`
- `offset(of zone:, at:)` → `"+01:00"`, `clock(of zone:, format:, at:)`
- `preview(_ preferences:, at:)` → time, date, language label
- `search(_ zones:, query:)` → at most 8 matches

## `PreferencesUiState`

```
preferences: AccountPreferences?        // nil before the first answer when nothing was kept
staleSince: Date?                       // set: showing the copy, every change disabled
loadError: AuthError?                   // nothing kept and the instance could not answer
languages: [Language]                   // empty until /languages answered
zones: [TimeZoneEntry]                  // empty until /timezones answered
listsMissing: Bool                      // a list or /me/preferences answered 404 (R4)
sheet: PreferenceSheet?                 // .language | .timeFormat | .dateFormat | .numberFormat | .links
help: PreferenceHelp?                   // .vaultList | .timezone
query: String                           // time zone search
running: PreferencesSection?            // .formats | .vaultList | .timezone
notice: PreferencesNotice?              // .preferencesSaved | .timezoneSaved | .vaultListShown | .vaultListHidden
failure: (section: PreferencesSection, failure: EditFailure)?
```

Derived (tested in `PreferencesUiStateTests`):
- `isOnline` (`staleSince == nil`), `isAvailable` (`preferences.isAvailable && !listsMissing`)
- `canChangeFormats`: online, available, and `running == nil`
- `canChangeVaultList`: online and `running == nil`
- `canSearch`: online, available, zones loaded, and `running == nil`
- `canUseDevice`: online and `running == nil`
- `currentLanguage`: the stored `language`, or the `languages` entry for `locale`, or the
  `is_default` entry when `locale` is nil
- `options(for: sheet, now:)`: every option with its label, example and `isSelected`, starting with
  Follow the language for date and number
- `results` (search, empty while `query` is blank), `noResults` (query not blank and nothing found)
- `place`: `zone?.name` when its country is not empty, otherwise nil (then the fallback sentence)
- `unavailableReason`: offline → the connection-needed line; older instance → the update line

## State transitions

- **open** → the copy at once (`preferences` from `repository.cached()`) → `load()`: `GET /me` through
  `repository.profile()`, then `languages()` and `timezones()` side by side → `remember(language:zone:)`.
  If the refresh fails, it sets `staleSince` from the copy's date, or `loadError` when nothing was
  kept. A session that ended or a cancelled task changes nothing (as on Profile).
- **openSheet(s)** → `sheet = s`; **closeSheet** → nil.
- **choose(change)** → `sheet = nil`, `running = .formats`, `notice/failure = nil` → success:
  `preferences` from the answer and `notice = .preferencesSaved` → refusal: `failure(.formats, …)`,
  `preferences` unchanged.
- **setVaultList(shown)** → `showsVaultList = shown` at once, `running = .vaultList` → success:
  `.vaultListShown` or `.vaultListHidden` → refusal: back to the previous value, `failure`.
- **change(query)** → `query`; **pick(zone)** / **useDevice()** → `running = .timezone`, `query = ""`
  → success: `.timezoneSaved`, `zone` from the entry picked (or found in `zones` for the device's
  zone) and remembered → refusal: `failure(.timezone, …)` with the 422 message under `timezone`.
- **openHelp(h)** / **closeHelp()**; **dismissFailure()**.

## Validation

None in the app beyond the closed option lists. The instance judges every value, and its message is
shown as is (constitution: the app does not duplicate the server's rules).
