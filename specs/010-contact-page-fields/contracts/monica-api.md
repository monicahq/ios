# Contract: the Monica API this feature reads

All requests carry the session's bearer token and go through `SessionManager` (renew and retry on
401, `.cancelled` when the session changed). Decoding is lenient: every key below is optional unless
marked, so an instance without it still reads (FR-012 fallback).

## 1. `GET /api/v1/vaults/{vault}/contacts/{contact}/pages` (changed by monicahq/monica#8129)

Unchanged request (spec 009, request 2). Per field, at the top of a section and inside `rows[].fields`:

```json
{
  "id": "12", "key": "phone", "label": "Phone", "type": "phone",
  "is_required": false, "is_sensitive": false, "is_hidden": false,
  "stores_value": true,
  "help_text": null,
  "value": "+1 212 555 0198 (Mobile)",
  "input": { "value": "+12125550198", "label_id": 4, "label_wording": null,
             "year_is_unknown": false, "month_is_unknown": false },
  "choices": null,
  "address_lines": null,
  "reminder": null,
  "record": null,
  "file": null,
  "rows": null,

  "value_label": "Mobile",                 // pending: research R2
  "unlabelled_value": "+1 212 555 0198"    // pending: research R2
}
```

| Key | When set | Read as |
|---|---|---|
| `stores_value` | always (#8129) | `false`: divider, heading or help, no value |
| `help_text` | a help element's words; any field's own help | `helpText` |
| `choices` | multiselect with picks | `[String]`, the list's order |
| `address_lines` | address not empty | `[String]` |
| `reminder` | date / recurring_date at a section's top level, an active reminder follows | `String`, the web's phrase |
| `record` | relation pointing somewhere | `{type: "contact"\|"entity", id, name, initials?, avatar_colour?, is_partial?, entity_type?}` |
| `file` | file, image, avatar | `{id, name, url, mime_type, size, content}`; `content` is request 2's address |
| `value_label`, `unlabelled_value` | phone, email, address (pending) | R2 |

A hidden field (`is_hidden: true`) has every detail null. Unknown `type` values are kept as strings.

Example of layout elements: `{"type": "divider", "stores_value": false, "label": "", ...}`,
`{"type": "heading", "label": "Ways to connect", ...}`, `{"type": "help", "help_text": "Tap a number to
call.", ...}`.

## 2. `GET /api/v1/vaults/{vault}/contacts/{contact}/files/{file}/content` (new in #8129)

Asked only at the address given in `file.content` (never built by the app), through
`SessionManager.authorizedFile(at:)`, which refuses an address outside the instance.

| Answer | Meaning | App |
|---|---|---|
| 200, body = bytes, `Content-Type` = the file's type, `Content-Disposition` with the name | the file | image: `AvatarRepository` (must be `image/*`); file: written to `OfflineCopy.downloads` and previewed |
| 404 | file gone, not this contact's, sensitive without the scope, or the `file-upload` flag off | "This file is not available" |
| 401 | session (renewed once, then ended) | as every request |
| network error, 5xx, 429 | | offline: "Not available offline"; otherwise Try again |

`Cache-Control: private, max-age=31536000, immutable`: the app still keeps images in memory only
(research R6) and files only while previewed (R7).

## 3. Monica addition (research R2): monicahq/monica#8130

In `ContactPagesResource::field()` of `../monica`, for a field whose type `usesALabelList()` (email,
phone, address) and that is shown:

- `value_label`: `label_wording` if not blank, else the label list item's label (`valueListItem?->label`),
  else null; the words `FieldValueFormatter::labelled()` puts in brackets;
- `unlabelled_value`: what `labelled()` writes before the bracket (grouped phone, email, address on one
  line), null when nothing is held.

Null for any other type and when hidden. Documented in `resources/docs/api/06-contacts.php`, a new
changelog entry (`Changed`, not breaking), tests in `ContactPagesControllerTest`. The key names above
are the proposal; this contract is updated to the names merged.
