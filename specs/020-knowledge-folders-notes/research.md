# Research: Knowledge folders and notes

Decisions taken while planning `specs/020-knowledge-folders-notes`. Each one names what was chosen,
why, and what was set aside.

## R1. What the API offers

- `GET /api/v1/vaults/{vault}/knowledge/folders` answers every folder of the vault, whole (no pages),
  in the vault's order (`position`, then creation). Each folder carries `name`, `position`,
  `note_count`, `list_count`, and the `id` and `title` of its notes and lists, in no promised order.
- `GET /api/v1/vaults/{vault}/knowledge/notes` answers every note of the vault, whole, by title,
  without its text: `title`, `folder {id, name}`, `created_at`, `updated_at`.
- `GET /api/v1/vaults/{vault}/knowledge/notes/{note}` answers one note with `body` (its Markdown
  exactly as written, or null) and `headings`.
- A vault or a note of another account answers 404. Nothing else is needed, and **no Monica change**
  is needed.

**Decision**: the Knowledge screen asks the folders and the notes **at the same time** (`async let`)
and joins them: the folders give the structure, the order, the empty folders and the lists, and the
notes give each note's "Edited :when" (`updated_at ?? created_at`, as the web does). A note the
folders name but the notes list does not (deleted between the two answers) is shown without a date.
A note in the notes list but in no folder of the answer is dropped, since the folders answer is the
structure.

**Alternatives**: the folders alone (no "Edited :when", which the web shows on every row); the notes
alone (no empty folders, no lists, no folder order); reading each note for its date or headings (one
request per note, against the rate limit of sixty a minute).

## R2. One repository for Knowledge

**Decision**: `KnowledgeRepository` (`@MainActor final class`, as `ContactRepository` and
`AccountLogsRepository`), injected with `SessionManager`, `OfflineCopy` and a clock. It exposes:

- `contents(vaultID:) async throws(ApiError) -> KnowledgeContents`, which makes the two calls,
  joins them and writes the copy;
- `note(vaultID:noteID:) async throws(ApiError) -> KnowledgeNote`, which reads one note and keeps its
  text (or deletes its copy on 404);
- `cachedContents(vaultID:) -> Cached<KnowledgeContents>?` and
  `cachedNote(vaultID:noteID:) -> Cached<KnowledgeNote>?`;
- `forget(vaultID:)` when the vault answers 404, as `ContactRepository.forget` does.

**Alternatives**: one repository for folders and one for notes (two consumers of the same two calls,
no gain); putting it in `VaultRepository` (unrelated data in a type that is already long).

## R3. The offline copy: schema V8, one record per folder and per note

**Decision**: a new schema version, `OfflineSchemaV8`, with two models and a lightweight stage from
V7:

- `CachedKnowledgeFolder`: the five sync fields, `vaultID`, `position`, `name`, and `lists` (the
  titles and ids of its lists, as JSON, since lists are not records of the app yet).
- `CachedKnowledgeNote`: the five sync fields (`serverUpdatedAt` is the note's `updated_at`),
  `vaultID`, `folderID`, `title`, `createdAt`, and, once the note was opened, `body` and `bodySyncedAt`.

Folders and notes are **records**, not a JSON part of the screen (unlike the dashboard or the Logs
page): they are what the person will write next (rename a folder, write a note), and Principle VIII
asks that the copy can take offline writing later without being redone. Each answer goes through the
existing `reconcile`: rows with a change waiting are left alone, synced rows the instance no longer
answers are deleted. A note refreshed from the list keeps its `body`, which only `note(...)` replaces.
The list's "Last updated" is a `Freshness` row of kind `knowledge:<vault id>`. Erasure stays the
existing `OfflineCopy.erase()`; nothing new erases anything.

A note's text is kept with no count limit (unlike the 20 email copies of `specs/019-account-logs`):
it is the person's own writing, at most a few hundred kilobytes for a large vault, and it is exactly
what they open again offline.

**Alternatives**: one JSON part per vault (simplest, but would have to be redone for offline
writing); keeping only the list and never the text (a note opened before could not be read offline,
which the spec requires).

## R4. Order within a folder

**Decision**: notes and lists together, ordered by title in the person's language with
`String.compare(_:options: [.caseInsensitive, .diacriticInsensitive, .numeric], locale:)`, as the web's
`LocaleCollation::sortKey` does; equal titles keep notes first, then by id, so the order is stable. A
pure function, `knowledgeDocuments(of:notes:locale:)`, tested on its own. Folders keep the instance's
order.

**Alternatives**: the instance's order of `notes[]` and `lists[]` (not promised, and the web shows
them together by title); notes first then lists (differs from the web).

