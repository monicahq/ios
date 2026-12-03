# Contract: Vault search, people only

The app reads one existing endpoint of the Monica API (`../monica/resources/docs/api/21-search.php`,
`app/Http/Controllers/Api/SearchController.php`). No Monica change. Same contract as Android
(`../android/specs/008-contact-search/contracts/vault-search.md`).

## Request

```
GET /api/v1/vaults/{vaultID}/search?query={text}&scope={vault|account}&group=people&page={n}&per_page=25
Authorization: Bearer {access token}
Accept: application/json
```

- `vaultID`: percent-encoded as a path segment.
- `query`: trimmed, 2 to 255 characters, percent-encoded with `+` sent as `%2B` (as
  `ContactRepository` does).
- `group=people`: always (research R1).
- Rate limit: 60 a minute per token; with the 300 ms pause, typing does not reach it.

## Answer 200

```json
{
  "data": [
    {
      "group": "people",
      "label": "People",
      "total": 31,
      "next_page": 2,
      "results": [
        {
          "type": "contact",
          "id": "9f1c3a2e-7b4d-4c1a-8e2f-5d6b7a8c9e01",
          "name": "Dwight Schrute",
          "vault": { "id": "2c7e9b14-1f3a-4d5e-9a8b-6c4d3e2f1a07", "name": "Dunder Mifflin" },
          "archived": false,
          "date": null,
          "matched": { "label": "Employer", "excerpt": "Schrute Farms" }
        }
      ]
    }
  ],
  "meta": { "query": "farms", "scope": "vault" }
}
```

- `data` empty: nobody found → `SearchPage(people: [], total: 0, nextPage: nil)`.
- `matched` null: found in the name. `excerpt` null: a link or a sensitive value.
- `label`, `date`, `meta` and unknown fields are not used.

## Other answers

| Status | Meaning | App |
|---|---|---|
| 401 (after one renewal) | session ended | `SessionManager` ends the session → welcome screen (FR-018) |
| 403 | not allowed | `.failed(.notAllowed)` → `failed`, Try Again |
| 404 | vault not the account's (deleted meanwhile) | `.notFound` → `failed(.unexpectedAnswer)`, Try Again |
| 422 | text too short | `tooShort` |
| 429 | rate limited | `.failed(.unexpectedAnswer)` → `failed`, Try Again |
| 503 | search engine down | `.failed(.unavailable)` (new, research R5) → `unavailable` (FR-016) |
| network failure, timeout | offline | `keptPeople` → `offline` or `needsConnection` (FR-015a/b) |

## 503 elsewhere (FR-017a)

`Response.decoded()` and `SessionManager.authorizedGet` map 503 to `AuthError.unavailable` for every
endpoint; every screen already shows `error.message`, now "The instance cannot answer right now.
Try again in a moment."

## Offline source (existing, read only)

`CachedContact` records of the vault (or of every vault), with `name`, `nickname`, `detail`,
`vaultID`; `Freshness` records `contacts:<vault>:<filter>` for the date; vault names from
`VaultRepository.cachedVaults()`. Nothing is written.

## Fake instance

`FakeMonica+Search.swift` (Debug only) answers this route from the fake vaults' contacts: a contact
matches when every word is in its name (then `matched` null) or in one of its columns (then
`matched` = the column's label and value; `excerpt` null for a column marked sensitive or a link);
`scope=account` searches every vault; 25 a page with `next_page`; `Settings.searchUnavailable`
answers 503; a query under two letters or digits answers 422. `FakeMonica.Contact` gains
`isArchived`.
