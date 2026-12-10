# Data model: Knowledge folders and notes

Types live in `Monica/Data/Knowledge/` unless said otherwise. All are value types, `Equatable` and
`Sendable`, except the SwiftData models.

## KnowledgeFolder

| Field | Type | From the API | Notes |
|---|---|---|---|
| `id` | `String` | `id` | uuid |
| `name` | `String` | `attributes.name` | shown as received |
| `position` | `Int` | `attributes.position` | folders are shown in the answer's order |
| `notes` | `[KnowledgeEntry]` | `attributes.notes[]` | `id`, `title` |
| `lists` | `[KnowledgeEntry]` | `attributes.lists[]` | `id`, `title` |

`KnowledgeEntry { id: String, title: String }` is `Codable` (kept as JSON for lists, R3).

## KnowledgeNoteSummary (a row of the notes list)

| Field | Type | From the API |
|---|---|---|
| `id` | `String` | `id` |
| `title` | `String` | `attributes.title` |
| `folderID` | `String` | `attributes.folder.id` |
| `createdAt` | `Date` | `attributes.created_at` (seconds) |
| `updatedAt` | `Date?` | `attributes.updated_at` (seconds, or null) |

`editedAt` = `updatedAt ?? createdAt`, as the web.

## KnowledgeNote (one note, read)

`KnowledgeNoteSummary`'s fields, plus:

| Field | Type | From the API | Notes |
|---|---|---|---|
| `folderName` | `String` | `attributes.folder.name` | |
| `body` | `String?` | `attributes.body` | Markdown as written; nil or blank = empty note |

`headings` is not decoded: the note screen finds them in the Markdown it draws (R6).

## KnowledgeContents (what the Knowledge screen shows)

```text
KnowledgeContents { folders: [FolderContents] }
FolderContents    { id, name, documents: [KnowledgeDocument] }
KnowledgeDocument = note(id, title, editedAt: Date?) | list(id, title)
```

- Built by the pure `knowledgeContents(folders:notes:locale:)` (R1, R4): folders in the answer's
  order; in each, its notes (with `editedAt` from the notes list, nil when missing) and its lists,
  together ordered by title in the person's language, notes first on equal titles, then by id.
- Derived, for the screen (pure, tested): `summary` counts (folders, notes, lists), each folder's
  `count` (notes + lists, nil when 0), `isEmpty` (no folder at all).

## NoteBlock (a note's Markdown, drawn)

```text
NoteBlock  = heading(level: Int, text: AttributedString)
           | paragraph(AttributedString)
           | listItem(depth: Int, marker: ListMarker, text: AttributedString)
           | quote(depth: Int, text: AttributedString)
           | code(String)
           | rule
           | tableRow(cells: [AttributedString], isHeader: Bool)
ListMarker = bullet | number(Int) | task(done: Bool)
```

Built by the pure `noteBlocks(from:)` (R6). Each block is `Identifiable` by its index, for `ForEach`.
Rules: links kept only for `http`/`https`; image addresses dropped, alt text kept; `[ ] `/`[x] `
prefix → `task`; block HTML → `code`; soft break → space; hard break → new line; unparseable → one
`paragraph` of the raw text; an empty or blank body → `[]` (the screen says "This note is empty.").

## Offline copy: schema V8 (`Monica/Data/Offline/OfflineSchemaV8.swift`)

Models of V7 unchanged, plus a lightweight stage V7 → V8. `OfflineSchema = OfflineSchemaV8`.

### CachedKnowledgeFolder

| Field | Type | Notes |
|---|---|---|
| `localID` | `UUID` | unique |
| `serverID` | `String?` | folder id |
| `syncState` | `SyncState` | `.synced` |
| `serverUpdatedAt` | `Date?` | folder `updated_at` |
| `syncedAt` | `Date` | when last answered |
| `vaultID` | `String` | |
| `position` | `Int` | index in the last answer |
| `name` | `String` | |
| `lists` | `Data` | `[KnowledgeEntry]` as JSON (lists are not records yet) |

### CachedKnowledgeNote

| Field | Type | Notes |
|---|---|---|
| `localID` | `UUID` | unique |
| `serverID` | `String?` | note id |
| `syncState` | `SyncState` | `.synced` |
| `serverUpdatedAt` | `Date?` | note `updated_at` |
| `syncedAt` | `Date` | when last answered in the list or on its own |
| `vaultID` | `String` | |
| `folderID` | `String` | |
| `title` | `String` | |
| `createdAt` | `Date` | |
| `folderName` | `String?` | set when the note was read on its own |
| `body` | `String?` | set when the note was read on its own; kept by list refreshes |
| `bodySyncedAt` | `Date?` | the note screen's "Last updated"; nil = text never read |

Rules (offline-copy contract):

- `contents(vaultID:)` reconciles the vault's folders and notes with the answer (`reconcile`),
  refreshes the `Freshness` row `knowledge:<vaultID>`, and saves. Rows with a change waiting are left
  alone. A note row refreshed from the list keeps `body`, `bodySyncedAt` and `folderName`.
- `note(...)` writes the note row (inserting it if missing) with its text and `bodySyncedAt`; on 404 it
  deletes the row.
- `cachedContents(vaultID:)` is nil without the `Freshness` row; it rebuilds `KnowledgeContents` from
  the rows with the same pure function, the folders' `lists` and the notes' `serverUpdatedAt ??
  createdAt`.
- `cachedNote(...)` is nil when `bodySyncedAt` is nil.
- `forget(vaultID:)` deletes the vault's rows and its `Freshness` row (vault answered 404).
- Erasure: only `OfflineCopy.erase()`, unchanged.

## UI states (`Monica/Knowledge/KnowledgeUiState.swift`)

### KnowledgeUiState

```text
vault: VaultState            // for the top bar, as People
vaults: [Vault]              // the vault menu
contents: KnowledgeState     // loading | loaded(KnowledgeContents, staleSince: Date?)
                             // | failed(AuthError) | notFound
```

### NoteUiState

```text
title: String?               // the row's title, shown while the note loads
note: NoteState              // loading | loaded(KnowledgeNote, blocks: [NoteBlock], staleSince: Date?)
                             // | failed(AuthError) | notFound
```

## Transitions

### KnowledgeViewModel

| From | Event / answer | To |
|---|---|---|
| any | `load()` with a copy | `loaded(copy, staleSince: nil)` then the answer |
| any | `load()` without a copy | `loading` then the answer |
| loading / loaded | answer | `loaded(contents, nil)` |
| loaded (copy) | failure (not 404) | `loaded(copy, staleSince: copy.updatedAt)` |
| loading | failure (not 404) | `failed(error)` |
| any | 404 (vault) | `notFound`, `state.vault = .notFound`, copy forgotten |
| any | session ended / expired / cancelled | unchanged (the app signs out) |
| loaded | `refresh()` | the answer, or `staleSince` set on failure |
| failed | `tryAgain()` | as `load()` |

### NoteViewModel

| From | Event / answer | To |
|---|---|---|
| any | `load()` with a kept text | `loaded(copy, blocks, nil)` then the answer |
| any | `load()` without | `loading` (the row's title) then the answer |
| loading / loaded | answer | `loaded(note, blocks, nil)`; blocks built off the main actor |
| loaded (copy) | failure (not 404) | `loaded(copy, blocks, staleSince: bodySyncedAt)` |
| loading | failure (not 404) | `failed(error)` |
| any | 404 | `notFound` (copy deleted by the repository) |
| loaded | `refresh()` | the answer, or `staleSince` set on failure |
| failed | `tryAgain()` | as `load()` |