## R5. Counts and summary

**Decision**: the summary (":count folders, :count notes, :count lists") and each folder's count
(":count notes and lists") are counted from the answer, as the web does, with the String Catalog's
plural variations. A folder with nothing shows no count, as the web, and "Nothing in this folder yet."
under its name. A vault with no folder at all shows "Nothing in Knowledge yet" and the web's
explanation; a vault with folders that are all empty shows its folders (the web shows its empty state
only with no document at all; see R10).

## R6. A note's Markdown, drawn natively

Checked on this Mac with Foundation's parser (`AttributedString(markdown:options:)` with
`interpretedSyntax: .full` and `failurePolicy: .returnPartiallyParsedIfPossible`):

- every run carries its block in `presentationIntent`: headers 1 to 6, paragraphs, ordered and
  unordered list items (nested, with their ordinal), block quotes, code blocks (with their language),
  thematic breaks, tables (header row, rows, cells);
- inline emphasis, strong, code, strikethrough, soft and hard breaks come as
  `inlinePresentationIntent`; links as `link`; images as `imageURL` with their alt text;
- raw HTML stays text: inline tags are runs marked `inlineHTML`, block HTML is a run with no block and
  marked `blockHTML`; nothing is drawn or run;
- task items are not recognised: the item's text starts with `[ ] ` or `[x] ` / `[X] `;
- a 100,000-character note parses in about 0.1 s (release build), too long for the main actor.

**Decision**: a pure, `nonisolated` function `noteBlocks(from markdown: String) -> [NoteBlock]`
groups the runs into blocks the screen draws with `Text`:

```text
NoteBlock: heading(level, text) | paragraph(text) | listItem(depth, marker, text)
         | quote(depth, text) | code(String) | rule | tableRow(cells: [text], isHeader)
marker:    bullet | number(Int) | task(done: Bool)
```

- `text` is an `AttributedString` keeping emphasis, strong, code, strikethrough and links.
- A link is kept only when its scheme is `http` or `https`; any other link keeps its text and loses
  its address (spec FR-006).
- An image becomes its alt text; its address is dropped, so nothing is ever loaded.
- `[ ] ` / `[x] ` at the start of a list item becomes `task(done:)` and is removed from the text.
- Block HTML becomes a `code` block, so it reads as the text it is. Inline HTML stays as text.
- A table becomes one `tableRow` per row, its cells side by side and wrapping (no grid).
- Soft breaks become spaces and hard breaks new lines, as Markdown says.

The note view model runs it off the main actor (an `@concurrent` static function awaited from
`load()`), so a long note never freezes the screen (SC-004). A Markdown that cannot be parsed at all
falls back to one paragraph holding the raw text.

**Alternatives**: `Text(AttributedString(markdown:))` alone (draws inline styles only: every heading,
list and quote would be flattened into one paragraph); Apple's `swift-markdown` package (a new
dependency for what Foundation already parses, refused by Principle I); a `WKWebView` (refused by
Principle V).

## R7. Navigation

- `VaultTab` gains `.knowledge`. `VaultTabBarView` makes the Knowledge tab a real tab, so it also
  works on the tab bars of a contact's page and timeline (through the existing `VaultTabRequest`).
- `VaultRoute` builds the `KnowledgeViewModel` the first time the tab is chosen and keeps it alive,
  as People (research R8 of `specs/007-contacts-list`). `VaultRoute` gets `makeKnowledge` and
  `onOpenNote`; `VaultsRoute` gets `makeKnowledge` and `makeNote` from `RootView`.
