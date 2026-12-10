# Contract: the Monica API used by the Logs page

These endpoints already exist and are read only (`routes/api.php`, `resources/docs/api/08-logs.php`,
`09-emails-sent.php`). They are authorized with the session's OAuth token through
`SessionManager.authorized`. The language of `author` and `description` is the one `Accept-Language`
announces, which is the app's language.

## GET /api/v1/logs?page={n}&per_page=50

The account log, newest first.

```json
{
  "data": [
    {
      "type": "log",
      "id": "12",
      "attributes": {
        "author": "Michael Scott",
        "action": "api_key_created",
        "parameters": {"name": "Dundie awards bot"},
        "description": "Created the API key called Dundie awards bot",
        "source": "web",
        "ip_address": "192.168.1.24",
        "created_at": 1756339200
      },
      "links": {"self": "…/logs/12"}
    }
  ],
  "meta": {"page": 1, "per_page": 50, "total": 2}
}
```

The app reads `id`, `author`, `action`, `description`, `ip_address` (nullable) and `created_at`.

## GET /api/v1/emails-sent?page={n}&per_page={5|25}

The emails sent for the account, most recently sent first, **without** `body`. The page asks for
`per_page=5` for its section and the full list asks for `per_page=25`.

```json
{
  "data": [
    {
      "type": "email_sent",
      "id": "42",
      "attributes": {
        "email_type": "new_login",
        "subject": "A sign-in from a new place",
        "email_address": "michael.scott@dundermifflin.com",
        "delivery_status": "delivered",
        "sent_at": 1756339200,
        "delivered_at": 1756339260,
        "bounced_at": null,
        "complained_at": null,
        "created_at": 1756339200
      }
    }
  ],
  "meta": {"page": 1, "per_page": 5, "total": 7}
}
```

The app reads `id`, `subject` (nullable), `email_address`, `delivery_status` (`complained`,
`bounced`, `delivered`, `sent`) and `sent_at` (nullable).

## GET /api/v1/emails-sent/{id}

One email, with `body`: HTML cleaned by the instance (no `<a>`, no `http(s)://` address), or null.
An email of another account answers 404.

## Errors

These are handled as on every other screen, through `ApiError`:

- No connection or a timeout: the copy and the "Not up to date" notice, or the connection error when
  there is no copy. On a later page, the footer's offline line.
- 401: the session ends through `SessionManager`, as everywhere.
- 404 on one email: its message is shown on the email screen, and its kept copy (if any) is deleted.
- 429 or 5xx: the instance's message, and what is shown stays.

## Fake instance

`Monica/Debug/FakeMonica+Logs.swift` answers these three routes with the cases listed in research R11,
and honours `page` and `per_page`.
