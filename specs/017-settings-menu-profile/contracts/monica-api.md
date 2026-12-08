# Contract: Monica API calls

All endpoints are on Monica `main` since monicahq/monica#8163 (2026-12-08), documented in
`resources/docs/api/03-profile.php`. No Monica change is needed. Every call goes through
`SessionManager` (renewal and one retry after a 401). 403 → `notAllowed`, 503 → `unavailable`,
429 → `tooManyAttempts` (new), 422 → `Refusal` with `errors` by field.

## 1. `GET /api/v1/me`: read the profile

```jsonc
{ "data": { "type": "user", "id": "1",
  "attributes": {
    "first_name": "Michael", "last_name": "Scott",
    "email": "michael.scott@dundermifflin.com", "email_verified": true,
    "name_order": "given_first",
    "has_photo": true, "has_password": true, "uploads_available": true, "has_subscription": false,
    "updated_at": 1756339200
    // …locale, timezone, list preferences: not read
  },
  "links": { "self": "https://…/api/v1/me", "photo": "https://…/api/v1/me/photo/96" } } }
```

## 2. `PUT /api/v1/me`: save the names

Body `{"first_name": "Michael", "last_name": "Scott"}` (both sent, trimmed). 200 → the user (as 1).
422 under `first_name` / `last_name`.

## 3. `GET /api/v1/me/photo/{96|192}`: the photo

`Accept: image/*`. 200 → WebP bytes, square. 404 → no photo. Never written to disk.

## 4. `POST /api/v1/me/photo`: put up a photo

Multipart form data, one file part `photo` (`photo.jpg`, `image/jpeg`, ≤ 5 MB). 200 → the user,
`has_photo` true. 404 → uploads not available (reload the profile). 422 under `photo`.

## 5. `DELETE /api/v1/me/photo`: remove it

200 → the user, `has_photo` false, `links.photo` null. Idempotent.

## 6. `PUT /api/v1/me/email`: change the address

Body `{"email": "new@example.com", "password": "…"}`. 200 → the user, `email_verified` false.
422 under `password` ("That is not the right password." or the no-password message) — checked first;
422 under `email` (invalid, taken, too long). 429 after five tries a minute.

## 7. `DELETE /api/v1/me`: delete the account

Body `{"password": "…"}` (JSON). 204 → every token is revoked: end the session locally, no revocation
request. 422 under `password`, or under `account` (payment provider unreachable, deletion failed:
nothing deleted, can be retried). 429 after five tries a minute.

## FakeMonica (`Monica/Debug/FakeMonica.swift`)

Gains these routes with the person's state in memory (names, email, photo bytes, `hasPassword`,
`uploadsAvailable`, `hasSubscription`, password `"secret"`), and switches to force each error
(422 per field, 404 uploads, 429, unreachable), for tests and previews.
