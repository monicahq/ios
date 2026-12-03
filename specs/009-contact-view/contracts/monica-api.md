# Contract: what the contact page reads from Monica

Every request is a `GET` through `SessionManager.authorized("GET", path)` (it renews and retries) and
is decoded with `MonicaClient.Response.decoded()`. Paths are under the signed-in instance. Monica at
`817dc7049` or later (the pages endpoint, #8120). Reading never writes the account log nor counts as
a consultation (API docs), so opening a contact changes nothing on the instance (FR-017).

## Requests

| # | Part | Path | Query | Fields read |
|---|---|---|---|---|
| 1 | contact | `/api/v1/vaults/{v}/contacts/{c}` | none | `data.id`; `attributes.{name, initials, avatar_colour, avatar, is_favourite, is_partial, is_archived, is_me, age, template_name, last_interaction_at, updated_at}` |
| 2 | pages | `/api/v1/vaults/{v}/contacts/{c}/pages` | none | `attributes.pages[].{id, key, label, sections[].{id, title, fields[]}}`; field `{id, label, type, is_hidden, value, input.value, file.name, rows[].{id, fields[]}}` |
| 3 | reminders | `/api/v1/vaults/{v}/contacts/{c}/reminder-occurrences` | `per_page=100` | `data[].id`; `attributes.{reminder, name, date, category, answer, cancelled_reason}` |
| 4 | reminders | `/api/v1/vaults/{v}/contacts/{c}/reminders` | `per_page=100` | `data[].id`; `attributes.{cadence, interval}` |
| 5 | relationships | `/api/v1/vaults/{v}/contacts/{c}/relationships` | `per_page=100&page=n` until `meta.total` | `data[].id`; `attributes.{relationship_type.{id, name}, status, contact_a, contact_b}`, each side `{id, name, is_partial, role}` |
| 6 | relationships | `/api/v1/relationship-types` | `per_page=100&page=n` until `meta.total` | `data[].id`; `attributes.system_behavior` |
| 7 | groups | `/api/v1/vaults/{v}/contacts/{c}/groups` | none | `data[].id`; `attributes.{group.name, joined_on, left_on, is_current}` |
| 8 | timeline | `/api/v1/vaults/{v}/life-events` | `contact={c}&slice=past&per_page=5` | `data[].id`; `attributes.{name, happened_on, date_precision, location, narrative, participants[].{id, name}}`; `meta.total` |

`{v}` and `{c}` are ids, percent-encoded as `ContactRepository` does. Decoding is lenient as elsewhere:
every attribute but the names is optional; an unknown field `type` is kept as text; `rows[].id`
arrives as an integer and is read as an integer or a string.

Requests 3 and 4 run together, then are joined; so do 5 and 6. A part succeeds only when all its
requests do.

## Answers

| Answer | `contact` part | Other parts |
|---|---|---|
| 200 | `loaded(answer, nil)`, copy replaced | `loaded(answer, nil)`, copy replaced |
| 404 | page `notFound`, the contact's kept parts forgotten | ignored once the contact is not found; `groups` → `unavailable` (groups off) |
| network / 5xx / 429 / timeout | copy with `staleSince` = its date, or `failed` | the same, per part |
| 422 | `failed(.unexpectedAnswer)` unless a copy | the same |
| session ended / expired / cancelled | unchanged: the app goes back to welcome | the same |

## Kept (offline copy)

`CachedContactPart`, one per (vault, contact, part), its value as JSON
([data-model.md](../data-model.md)). Written right after each successful answer; never written from
anything else. No photo address is kept.

## Not used

`…/markdown`, `…/vcard` (exports), `…/reminder-occurrences/{o}/answer` (a write, inactive here),
`templates/{t}/versions/{n}` (the pages endpoint already joins structure and values).
