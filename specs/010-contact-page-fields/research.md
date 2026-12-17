# Research: Every field type on a contact's template pages

Decisions taken while planning. Each builds on `specs/009-contact-view/research.md` (R3: draw what the
instance says; R5: links; R6: the offline copy).

## R1: What the pages answer gives since monicahq/monica#8129

**Decision**: read the new keys of `GET /vaults/{v}/contacts/{c}/pages` and keep each on
`TemplateField`, still decoded leniently (every new key optional, so an instance older than #8129
still reads and falls back to spec 009's text, FR-012):

| Key | Kept as | Used for |
|---|---|---|
| `stores_value` | `storesValue: Bool?` (nil = true) | divider, heading, help are `false` |
| `help_text` | `helpText: String?` | the words of a help element (a value field's own help is not shown when reading, as on the web) |
| `choices` | `choices: [String]?` | multiselect pills |
| `address_lines` | `addressLines: [String]?` | address lines, and the Maps query |
| `reminder` | `reminder: String?` | the bell, and what VoiceOver reads |
| `record` | `record: RelatedRecord?` | relation row |
| `file.mime_type`, `file.size`, `file.content` | `file: TemplateFile?` | file tile, image thumbnail, download |

The field `type` stays a raw string (009 R3): a type added later still shows its label and `value`.

**Rationale**: the server writes every value and every reminder phrase; the app only chooses how to
lay out what it receives. No text is parsed.

**Alternatives considered**: a Swift enum of the 22 types decoded from `type`: rejected again (009 R3);
the display choice below is a pure function of the raw type, with a default for unknown ones.

## R2: The value's own label (phone, email, address): one more Monica addition first

**Decision**: before User Story 2's labels are built, Monica's `ContactPagesResource` gains, for a
phone, an email and an address (top level and in rows), two keys (names final in the Monica pull
request; [contracts/monica-api.md](contracts/monica-api.md) is updated to match):

- `value_label`: the words of the value's own label, as the web shows them in brackets
  (`label_wording`, else the label list item's label, in the person's language); null when none;
- `unlabelled_value`: `value` without the label: the grouped phone number, the email, the address on
  one line; null when the field holds nothing.

The app uses them when present: row label = `value_label` in lower case (the person's locale), value =
`unlabelled_value`. When absent (no label, or an instance without the addition), the row label is the
field's label and the value is `value`, as spec 009 shows it. The link still uses `input.value` (009
R5).

**Rationale**: the user chose this (plan session 2026-12-04). After #8129 the answer gives `label_id`
(an id of a value list) and `label_wording` (null unless typed by hand), and `value` appends the label
("+1 212 555 0198 (Mobile)"). Taking the label out of the text would be parsing (FR-012); resolving
`label_id` through `/value-lists` would add a request and show the phone ungrouped. Constitution: the
API is extended first.

**Alternatives considered**: `GET /value-lists` joined at fetch time as 009 joins relationship types
(rejected by the user); leaving the text as today (rejected: FR-006).

## R3: Layout elements: a section becomes blocks

**Decision**: a pure function `TemplateSection.blocks` turns a section's fields, in order, into
`[SectionBlock]`:

- `card(title: String?, fields: [TemplateField])`: the first card is titled with the section's title;
- a **heading** closes the current card and opens a new one titled with the heading's label;
- a **divider** closes the current card and adds `divider`;
- a **help** closes the current card and adds `help(text)` (its `help_text`, else its label);
- an untitled card with no field is dropped; a titled card with no field keeps its title only
  (a heading followed by nothing);
- a section with no element at all is left out (spec, Story 7).

So a help placed after the fields shows under their card, as in the design; one placed first shows
under the title, above the card. A divider is drawn across the page, hidden from VoiceOver.

**Rationale**: "where the template places them" (FR-009), with one rule, testable without a view.

**Alternatives considered**: always moving a help under the section's last card: loses its place when
an author puts it first or between fields.

## R4: How each type is drawn: `TemplateField.display`

**Decision**: a pure function maps a field to one `FieldDisplay` case (the view only switches on it):

| Type(s) | Display | Notes |
|---|---|---|
| any, `isHidden` | `hidden` | 009's eye-slash mark, at every level |
| any value type with nothing | `notRecorded` | "Not recorded", secondary tone (clarification) |
| text, number, select, radio, duration, boolean, textarea, unknown | `text(value)` | as written, all lines |
| date, recurring_date | `text(value, reminder:)` | orange bell + reminder phrase when `reminder` |
| multiselect | `choices([String])` | `choices`, else `text(value)` |
| phone, email, url | `link(text, url, action)` | url without scheme opens as `https` (edge case) |
| address | `address(lines, url)` | `address_lines`, else `value` split on new lines; Maps URL |
| relation | `relation(RelatedRecord, opens: contactID?)` | opens when `type == contact` and not partial |
| file | `file(TemplateFile)` | |
| image | `image(TemplateFile)` | |
| avatar | `avatar(TemplateFile)` | small round picture, not tappable (spec Assumption) |
| repeater | `rows([FieldRow])` | |
| divider, heading, help | not displayed as fields (R3) | |

When a type's detail is missing (older instance), the case falls back to `text(value)`.

**Rationale**: every decision (what is a link, what opens, which fallback) is in one pure, tested
function (Principle IV); the view stays a switch.

## R5: Relations open a contact of the vault

**Decision**: a relation's contact opens their page with the page's existing `onOpenContact`, pushed
on the vault's stack, when `record.type == "contact"` and `is_partial == false`. Monica refuses a
relation to a contact of another vault (`SetFieldValue`: same `vault_id`), so "of this vault" is
always true and needs no key. An entity or a partial contact shows without chevron and is not a
button. The face is `FaceView` with the record's initials and colour (no picture in the answer). An
entity shows a rounded square with SF Symbol `building.2` and `entity_type` as its line; a contact's
line is "Contact".

**Alternatives considered**: opening entities: no entity screen yet.

## R6: Images: thumbnails in memory, a full-screen gallery

> Superseded in part by `specs/025-offline-photos`: the images are now also kept in the offline copy (the latest 30).

**Decision**: each image field holds one file (Monica: `holdsAFile`, one `value_file_id`). The field
shows one square thumbnail (a third of the card's width, rounded 14 pt, as the design's grid cell);
consecutive image fields of a card share one row of three. Thumbnails and the full image are the same
bytes, fetched from `file.content` through `AvatarRepository` (memory only, one hour, 200 at most,
forgotten with the session; never on disk), keyed by the `content` URL in `state.avatars`, which the
page already uses for faces. Tapping opens a full-screen gallery of **every image of the page in
order** (rows included): image, the field's label as caption, "1 of 3", a close button, paging by
swipe, and swipe down to close (an `accessibilityAction(.escape)` and the button are the
alternatives). An image that cannot be fetched shows a neutral tile with a photo symbol, still a
button; in the gallery it says "Not available offline" offline or offers Try again.

**Rationale**: the design's grid of three is several images; Monica's model gives one per field; a
row of image fields gives the same look. Reusing `AvatarRepository` adds no storage and no erasure
path: images are never kept on disk, which meets FR-016 with no new protection work.

**Alternatives considered**: a thumbnail endpoint: not in the API, not needed at this size; keeping
images in the offline copy: more storage, encryption and erasure work for a P3 story.

## R7: Files: download to the copy's folder, preview with Quick Look

**Decision**: a new `ContactFileRepository.download(_ file:) async throws(ApiError) -> URL` asks
`file.content` through a new `SessionManager.authorizedFile(at:)` (the `authorizedImage` rules: only
an address under the instance, renew and retry on 401; any content type), and writes the bytes to
`OfflineCopy.downloads` (a `Downloads` folder inside the copy's folder: protected at rest, excluded
from backup, erased with the copy at every session end, Principle VIII guarantee 6) under the file's
name. The view model holds `state.preview: FilePreview?` (`loading(name)`, `ready(URL)`,
`failed(name, AuthError)`); the screen shows `ready` with SwiftUI's `.quickLookPreview`. Closing the
preview removes the file. A 404 (file gone, or the `file-upload` flag off) says the file is not
available.

The tile: extension from the file name (upper case, at most 4 letters, else a doc symbol); the kind
line "PDF · 240 KB": kind from `mime_type` (PDF, Word, Excel, PowerPoint, Image, Text, Archive, else
the extension, else "File"; words in the catalog), size with Foundation's `ByteCountFormatStyle` in the
person's locale. The tile's letters take an existing colour by kind (Action for
documents, Ink otherwise), each 4.5:1 on the tile in light and dark: no new colour.

**Rationale**: Quick Look is the iPhone's own preview (FR-010), needs a file URL, and supports every
common kind. Putting the file in the copy's folder reuses its protection and its single erasure.

**Alternatives considered**: a temporary folder (`tmp/`): its protection and erasure would be a second
mechanism; `ShareLink`/opening in another app: not a preview.

## R8: Repeaters as boxes

**Decision**: each row is a light grey rounded box (`GroupedPage` fill, radius 18): title = the
display text of the row's first filled sub-field that shows as text, link or choices; the other
sub-fields in a two-column grid, label above value, each drawn by `display` (a relation, a file or a
nested image takes the whole width). At accessibility text sizes the grid becomes one column
(`dynamicTypeSize.isAccessibilitySize`). A row with nothing filled has no title and lists each
sub-field as "Not recorded". VoiceOver: one container per row, title first.

## R9: Offline: no schema change

**Decision**: the `pages` part stays one `CachedContactPart` JSON record (009 R6). The new
`TemplateField` properties are optionals, so a copy written by the 009 app decodes (synthesised
`Codable` uses `decodeIfPresent` for optionals) and is shown with the fallback text until the instance
answers. No `OfflineSchemaV6`. Files and images are never in the record (R6, R7).

## R10: Wording

Reused from the web (`lang/en.json`, `lang/fr_FR.json`): "Not recorded", "Yes"/"No" (written by the
instance), "Contact", "Try again". App-written new keys: file kinds, "%1$@ · %2$@" (kind · size),
"%1$lld of %2$lld", "Close", "Not available offline", "This file is not available", link hints
("Calls", "Writes an email", "Opens the website", "Gets directions"), "Opens the photo", "Add
Details" (inactive). English and French, every key in both (Principle VI).
