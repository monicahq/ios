# Contract: the Knowledge screens

## Tab bar

The **Knowledge** tab (`book`) is a real tab on the vault, on a contact's page and on a contact's
timeline. On a pushed note, the tab bar shows with Knowledge selected; a tab chosen there goes back
to the vault on that tab.

## Knowledge screen (a vault tab, top to bottom)

1. **Top bar**: the vault's floating `VaultTopBarView` (account button, vault menu), as People, with
   no trailing button.
2. `StaleNoticeView` when the screen shows the copy.
3. **Header**: "Knowledge" (large title, header trait) and the summary ":count folders, :count notes,
   :count lists" (secondary).
4. One **section per folder**, in the vault's order:
   - header: a decorative `folder` symbol, the name (header trait, wrapping) and the count
     ":count notes and lists" (secondary), read as "Office, 3 notes and lists";
   - a **note row** (button, 44 pt minimum, chevron): decorative `doc.text`, the title (body,
     wrapping), "Note · Edited 2 days ago" (secondary). VoiceOver: "Dundies speech, Note, Edited
     2 days ago" plus the exact date (`exactMoment`), button trait;
   - a **list row** (not a button): decorative `list.bullet`, the title, "List · Not in the app yet"
     (secondary), shown at reduced opacity with contrast still at 4.5:1. VoiceOver: "Paper clients,
     List, Not in the app yet", static text;
   - an empty folder: "Nothing in this folder yet." (secondary).
5. **No folder at all**: a decorative `book` symbol, "Nothing in Knowledge yet" (header trait) and
   the web's explanation.
6. Pull to refresh on the whole list.
7. Loading: a `ProgressView` labelled "Loading…". Failure without a copy: the message and **Try
   again**. Vault not found: as People.

## Note screen (pushed)

1. **Navigation bar**: system back button ("Knowledge"), inline title: the note's title.
2. `StaleNoticeView` when the screen shows the copy.
3. **Header**: the title (title font, header trait, wrapping, selectable), then "Note · Office ·
   Edited 2 days ago" (secondary), read with the exact date.
4. **Text**, block by block (`NoteBlock`), in a `ScrollView` + `LazyVStack`, every `Text` selectable:
   - `heading`: `.title2` / `.title3` / `.headline` for levels 1 / 2 / 3+, header trait and
     `accessibilityHeading` at its level;
   - `paragraph`: body;
   - `listItem`: indented by depth; a bullet, "1.", or a decorative `checkmark.square` / `square`;
     a task reads "Done, …" / "Not done, …"; not tappable;
   - `quote`: a leading bar (decorative) and secondary text, indented by depth;
   - `code`: monospaced on a card background, scrolling sideways below accessibility sizes, wrapping
     at them;
   - `rule`: a `Divider` hidden from VoiceOver;
   - `tableRow`: the cells side by side (wrapping into a column at accessibility sizes), header row
     in bold.
   - Links: underlined in the accent colour, opened by the system browser through `openURL`.
5. **Empty note**: "This note is empty." (secondary).
6. Loading: the title (from the contents copy when known) and a `ProgressView`. Failure without a
   copy: the message and **Try again**. Note gone: "This note no longer exists." and **Go back**.
7. Pull to refresh.

## States (each from a view model test)

| Screen | State |
|---|---|
| Knowledge | loading; loaded; loaded with an empty folder; loaded with lists; no folder; copy with "Not up to date"; failed; vault not found |
| Note | loading (with and without a title); loaded with every block; empty note; copy with "Not up to date"; failed; no longer exists |

## Accessibility

- Headings: "Knowledge", each folder, the note title, each Markdown heading at its level.
- Rows read as one element with their full content; the list rows say "Not in the app yet" in words.
- Task state in words, never by the symbol alone.
- Announcements: failures, "not up to date" appearing and going, the note no longer existing.
- 44 × 44 pt targets; largest Dynamic Type size (everything wraps, code wraps); light and dark
  contrast; Reduce Motion (no animation of our own); Escape leads back from the note.

## Previews (light and dark)

`KnowledgeScreen+Previews.swift`: each Knowledge state, and each note state, including a note with
every block and the largest accessibility text size.
