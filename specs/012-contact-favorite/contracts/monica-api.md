# Contract: Monica API used by this feature

Source: `routes/api.php` (line 526), `app/Http/Controllers/Api/ContactFavouriteController.php` and
`resources/docs/api/06-contacts.php` (id `contacts-favourite-update`) in the Monica repository. No
API change needed.

## Set whether a contact is a favourite

```http
PUT /api/v1/vaults/{vault}/contacts/{contact}/favourite
Authorization: Bearer {access token}
Accept: application/json
Content-Type: application/json

{"favourite": true}
```

- `{vault}` and `{contact}`: the ids the app already holds, percent-encoded as for the GET.
- `favourite` (boolean, required): the wanted state. Sending the state already stored is allowed and
  changes nothing.
- Rate limit: 60 requests per minute per user (shared with every write).

### Answers

| Status | Body | App |
| --- | --- | --- |
| 200 | `{"data": <contact>}`, the same contact object as `GET …/contacts/{contact}` | decoded as `ContactSummaryResource`, kept as the contact part |
| 401 | unauthenticated | the session manager renews or ends the session, as for every request |
| 404 | contact or vault unknown, or reached through the wrong vault | `ApiError.notFound` → the page's "not found" |
| 422 | `favourite` missing or not a boolean (never sent by the app) | `ApiError` other → "could not be changed" |
| 429, 5xx | throttled, server error | `ApiError` other → "could not be changed" |

## Fake instance (`FakeMonica`, DEBUG and tests)

- Answers `PUT /api/v1/vaults/{v}/contacts/{c}/favourite` for a contact of `settings.contactSheets`:
  rewrites `"is_favourite"` in that sheet's `contact` JSON to the value sent and answers 200 with it,
  so a later `GET` sees the change, and flips `isFavourite` of the contact with the same id in
  `settings.contacts`, so the list and its Favourites filter agree; 404 for an unknown vault or contact; 422 for a body without a
  boolean `favourite`; `.notConnectedToInternet` when `failingContactRoutes` contains `.favourite`.
- Records the request (method, path, body) like every other, so tests can assert what was sent.
