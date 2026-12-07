# Contract: Monica API calls

All endpoints exist on Monica `main` since monicahq/monica#8160 (2026-12-07). No Monica change is needed.
Authorised with the session's token through `SessionManager` (renewal and retry after a 401, as every call).

## 1. `GET /api/v1/vaults/{vault}/contacts/{contact}/pages`: read, already called

What this feature reads from each field, in addition to what spec 010 reads:

```jsonc
{
  "id": "118", "type": "phone", "is_required": false, "is_hidden": false, "stores_value": true,
  "input": { "value": "+1 555 0100", "label_id": 31, "label_wording": null,
             "year_is_unknown": false, "month_is_unknown": false },
  "offer": {
    "items": [ { "id": 31, "label": "Mobile", "is_active": true, "takes_wording": false },
               { "id": 33, "label": "Other",  "is_active": true, "takes_wording": true } ],
    "takes_new_choices": false,
    "min": null, "max": null,
    "accepted_mime_types": [], "max_file_size": null, "uploads_available": null,
    "relation": null,            // {"target":"contact"} | {"target":"entity","entity_type":{"id":"…","name":"Organization"}|null}
    "rows_min": null, "rows_max": null,
    "fields": null,              // repeater: the row's fields, every value null
    "takes_reminder": false,
    "year_may_be_unknown": false
  },
  "reminder_input": null         // {"cadence":"yearly","interval":1,"time":"09:00","timezone":"Europe/Paris","name":null}
}
```

- Every new key is decoded as optional. A missing `offer` triggers research R11.
- `input` is null when the field holds nothing, holds a file, or is a repeater (rows come in `rows`).
- `input.value` by type: string (text, textarea, url, email, phone); number (number; duration in minutes);
  bool; `"YYYY-MM-DD"` (date and recurring date; the year is a placeholder when `year_is_unknown`); int id
  (select, radio); `[int]` (multiselect); object `{po_box, extended, street, city, region, postal_code,
  country, country_name?}` (address); string id (relation).
- Decoding tests: `MonicaTests/Data/ContactPage/ContactPageDecodingTests.swift` gains one fixture per
  type with `offer`, one with `reminder_input`, one without `offer`, and an old kept copy (JSON without the
  new keys).

## 2. `PUT /api/v1/vaults/{vault}/contacts/{contact}/sections/{section}`: save

JSON body, holding only what changed (`SectionChanges.json()`, keys sorted for stable tests):

```json
{
  "fields": { "118": "+1 555 0199", "121": "1990-04-19", "130": [12, 31], "140": null,
              "150": [ { "id": "7", "values": { "151": "Flu" }, "labels": {}, "label_wordings": {} },
                       { "values": { "151": "COVID-19" }, "unknown_year": {} } ] },
  "labels": { "118": 32 },
  "label_wordings": { "118": null },
  "year_is_unknown": { "121": true },
  "new_choices": { "130": ["Finer Things Club"] },
  "reminders": { "121": { "cadence": "yearly", "interval": 1, "time": "08:30", "name": null } }
}
```

- A row of a repeater: `id` (left out for a new row), `values`, `labels`, `label_wordings`, keyed by child
  field id, and `unknown_year` (child date id → true). A row left out is deleted.
- An address is sent whole when any part changed. `country` is a code, or `""` for none, and
  `country_name` is sent only when it is not empty.
- A reminder removed: `"reminders": {"121": null}`.

### With a file: multipart

`POST` the same path, `Content-Type: multipart/form-data; boundary=…`, with a part `_method=PUT`, then the
body flattened (`SectionChanges.formParts()`):

```text
_method                      PUT
fields[118]                  +1 555 0199
fields[150][0][id]           7
fields[150][0][values][151]  Flu
labels[118]                  32
reminders[121][cadence]      yearly
year_is_unknown[121]         1
fields[160]                  <file bytes; filename="lease.pdf"; Content-Type: application/pdf>
fields[161]                  (empty: removes the file)
```

Booleans are `1`/`0`. Null is an empty string, which Laravel reads as null. A multiselect sends
`fields[130][]` once per id, and an empty selection sends `fields[130]` as an empty string.

### Answers

| Status | Meaning | App |
|---|---|---|
| 200 | `{"data": contact}` | keep the summary, close the sheet, reload pages + reminders (research R9) |
| 422 | `{"message", "errors": {key: [msg]}}` | problems by `FieldPath` (research R7); the rest at the top |
| 404 | contact or section gone | "This section no longer exists."; the page reloads |
| 403 | not allowed | the section's message (`.other(.notAllowed)`) |
| network, 5xx, 503 | unreachable | `.offline` / `.other`, draft kept, "Try again" |

## 3. `GET /api/v1/countries`: the country list of an address

```json
{ "data": [ { "code": "US", "name": "United States", "favourite_id": 12 },
            { "code": "AF", "name": "Afghanistan", "favourite_id": null }, … ] }
```

The account's favourite countries come first, then every country. A favourite appears twice. The app
shows a "Favourites" section (rows with `favourite_id`), then "All countries" (each code once), and is
searchable by name. It sends the `code`. Asked once per sheet and not kept.

## 4. `GET /api/v1/vaults/{vault}/search`: the record of a relation

`?query=…&group=people` for a relation to contacts, `group=entity-type-{id}` for one kind of record, and
no `group` (keeping only `entity-type-*` groups) for any kind. `per_page=25`. It is the same endpoint as
spec 008, read by `SearchRepository.records(vaultID:query:group:)` into `[LinkedRecord]` (id, name, kind,
initials and colour for a contact). Not kept.
