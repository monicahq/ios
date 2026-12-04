# Contract: a template page of the contact

Replaces "A template page" of [../009-contact-view/contracts/ui.md](../../009-contact-view/contracts/ui.md);
the rest of the contact page (header, tabs, Overview, Relationships, states) is unchanged. Design:
frame "iOS · Contact tab (read)" of `project/Contact tab.dc.html`; its purple type tags are not drawn
(FR-019).

## Layout

On the grouped background (`GroupedPage`), under the pill tabs, in the template's order, each section
as its blocks (research R3):

```text
Identity                                   ← card title: .title2 bold, header trait
┌──────────────────────────────────────┐   ← ContactCard (white, radius as 009)
│ nickname-label (footnote, GroupedMuted) │
│ Chan Chan Man (body, Ink)             │
│──────────────────────────────── inset │   ← hairline, 16 pt inset
│ Birthday                              │
│ 08/04/1968 🔔 (bell: orange, 15 pt)    │
└──────────────────────────────────────┘
Tap a number to call…                      ← help: footnote, GroupedMuted, 16 pt side padding
──────────────────────────────────────────   ← divider: HairlineStrong, 1 pt, hidden from VoiceOver
```

Per display (research R4), under the row label:

| Display | Drawing |
|---|---|
| `text` | body, all lines, no truncation; bell `bell.fill` in an orange that meets 3:1 after it when `reminder` |
| `notRecorded` | "Not recorded", GroupedMuted |
| `hidden` | 009's eye-slash "Hidden" |
| `choices` | wrapping pills (`Layout` flow): 30 pt high, 12 pt side padding, fill `quaternarySystemFill`, subheadline |
| `link` | body in `Action`, a `Link` (or button through `openURL`), whole row the target |
| `address` | lines in `Action`, one under the other, tappable to Maps |
| `relation` | 36 pt face (`FaceView`, initials on colour) or 36 pt rounded square with `building.2`, name (body), line "Contact" or the entity type (subheadline, GroupedMuted), chevron when it opens; min 44 pt |
| `file` | tile 36×44 (radius 7, fill `GroupedPage`, extension 9 pt bold in its colour), name (body, wraps), "PDF · 240 KB" (subheadline, GroupedMuted), chevron; min 48 pt |
| `image` | square thumbnail, radius 14, a third of the card's content width; consecutive image fields share one row of three |
| `avatar` | 44 pt round picture, not a button |
| `rows` | boxes: fill `GroupedPage`, radius 18, 12/14 padding; title (headline); sub-fields in 2 columns (1 at accessibility sizes), label (footnote) above value (subheadline) |

Row label: `rowLabel` (the value's own label in lower case, else the field's label).

**Empty page** (no section shows a block): 009's empty state, with the file icon in a 64 pt white
rounded square, "Nothing in {page} yet", the web's line, and an inactive "Add Details" button.

## Overlays

- **Gallery** (`state.gallery`): `fullScreenCover`, black; top bar with a 44 pt round close button
  ("Close"), caption (headline, white) and "2 of 3" (footnote); the image fit to width, pages swiped
  with a paging `TabView`; swipe down closes (not animated with Reduce Motion). Image not loaded:
  photo symbol and "Not available offline" or "Try again".
- **File preview** (`state.preview`): `.loading` shows a progress overlay on the tile ("Opening
  {name}"); `.ready(url)` opens Quick Look (`quickLookPreview`); `.failed` shows 009's inline notice
  ("This file is not available" / "Not available offline") with Try again.

## Accessibility

- Card title and heading: header trait. Help: plain text. Divider: hidden.
- Each simple row: one element, "label, value"; the bell adds ", " + the reminder phrase.
- Multiselect: one element, "Interests, Jokes, Foosball, …".
- Link: one element, link trait, label "mobile, +1 212 555 0198", hint "Calls" / "Writes an email" /
  "Opens the website" / "Gets directions".
- Relation: one element, "Partner, Monica Geller, Contact", button trait and hint "Opens their page"
  only when it opens.
- File: button, "Lease, apartment-20-lease.pdf, PDF, 240 KB", hint "Opens the file".
- Image: button, label = caption, hint "Opens the photo". Gallery: modal, close button first in order,
  escape gesture closes, "2 of 3" read with the caption.
- Repeater: label as header of its group, each box a container read title first.
- 44 pt targets; nothing by colour alone (links also have the link trait and hint, the bell is
  spoken); text wraps at every size; contrast 4.5:1 for text, 3:1 for the bell and tile glyphs, in
  light, dark and Increase Contrast.

## Previews (`ContactScreen+Previews.swift` / `TemplatePageView+Previews.swift`)

A page holding every type (the design's Chandler data), the empty page, hidden fields, a page from an
older copy (fallback text), the gallery, a failed file; light, dark, French, accessibility size.
