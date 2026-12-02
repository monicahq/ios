# Contract: what the dashboard consumes from the instance

Every call goes through `SessionManager.authorized` (bearer token, renewal and one retry on 401),
as in `specs/003-vaults-list/contracts/monica-api.md`. `{v}` is the vault's id, percent-encoded.
Sources: Monica `resources/docs/api/06-contacts.php`, `20-reminders.php`, `22-life-events.php`
(`origin/main` at `c4b0aa05f`).

## Calls

| Section | Call |
|---|---|
| top bar | `GET /api/v1/vaults/{v}` (unchanged, `VaultRepository.vault(id:)`) |
| Timeline | `GET /api/v1/vaults/{v}/life-events?slice=past&per_page=3` |
| Needs your attention | `GET /api/v1/vaults/{v}/reminder-occurrences?per_page=3` |
| Favourite people | `GET /api/v1/vaults/{v}/contacts?filter=favourites&sort=name&per_page=3` |
| Recently viewed | `GET /api/v1/vaults/{v}/contacts?sort=last-viewed&direction=desc&per_page=5` |
| a face's photo | `GET /api/v1/vaults/{v}/contacts/{c}/avatar`, `Accept: image/*` (unchanged, `AvatarRepository`) |

## Attributes read (all others ignored)

Every answer is a page: `{ "data": [ { "id", "attributes": {…} } ], "meta": { "total" } }`.

**Life event**: `id`, `name`, `happened_on` (`Y-m-d`), `date_precision`, `participants[].name`.

**Reminder date**: `id` (may be null), `reminder`, `name`, `date` (`Y-m-d`), `category`
(`overdue` | `today` | `upcoming` | null), `subject` (`{ type, id, name }`; type `contact` or other).

**Contact**: `id`, `name`, `avatar` (null or an object; only its presence is read),
`last_consulted_at` (Unix seconds or null).

## Answers

| Answer | Section |
|---|---|
| 200, decodes | `loaded`, kept in the copy |
| 200, a row cannot be read (bad date, missing name) | that row dropped, the others shown |
| 200, the page itself cannot be decoded | failure (below) |
| 404 for the vault (`GET /api/v1/vaults/{v}`) | screen says the vault no longer exists; its sections erased from the copy |
| 404 for a section's call | failure (the vault call decides whether the vault exists) |
| 422 on Recently viewed | `unavailable`: instance before PR #8114, section left out |
| 422 on another section | failure |
| 403, 5xx, network failure, timeout | copy shown with "Not up to date", else the error with "Try again" |
| 401 twice, session ended | nothing changes; the app returns to the welcome screen, as today |
