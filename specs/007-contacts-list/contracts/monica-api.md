# Contract: what People asks of the instance

One endpoint, already public (`resources/docs/api/06-contacts.php`, "List contacts"). No Monica change.

## Request

```http
GET /api/v1/vaults/{vault}/contacts?filter={filter}&sort=name&per_page=100&page={n}[&query={text}]
Authorization: Bearer <access token>
Accept: application/json
```

| Parameter | Values sent | Why |
|---|---|---|
| `filter` | `all`, `favourites`, `names-only` | Everybody, Favourites, Partial (partial contacts are only in `names-only`) |
| `sort` | `name` | the web's default order, stated explicitly |
| `per_page` | `100` | the largest page |
| `page` | 1, 2, … | while loaded rows < `meta.total` |
| `query` | the search text, trimmed, ≤ 255 characters, percent-encoded | omitted when empty |

`{vault}` is the vault's id, percent-encoded as a path segment.

## Response read

```json
{
  "data": [
    {
      "type": "contact",
      "id": "8f7c…",
      "attributes": {
        "name": "Pam Beesly",
        "nickname": "Pammy",
        "avatar": { "id": "3f6c…", "url": "…" },
        "is_favourite": true,
        "is_partial": false,
        "is_me": false,
        "last_interaction_at": 1756166400,
        "updated_at": 1756339200
      },
      "columns": [
        { "source": "email", "values": ["pam@dundermifflin.com", "pambeesly@gmail.com"] },
        { "source": "phone", "values": [] },
        { "source": "last-spoke", "values": ["3 weeks ago"] }
      ]
    }
  ],
  "meta": { "page": 1, "per_page": 100, "total": 152 }
}
```

Only these fields are read; the others are ignored. Missing optional fields read as false or nil.
A row that cannot be read (no `id`, no `name`) is dropped, not the page.

## Answers

| Status | Meaning for People |
|---|---|
| 200 | the page; `data` empty for a vault or a search with nobody |
| 401 | handled by `SessionManager` (renewal, or the session ends) |
| 404 | the vault no longer exists: "vault not found", its copy forgotten |
| 422 | a parameter refused (should not happen): an unexpected answer |
| 429, 5xx, no network | the copy shown as not up to date, or the connection error without one |

## Photos

Unchanged from the dashboard: `GET /api/v1/vaults/{vault}/contacts/{contact}/avatar` through
`AvatarRepository`, only when `attributes.avatar` is not null, kept in memory only.

## Rate

Page 1 per opening, filter change or search (after a 300 ms pause), then one per 100 rows scrolled:
far under the API's 60 requests a minute.
