# Contract: Monica API used by Edit contact

All under `/api/v1`, bearer token, JSON unless said. Minimum instance: v6.0.0-preview.2.
Errors: 404 `{"message": …}`; 422 `{"message": …, "errors": {field: [msg]}}` (policy refusals included).

| Action | Request | Success | Refusals |
|---|---|---|---|
| Read | `GET vaults/{v}/contacts/{c}` | 200 contact (name parts, `name_representations`, `structure_version_id`, `avatar`) | 404 |
| Save name | `PUT vaults/{v}/contacts/{c}/name` body: changed keys of `prefix first_name middle_name last_name suffix maiden_name nickname name_order` (null clears) | 200 contact | 422 per field |
| Save ways of writing | `PUT …/name-representations` body: `name_representations` (whole list), `display` (0-based), `nickname`, `maiden_name` | 200 contact | 422 on `name_representations` or `name_representations.N.key` |
| Upload photo | `POST …/avatar` multipart field `avatar` (jpeg/png/webp, ≤ 5 MB, ≤ 8192 px) | 200 contact, `avatar` set | 404 empty message = uploads off (R4); 422 on `avatar` (type, size, storage); 413 |
| Remove photo | `DELETE …/avatar` | 200 contact, `avatar: null` | 404 |
| Template choices | `GET templates?per_page=100`, `GET templates/{t}/versions?per_page=100` | paged lists | — |
| Preview template | `GET …/template-preview?template={uuid}&structure_version_id={int}` | 200 `template_change_preview` | 404; 422 on `template` |
| Change template | `PUT …/template` body `template`, `structure_version_id` | 200 contact | 404; 422 on `template` |
| Make partial | `PUT …/partial` body `{"partial": true}` | 200 contact | 422 on `partial` (me, archived, already partial) |
| Delete | `DELETE vaults/{v}/contacts/{c}` | 204 | 422 on `contact` (me); 404 already deleted |

Fake: `FakeMonica` answers each of these from `contactSheets` (Debug), with `failingContactRoutes` and
`override` for failures, as `favourite` does.
