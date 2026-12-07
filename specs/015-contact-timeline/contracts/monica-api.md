# Contract: Monica API used by the whole timeline

All requests are `GET`, under `/api/v1`, with the session's bearer token, as described in
`resources/docs/api/22-life-events.php`. Every one already exists: no Monica change.
`{v}` is the vault id, `{c}` the contact id, both percent-encoded.

## 1. Counts per slice

`GET /vaults/{v}/life-event-slices?contact={c}`

```json
{
  "data": [
    {"slice": "upcoming", "count": 2, "total": 2},
    {"slice": "past", "count": 14, "total": 27},
    {"slice": "2025", "count": 14, "total": 18},
    {"slice": "2024", "count": 0, "total": 9}
  ],
  "meta": {"total": 29, "today": "2026-11-22"}
}
```

Read: `data[].slice` and `data[].count` only. A missing `upcoming` or `past` counts 0; a year with
`count` 0 gets no section. An unknown slice value is ignored.

Used by: the whole timeline (every load) and the contact page's timeline part (for `upcoming`).

## 2. A page of one slice

`GET /vaults/{v}/life-events?contact={c}&slice={upcoming|past}&per_page=30&page={n}`

Answer: a page of life events as the contact page already decodes them (`LifeEventResource`: `id`,
`attributes.{name, happened_on, date_precision, location, narrative, participants[].{id, name}}`),
and `meta.{page, per_page, total}`. `upcoming` comes nearest first, `past` newest first.

## Errors (all routes)

| Answer | Meaning on this screen |
|--------|------------------------|
| 404 | the contact (or vault) is gone: "not found", the contact's copy forgotten |
| 401 after renewal | session ended: the app's usual flow |
| no connection, timeout, 5xx | kept copy with "Not up to date", or the error with "Try again"; for a later page, the footer's "Try again" |
| 422 | not expected (slice values are fixed): treated as an unexpected answer |

## Fake instance (`Monica/Debug/FakeMonica+ContactPage.swift`)

- `ContactSheet` gains `upcomingLifeEvents: [String]` (nearest first); `lifeEvents` stay the past ones,
  newest first.
- `life-events?contact=` honours `slice` (`upcoming` → `upcomingLifeEvents`, `past` or absent →
  `lifeEvents`), `page` and `per_page`.
- New route `life-event-slices?contact=`: counts computed from both lists (years read from
  `happened_on`), failable through `failingContactRoutes` (`lifeEventSlices`).
- A fake contact with 75 past life events over several years and 2 upcoming ones, for paging.
