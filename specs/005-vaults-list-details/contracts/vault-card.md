# Contract: Vault Card Details

## What the app consumes from the instance

Defined by Monica PR #8062 (`specs/167-vault-card-api/contracts/api.md` in the Monica repository).

| Call | Used for |
|---|---|
| `GET /api/v1/vaults?sort=recent&page=N&per_page=100` | The list in the web order, with `last_visited_at`, `faces`, `upcoming_reminder_count` |
| `GET /api/v1/vaults/{id}` | Unchanged use (vault screen); the new attributes are read and kept too |
| `GET <faces[].avatar_url>` | A face's photo, with the bearer token and `Accept: image/*`, only when under the instance's address |

Answers handled for the photo:

| Answer | Card |
|---|---|
| 200 with `image/*` | Photo (initials if the bytes do not decode) |
| 404, 403, other status, network failure, address not under the instance | Initials, silently, not kept |
| 401 | Renewal and one retry, as every call; a second 401 ends the session as today |
| Session ended or changed meanwhile | Nothing shown; the app goes back to the welcome screen as today |

## What the screen shows (UI contract)

A card for a vault with `faces` (current instance):

```
┌──────────────────────────────────────────┐
│ [P]  Personal                 (Default)  │
│      Opened 3 days ago                   │
│                                          │
│  (●)(●)(PB)(DS)  and 21 more             │
├──────────────────────────────────────────┤
│  2                                       │
│  Dates this month                        │
└──────────────────────────────────────────┘
```

- Faces: 32 pt circles (scaled with Dynamic Type), overlapping slightly, photo or initials or a
  person symbol, outlined at 3:1; hidden from VoiceOver.
- Empty vault: "Nobody in it yet" in place of the faces.
- Footer left out when `upcoming_reminder_count` is missing.
- Accessibility text sizes: the square above the text (as today), "and N more" under the faces.

A card for a vault without `faces` (older instance, or a copy written before the upgrade): today's
card, unchanged.

Spoken label of a card (one element, button trait), in the order of the card:

`<name>, <opened line>, <Default>, <N contacts | No contacts>, <N dates this month>`

Parts that are not shown are not spoken.

## Strings

See research.md, R9. Every key exists in English and French in `Localizable.xcstrings`.
