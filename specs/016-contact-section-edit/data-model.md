# Data Model: Edit a Section of a Contact's Page

Reading types live in `Monica/Data/ContactPage/` and are `Codable`, because the offline copy keeps the
pages as JSON. Every new property is optional, so a copy kept before this version still decodes (no
SwiftData schema change). Editing types live in `Monica/Data/ContactPage/SectionEdit*.swift`. They are pure
values with unit tests and are never kept.

## Reading: what `TemplateField` gains

| Property | Type | From the pages answer | Why |
|---|---|---|---|
| `isRequired` | `Bool?` | `is_required` | marked in the form, checked before sending |
| `input` | `FieldInput?` | `input` | the stored value in the save's shape (the draft's baseline) |
| `offer` | `FieldOffer?` | `offer` (monica#8160) | what the field accepts; nil before #8160, for layout, avatar, hidden |
| `reminderInput` | `ReminderInput?` | `reminder_input` (monica#8160) | the active reminder of a date |

`FieldRow` gains nothing: its fields are `TemplateField`s and carry the same.

`TemplateSection` gains `isEditable: Bool` (computed): one field that is not hidden has an input kind
other than read only (see `FieldDraft.make`).

### FieldInput

| Property | Type | Notes |
|---|---|---|
| `value` | `JSONValue?` | string, number, bool, array of ids, address object, record id; kept as given |
| `labelID` | `Int?` | `label_id` |
| `labelWording` | `String?` | `label_wording` |
| `yearIsUnknown` | `Bool` | default false |
| `monthIsUnknown` | `Bool` | default false; sent back unchanged, never offered (research R2) |

`JSONValue` is a small `Codable, Hashable, Sendable` enum (`string`, `number(Double)`, `bool`, `array`,
`object`, `null`). It is needed because `input.value` changes shape with the field's type.

### FieldOffer

| Property | Type | For |
|---|---|---|
| `items` | `[OfferedItem]` | select, radio, multiselect; labels of email, phone, address |
| `takesNewChoices` | `Bool` | multiselect |
| `min`, `max` | `Double?` | number |
| `acceptedMimeTypes` | `[String]` | file, image (empty means any kind) |
| `maxFileSize` | `Int?` | file, image, in bytes |
| `uploadsAvailable` | `Bool?` | file, image |
| `relation` | `RelationTarget?` | relation |
| `rowsMin`, `rowsMax` | `Int?` | repeater |
| `rowFields` | `[TemplateField]?` | repeater: `offer.fields`, the fields of a new row |
| `takesReminder` | `Bool` | date, recurring date at the top of a section |
| `yearMayBeUnknown` | `Bool` | recurring date |

`OfferedItem(id: Int, label: String, isActive: Bool, takesWording: Bool)`.
`RelationTarget`: `.contact` or `.entity(typeID: String?, typeName: String?)`.
`ReminderInput(cadence: ReminderRepeat.Cadence, interval: Int, time: String /* HH:MM */, timezone: String?, name: String?)`.

`SectionBlocks.Block.card` gains `sectionID: String?` and `isEditable: Bool` on the first card of a section
(research R12).

## Editing (pure, tested)

### FieldPath

`FieldPath(fieldID: String, row: Int? = nil, childID: String? = nil)`: a field, or a sub-field of a row.
`Hashable`. `FieldPath.from(errorKey:) -> FieldPath?` reads a 422 key (research R7).

### SectionDraft

| Property | Type | Notes |
|---|---|---|
| `sectionID` | `String` | |
| `title` | `String` | |
| `items` | `[DraftItem]` | in template order |

`DraftItem`:

- `.heading(String)`, `.help(String)`, `.divider`: layout elements.
- `.readOnly(TemplateField, ReadOnlyReason)`, where the reason is `.hidden`, `.notHere` (avatar, unknown
  type) or `.onTheWeb` (missing offer).
- `.field(TemplateField, FieldDraft)`.

`SectionDraft(section:)` builds it. `changes() -> SectionChanges` and `check() -> [FieldPath: FieldProblem]`
work on it, and so does `hasChanges`.

### FieldDraft (one case per kind of input; each holds its baseline and its typed value)

| Case | Typed value | Types |
|---|---|---|
| `.text(String)` | | text, textarea, url, unlabelled email and phone |
| `.labelled(text: String, labelID: Int?, wording: String)` | | email, phone with labels |
| `.number(String)` | as typed, parsed on send | number |
| `.duration(hours: String, minutes: String)` | | duration |
| `.yesNo(Bool?)` | | boolean |
| `.choice(Int?)` | | select, radio |
| `.choices(ids: [Int], new: [String])` | | multiselect |
| `.address(AddressDraft)` | parts, `country` code, `countryName`, `labelID`, `wording` | address |
| `.date(DateDraft)` | `day: Day?`, `yearUnknown: Bool`, `reminder: ReminderDraft?` | date, recurring date |
| `.relation(LinkedRecord?)` | id, name, kind (for display) | relation |
| `.file(FileDraft)` | `kept: TemplateFile?`, `picked: PickedFile?`, `removed: Bool` | file, image |
| `.rows([RowDraft])` | `RowDraft(id: String?, items: [DraftItem])` | repeater |

`FieldDraft.make(field:) -> DraftItem` picks the case from `type`, `offer` and `input` (research R11), and
`isChanged` compares a draft with its baseline by value.

`ReminderDraft(isOn: Bool, cadence: ReminderRepeat.Cadence, interval: Int, time: String, name: String)`:
`isOn == false` with a baseline that was on means "remove". The defaults are yearly, 1, 09:00, empty name
(as the API's empty object).

`PickedFile(name: String, mimeType: String, data: Data)`: its size is `data.count`.

### SectionChanges (what is sent)

| Property | Type | Body key |
|---|---|---|
| `fields` | `[String: JSONValue]` | `fields` (`.null` empties) |
| `labels` | `[String: Int?]` | `labels` |
| `labelWordings` | `[String: String?]` | `label_wordings` |
| `yearIsUnknown` | `[String: Bool]` | `year_is_unknown` |
| `newChoices` | `[String: [String]]` | `new_choices` |
| `reminders` | `[String: ReminderInput?]` | `reminders` (nil removes) |
| `files` | `[String: PickedFile]` | multipart parts under their bracketed key |

`isEmpty`, `json() -> Data`, `formParts() -> [MultipartPart]` (research R8).

### FieldProblem

`required`, `notANumber`, `outOfRange(min: Double?, max: Double?)`, `durationTooShort`,
`fileTooLarge(max: Int)`, `fileKindRefused`, `tooManyRows(max: Int)`, `tooFewRows(min: Int)`,
`reminderNeedsADate`, `instance(String)`. The screen writes each in words from the String Catalog.

## Screen state

```text
SectionEditUiState
├── draft: SectionDraft
├── staleSince: Date?                 # the pages copy's date, "Not up to date" line
├── problems: [FieldPath: FieldProblem]
├── sectionMessage: SectionMessage?   # .refused(String) | .offline | .other(AuthError)
├── focus: FieldPath?                 # first problem, for AccessibilityFocusState
├── isSaving: Bool
├── isConfirmingDiscard: Bool
├── isGone: Bool                      # 404: "This section no longer exists."
├── countries: Loadable<[Country]>    # asked when the list first opens
└── recordSearch: RecordSearch?       # path, query, results, loading/failed
canSave = draft.hasChanges && !isSaving
```

### Transitions

```text
open(section, staleSince) → draft = SectionDraft(section)
edit event(path, …)        → draft updated; problems[path] = nil
save                        → check ≠ ∅ → problems, focus = first in template order
                            → saving → 200 → onSaved(summary): sheet closes, page reloads pages + reminders
                                      → 422 → problems from keys, sectionMessage for the rest, focus
                                      → 404 → isGone
                                      → network → sectionMessage = .offline (draft kept)
                                      → session ended / cancelled → nothing (the app leaves)
tryAgain                    → save
cancel / swipe down         → hasChanges ? isConfirmingDiscard : close
discard                     → close;  keepEditing → isConfirmingDiscard = false
```

## Validation rules (from the spec and the instance)

- A required field is empty when its text is blank, nothing is picked, its date is unset, its relation
  removed, its file removed with nothing picked, or a repeater has no row.
- A number parses with the person's locale (`Decimal` from the decimal pad) and lies within `min…max`.
- A duration is `hours × 60 + minutes ≥ 1` when either is typed.
- A file is no larger than `maxFileSize` and matches `acceptedMimeTypes` (`image/*` matches every image
  type).
- A repeater has between `rowsMin` and `rowsMax` rows.
- A reminder turned on needs a date.
