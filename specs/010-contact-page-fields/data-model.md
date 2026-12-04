# Data Model: Every field type on a contact's template pages

Changes to spec 009's types only ([../009-contact-view/data-model.md](../009-contact-view/data-model.md)).
The API's shapes are in [contracts/monica-api.md](contracts/monica-api.md). Every type is a value type,
`Hashable`, `Codable` (kept in the copy as JSON) and `Sendable`, unless said.

## TemplateField (`Data/ContactPage/ContactPage.swift`), extended

| Field | Type | From | Notes |
|---|---|---|---|
| id, label, type, isHidden, value, rawValue, rows | unchanged | 009 | `rawValue` = `input.value` (phone, email, url) |
| storesValue | Bool? | `stores_value` | nil (older copy or instance) = true |
| helpText | String? | `help_text` | read for a help element only |
| choices | [String]? | `choices` | multiselect |
| addressLines | [String]? | `address_lines` | address |
| reminder | String? | `reminder` | date, recurring date (top level only) |
| record | RelatedRecord? | `record` | relation |
| valueLabel | String? | `value_label` (R2, pending Monica) | phone, email, address |
| unlabelledValue | String? | `unlabelled_value` (R2, pending Monica) | phone, email, address |
| file | TemplateFile? | `file` | replaces 009's `fileName` (name kept inside) |

Every detail is nil when `isHidden` (the decoder clears them, as 009 clears `value`).

`fileName` is replaced by `file`: a copy written by the 009 app holds `fileName`; decoding it into the
new type leaves `file` nil, so a file field of an old copy shows its `value` (the file's name, written
by the instance) until the instance answers. No migration (research R9).

### RelatedRecord

| Field | Type | From |
|---|---|---|
| kind | `RecordKind` (`contact` \| `entity` \| `other(String)`) | `record.type` |
| id | String | `record.id` |
| name | String | `record.name` |
| initials, colour | String?, String? | `record.initials`, `record.avatar_colour` (contact) |
| isPartial | Bool | `record.is_partial ?? false` |
| entityType | String? | `record.entity_type` (entity) |

### TemplateFile

| Field | Type | From |
|---|---|---|
| id | String | `file.id` |
| name | String | `file.name` |
| mimeType | String? | `file.mime_type` |
| size | Int? | `file.size` (bytes) |
| content | URL? | `file.content` (nil on an older instance: nothing opens) |

Derived (pure, unit tested): `fileExtension` (upper case, at most 4 letters, from `name`), `kind:
FileKind` (`pdf | word | excel | powerpoint | image | text | archive | other(String?)`, from
`mimeType`, else the extension).

## Derived for drawing (`Data/ContactPage/ContactPages+Derived.swift`, pure, unit tested)

### SectionBlock (research R3)

```text
enum SectionBlock: Hashable
  case card(id: String, title: String?, fields: [TemplateField])   id: the first element's id (stable for ForEach)
  case help(id: String, text: String)
  case divider(id: String)

TemplateSection.blocks: [SectionBlock]       empty when the section holds no element
```

### FieldDisplay (research R4)

```text
enum FieldDisplay: Equatable
  case hidden
  case notRecorded
  case text(String, reminder: String?)
  case choices([String])
  case link(String, URL, LinkAction)          LinkAction: call | mail | web | directions
  case address([String], URL?)                URL: Apple Maps directions to the lines joined
  case relation(RelatedRecord, opensContactID: String?)
  case file(TemplateFile)
  case image(TemplateFile)
  case avatar(TemplateFile)
  case rows([FieldRow])
  case layout                                 divider, heading, help: drawn by SectionBlock, never as a field

TemplateField.display: FieldDisplay
TemplateField.rowLabel(locale:) -> String     valueLabel lower-cased in the locale, else label
TemplateField.isFilled                        009's rule + choices, addressLines, record, file; false for layout
```

009's `TemplateField.Shown` and `link` are folded into `display` (the 009 tests move with them).
`webLink` accepts a value without scheme as `https`. `TemplatePage.count` counts filled fields that
store a value (layout elements never count).

### FieldRow title (research R8)

```text
FieldRow.title: String?               display text of the first filled sub-field shown as text, link or choices
FieldRow.otherFields: [TemplateField] the sub-fields without the title's one, layout elements left out
```

### Page images (research R6)

```text
TemplatePage.images: [PageImage]      every image field of the page in order, rows included, not hidden, with content
PageImage: id (field id + row id), caption (the field's label), address (content URL)
```

## Screen state (`ContactPage/ContactUiState.swift`), extended

```text
ContactUiState
├── … (009 unchanged)
├── avatars: [URL: Data]              faces AND images, keyed by address (AvatarRepository)
├── gallery: Gallery?                 open full-screen images
│     images: [PageImage], index: Int
└── preview: FilePreview?
      loading(name: String)
      ready(URL)                       a file in OfflineCopy.downloads, shown with Quick Look
      failed(name: String, FilePreviewError)   unavailable (404) | offline | other(AuthError)
```

Derived: `imageAddresses` (of the selected page, those not loaded yet), merged with `faceAddresses`
for `loadAvatars()`; `Gallery.counter` ("2 of 3" arguments).

## Events (`ContactPage/ContactViewModel.swift`), added

| Event | Effect |
|---|---|
| `loadAvatars()` (existing) | also loads `imageAddresses` of the selected page |
| `openImage(at: address)` | `gallery = Gallery(images: page.images, index: the address's index)` |
| `showImage(index)` | `gallery.index = index` (paging) |
| `closeGallery()` | `gallery = nil` |
| `openFile(TemplateFile)` | `preview = .loading`, then `.ready(url)` or `.failed` |
| `closePreview()` | removes the downloaded file, `preview = nil` |
| `openContact(id)` | existing `onOpenContact` (route), no state |

A session end during a download: `.cancelled`/`.sessionEnded` leave `preview` nil (the app goes to
welcome; the folder is erased with the copy).

## ContactFileRepository (`Data/ContactPage/ContactFileRepository.swift`, `@MainActor final class`)

```text
init(sessionManager: SessionManager, offlineCopy: OfflineCopy)
func download(_ file: TemplateFile) async throws(ApiError) -> URL    writes to offlineCopy.downloads/<uuid>/<name>
func remove(_ url: URL)                                              removes the file and its folder
```

`ApiError.notFound` for a 404, `.failed(AuthError)` otherwise; no content address, or no copy open
(protected data unavailable): `.failed(.unexpectedAnswer)`.

## OfflineCopy (`Data/Offline/OfflineCopy.swift`), extended

```text
var downloads: URL?      <copy folder>/Downloads, created on demand while the copy is open; nil otherwise
```

Erased with the whole folder (guarantee 6). Documented in `specs/004-offline-reading/contracts/offline-copy.md`.

## SessionManager (`Auth/SessionManager.swift`), extended

```text
func authorizedFile(at address: URL) async throws(AuthError) -> MonicaClient.Response    accept "*/*"
```

Same rules as `authorizedImage` (which becomes a call to it with `accept: "image/*"`).
