# Contract: the Monica API used by Knowledge

Every call is a `GET`, signed with the session's token through `SessionManager.authorized(...)`.
`{vault}` is the vault's id (the API takes its id or slug). Source:
`resources/docs/api/33-knowledge-folders.php` and `34-knowledge-notes.php` in the Monica repository.
No Monica change is needed.

## GET /api/v1/vaults/{vault}/knowledge/folders

Every folder of the vault, whole, in the vault's order.

```json
{"data":[{"type":"knowledge_folder","id":"2b7e4c91-…","attributes":{
  "name":"Office","position":1,"note_count":1,"list_count":1,
  "notes":[{"id":"7a2d9e4f-…","title":"Dundies speech"}],
  "lists":[{"id":"e94b1c37-…","title":"Paper clients"}],
  "created_at":1773331200,"updated_at":1773331200},
  "links":{"web":"https://…/vaults/dunder-mifflin/knowledge"}}]}
```

Read: `id`, `name`, `position`, `notes[]`, `lists[]`. `note_count` and `list_count` are not read:
the counts are those of the arrays shown. `updated_at` may be null.

## GET /api/v1/vaults/{vault}/knowledge/notes

Every note of the vault, by title, without its text.

```json
{"data":[{"type":"knowledge_note","id":"7a2d9e4f-…","attributes":{
  "title":"Dundies speech","folder":{"id":"2b7e4c91-…","name":"Office"},
  "created_at":1773331200,"updated_at":1773417600},
  "links":{"self":"…","web":"…"}}]}
```

Read: `id`, `title`, `folder.id`, `created_at`, `updated_at` (nullable).

## GET /api/v1/vaults/{vault}/knowledge/notes/{note}

One note with its text.

```json
{"data":{"type":"knowledge_note","id":"7a2d9e4f-…","attributes":{
  "title":"Dundies speech","body":"# Who might win\n…",
  "headings":[{"text":"Who might win","level":1,"anchor":"who-might-win"}],
  "folder":{"id":"2b7e4c91-…","name":"Office"},
  "created_at":1773331200,"updated_at":1773417600},
  "links":{"self":"…","web":"…"}}}
```

Read: the fields of the list, plus `folder.name` and `body` (nullable). `headings` is not read (R6).

## Errors

| Answer | Meaning | App |
|---|---|---|
| 404 on folders or notes | the vault is gone or of another account | vault not found, its Knowledge copy forgotten |
| 404 on one note | the note is gone | "This note no longer exists.", its copy deleted |
| 401 / renewal refused | session ended | handled by `SessionManager` (sign out) |
| 429, 5xx, no network | | the instance's message or the connection error; the copy stays with "Not up to date" |
| unreadable JSON | | `unexpectedAnswer`, as other screens |

A row of `notes[]` or `lists[]` without an `id` or a `title`, or a note in the notes list without a
folder, is dropped rather than failing the whole answer.

## Fake instance

`Monica/Debug/FakeMonica+Knowledge.swift` answers these three routes (research R11).
