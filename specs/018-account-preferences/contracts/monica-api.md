# Contract: the Monica API calls the app makes

All calls go under `/api/v1`, with the OAuth bearer token and the default rate limit (60 a minute per
user). The app relies on `Accept-Language`, which `URLSession` sets, so names and messages come back
in the app's language (research R1). Source: `resources/docs/api/03-profile.php` and the controllers
of monicahq/monica#8176 (merged 2026-12-10).

## The user object (every `/me` answer)

The app reads these attributes, besides the Profile ones:

| Attribute | Type | App |
|---|---|---|
| `locale` | string or null | `AccountPreferences.locale` |
| `timezone` | string | `.timezone` |
| `time_format` | `"24"` or `"12"` | `.timeFormat` |
| `date_format` | `d/m/Y`, `m/d/Y`, `Y-m-d`, `j F Y` or null | `.dateFormat` (null = Follow the language) |
| `number_format` | `comma_dot`, `dot_comma`, `space_comma`, `no_separator` or null | `.numberFormat` |
| `uses_readable_addresses` | boolean (**absent on an older instance**) | `.usesReadableAddresses` |
| `shows_vault_list` | boolean | `.showsVaultList` |

## `PUT /me/preferences` (new)

The body holds exactly one field per choice (the others keep their value on the instance):

```json
{ "date_format": "Y-m-d" }
{ "date_format": null }
{ "locale": "fr_FR" }
{ "uses_readable_addresses": false }
```

- `200`: the user object, kept through `keep`.
- `422`: a `{ "message", "errors": { field: [...] } }` refusal. The message under the field (or the
  general one) is shown under Language and formats.
- `404`: an older instance (R4).
- `401`: the session ended, handled as everywhere else.

## `GET /languages` (new)

```json
{ "data": [
  { "code": "en", "label": "English", "region": "United States", "date_format": "m/d/Y", "number_format": "comma_dot", "is_default": true },
  { "code": "fr_FR", "label": "Français", "region": "France", "date_format": "d/m/Y", "number_format": "space_comma", "is_default": false }
] }
```

Sorted by label. `is_default` marks the language the request was answered in (R1). `404` means an
older instance.

## `GET /timezones` (new)

```json
{ "data": [
  { "timezone": "Europe/Lisbon", "city": "Lisbon", "country": "Portugal" },
  { "timezone": "Antarctica/Troll", "city": "Troll", "country": "" }
] }
```

Ordered by city, with names in the request's language. Every zone listed is accepted by
`PUT /me/timezone`. `404` means an older instance.

## `PUT /me/timezone` (existing)

`{ "timezone": "Europe/Lisbon" }` → `200` with the user object. `422` under `timezone` when the zone is
not one PHP knows (`timezone:all`).

## `PUT /me/vault-list` (existing)

`{ "shows_vault_list": false }` → `200` with the user object. `422` under `shows_vault_list`.

## Calls per moment

| When | Calls |
|---|---|
| Preferences opens | `GET /me`, then `GET /languages` and `GET /timezones` side by side |
| A Language and formats choice | `PUT /me/preferences` with that field |
| The Vaults switch | `PUT /me/vault-list` |
| A search result, or Use my device | `PUT /me/timezone` |

On an older instance only the last two rows are used, along with `GET /me`.