- A note is pushed on the vaults' stack: `VaultsDestination.note(NoteDestination(vaultID:noteID:))`,
  with `path.opening(note)` so a row tapped twice opens it once. The note screen shows the system
  navigation bar (back to Knowledge) and the vault's tab bar with Knowledge selected, as the
  timeline does; a tab chosen there goes back to the vault (`backToVault()`) on that tab.
- A note that answers 404 says so, and **Go back** pops it; the Knowledge screen reloads when shown
  again, so the note disappears from its list.

## R8. Rows and accessibility

- The screen has a `List` (inset grouped), as People: a header (title "Knowledge", the summary), then
  one `Section` per folder, its header the folder's name with the header trait and its count.
- A note row is a button: a decorative `doc.text` symbol, the title (wrapping), then "Note · Edited 2
  days ago" in secondary text; read as one element: "Dundies speech, Note, Edited 2 days ago", the
  exact date in its hint-free label through `relativeTime`'s accessibility form, as on the logs.
- A list row is not a button: a decorative `list.bullet` symbol, the title and "List · Not in the app
  yet" in secondary text with reduced opacity; read as one element ending with "Not in the app yet",
  the `.isStaticText` trait and no button trait. Never told by dimming alone.
- The note screen: the title has the header trait; each `heading` block has the header trait and
  `accessibilityHeading` at its level (1 to 6), so the rotor moves between headings (SC-005); a task
  item reads "Done" or "Not done" before its text, with a `checkmark.square` / `square` symbol that is
  decorative; code blocks scroll horizontally only below accessibility sizes, and wrap at them; text
  is selectable (`.textSelection(.enabled)`); links open in the browser through the environment's
  `openURL`.
- Errors, "not up to date" changes and a note that no longer exists are announced as on the other
  screens.

## R9. View models

- `KnowledgeViewModel(id:vaults:knowledge:)`: `state.vault`, `state.vaults` for the top bar (from the
  vault copy, as People), `state.contents: KnowledgeState` (`loading`, `loaded(KnowledgeContents,
  staleSince:)`, `failed(AuthError)`, `notFound`). Events: `load()`, `refresh()`, `tryAgain()`.
- `NoteViewModel(vaultID:noteID:title:knowledge:)`: `state.note: NoteState` (`loading`,
  `loaded(KnowledgeNote, blocks: [NoteBlock], staleSince:)`, `failed(AuthError)`, `notFound`). The
  title of the row tapped shows at once while the note loads, when its text is not kept. Events: `load()`,
  `refresh()`, `tryAgain()`.
- Both show the copy at once, then the answer; on a failure with a copy shown they set `staleSince`
  rather than an error (offline-copy contract, "What a feature does", 3).

## R10. Wording

Every web text is reused with its French translation from `lang/fr_FR.json`: "Knowledge"
("Connaissances"), "Note", "List" ("Liste"), "Edited :when" ("Modifié :when"), ":count note or
list|:count notes and lists", ":count folder|:count folders", ":count note|:count notes",
":count list|:count lists", ":folders, :notes, :lists", "Nothing in this folder yet.", "Nothing in
Knowledge yet" and its explanation. Three texts are the app's own (the web has no equivalent): "This
note is empty." ("Cette note est vide."), "Not in the app yet" ("Pas encore dans l'app") for lists,
and "This note no longer exists." ("Cette note n'existe plus."). The empty state is shown only when the
vault has no folder: a vault whose folders hold nothing shows its folders, each "Nothing in this
folder yet.", which says more than the web's empty page.

## R11. The fake instance

`Monica/Debug/FakeMonica+Knowledge.swift` answers the three routes from `Settings.knowledge`: by
default three folders ("Home", "Travel", "Health") in that order, one empty; notes whose texts cover
every block of R6 (headings 1 to 3, emphasis, nested lists, tasks done and not done, a quote, code, a
table, a rule, raw HTML, an image, an `http` and a `javascript:` link), an empty note, a 50,000-character
note, and two lists. Cases: a vault with no folder, a note deleted (404 on show), and failures (500,
offline) through the existing switches.
