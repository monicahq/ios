# Data Model: Edit and Delete a Contact

No new table. The `.contact` part of `CachedContactPart` (JSON) grows; every new key is optional when
decoding, so copies written before keep opening.

## ContactSummary (extended, `Monica/Data/ContactPage/ContactPage.swift`)

Existing: `id`, `name`, `hasPhoto`, `isFavourite`, `isPartial`, `isArchived`, `isMe`, `age`,
`templateName`, `lastInTouch`, `updatedAt`.

Added (from `attributes` of `GET …/contacts/{contact}`):

| Field | API key | Type | Rule (instance) |
|---|---|---|---|
| `prefix` | `prefix` | String? | ≤ 50 |
| `firstName` | `first_name` | String? | ≤ 255 |
| `middleName` | `middle_name` | String? | ≤ 255 |
| `lastName` | `last_name` | String? | ≤ 255 |
| `suffix` | `suffix` | String? | ≤ 50 |
| `nameOrder` | `name_order` | NameOrder? (`givenFirst`, `familyFirst`) | nil = reader decides |
| `nickname` | `nickname` | String? | ≤ 255 |
| `maidenName` | `maiden_name` | String? | ≤ 255 |
| `nameRepresentations` | `name_representations` | [NameRepresentation]? | nil = instance too old |
| `structureVersionID` | `structure_version_id` | Int? | the template version used |

## NameRepresentation

| Field | API key | Type | Rule |
|---|---|---|---|
| `id` | `id` | String? | nil for one not saved yet |
| `kind` | `kind` | `written` \| `transliteration` \| `phonetic` | required |
| `language` | `language` | String? | BCP 47, ≤ 35 |
| `script` | `script` | String? | ISO 15924, 4 letters |
| `phoneticSystem` | `phonetic_system` | String? | required for phonetic only, ≤ 32 |
| `formattedName` | `formatted_name` | String? | ≤ 255; not for phonetic; else required without parts |
| `prefix`, `givenName`, `additionalName`, `familyName`, `suffix` | same snake keys | String? | 50/255/255/255/50 |
| `nameOrder` | `name_order` | NameOrder? | |
| `isDisplay` | `is_display` | Bool | exactly one; never phonetic |

## NameDraft (edit state, not stored)

The form's values: the display name's parts, `nickname`, `maidenName`, the representations being
edited, which one is the display. `changes(from: ContactSummary) -> [String: Any?]` gives only the keys
that differ (emptied → `null`). `hasChanges` drives the discard question.

## TemplateChoice / TemplateVersionChoice (loaded on demand, not stored)

`TemplateChoice`: `id` (uuid), `name`, `versions: [TemplateVersionChoice]`.
`TemplateVersionChoice`: `id` (Int, the structure version id), `number`, `isCurrent`.
Filtered from `GET /templates` (`applies_to == contact`, `is_active`, `published_version_number != nil`)
and `GET /templates/{t}/versions` (`status == published`).

## TemplateChangePreview (not stored)

`isChange`, `from`/`to` (template name, version number), `setAside`, `broughtBack`
(`[{label, section, count}]`), `remindersStopped`, `remindersRestarted` (`[label]`).

## EditAction state (ContactEditUiState)

One action at a time: `idle` → `running(Action)` → `idle` with, on failure, `failure(Action, EditFailure)`
where `EditFailure` = `offline` | `refused(message, fields)` | `other(AuthError)` | `uploadsOff`.
`Action` = `saveName`, `uploadPhoto`, `removePhoto`, `previewTemplate`, `changeTemplate`, `makePartial`,
`delete`. A deletion that succeeds ends in `deleted`, which closes the sheet and the page.

## Availability (display only, R7)

- `canDelete` = `!isMe`; reason: the web's me-contact sentence.
- `canMakePartial` = `!isMe && !isArchived`; shown only when `!isPartial`; reasons: the web's sentences.
