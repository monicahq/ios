# UI Contract: Edit a section

## The pencil on a template page tab (`TemplatePageView`)

```text
Basic information                               (✎)      ← title (header trait) + pencil button 44×44
┌──────────────────────────────────────────────────┐
│ Nickname                                         │
│ Chan Chan Man                                    │
└──────────────────────────────────────────────────┘
```

- `Image(systemName: "pencil")` in the action colour, in a 44 by 44 pt frame on the title's trailing side,
  vertically centred on the title's first line. At accessibility sizes the title wraps and the pencil stays
  on the trailing side.
- VoiceOver: a button read "Edit Basic information" (`section_edit_label`: "Edit :section"). Voice Control
  says "Edit". The title keeps its header trait.
- No pencil on a section with nothing editable (research R12). The pencil replaces nothing else; "Add
  Details" on an empty page stays inactive.

## The sheet (`SectionEditScreen`)

```text
┌ Cancel            Basic information             Save ┐   ← Save bold, disabled until a change
│ ⚠ Not up to date. Last updated 3 days ago.           │   ← only from a stale copy
│ ⚠ The instance cannot be reached.   [Try again]      │   ← sectionMessage, at the top
│                                                       │
│ NICKNAME                                              │
│ [Chan Chan Man                               ]        │
│ GENDER *                                              │
│ [ Male                                     ▾ ]        │   ← Picker .menu
│ The gender of the contact.                            │   ← help text (footer)
│ BIRTHDAY                                              │
│ Date                        [ 8 Apr 1968 ]  (⊗)       │   ← DatePicker .compact + clear
│ Remind me about this date               [ ● ]         │
│ Repeats                         Every year ▾          │
│ At                                   09:00            │
│ It will say  [Chandler's birthday            ]        │
│ ─ Contact (heading) ─                                 │   ← a heading starts a new Section
│ PHONE                                                 │
│ Label                               mobile ▾          │
│ [+1 555 0100                                 ]        │
│ ⓘ The phone field must be a valid number.            │   ← problem, red text + icon, under its field
│ Saving writes basic information only.                 │   ← form footer
└───────────────────────────────────────────────────────┘
```

- Each field is one `Section` of the `Form`. Its header is the field's label, plus "Required" said in words
  (visible "*" with the label "required" for VoiceOver). Its footer holds the help text and then the
  problem. A heading opens a new group, titled with it.
- **Problems**: under the field, in the error colour, with an `exclamationmark.circle` icon, so colour is
  not the only cue. They are read with the control (`accessibilityHint`). After a refused save,
  `AccessibilityFocusState` moves to the first problem, and a VoiceOver announcement says "The section
  was not saved."
- **Read-only fields**: `LabeledContent` (label, value as on the page), with a footer giving the reason:
  "Edit this field on the web for now." or "Changed from Edit contact." (avatar). A hidden field shows the
  page's hidden mark.
- **Repeater**: one `Section` per row titled "Vaccines 1", "Vaccines 2"…, with a "Remove" button in the
  header (a visible button, not only a swipe). Then a `Section` with "Add another", or "This is as many as
  this field takes." when full. Removing announces "Vaccines 2 removed".
- **Relation**: a row drawn like the page's relation row, then "Change" (pushes "Choose a contact" or
  "Choose Organization", a searchable list) and "Remove" (destructive).
- **Files**: the page's file tile or thumbnail, then "Replace" and "Remove". When uploads are off, the line
  "Uploads are unavailable on this account for now." replaces Replace. A picked file shows its name and
  size before it is saved.
- **Multiselect**: the items as rows with a checkmark (`.isSelected` trait), a switched-off held item read
  "No longer offered", then "Add a choice" with an Add button.
- **Country**: a row "Country — France" pushing a searchable list with "Favourites" and "All countries".
- **Saving**: Save turns into a `ProgressView`; the form stays readable and its controls are disabled.
- **Cancel / swipe down with changes**: `confirmationDialog` with "Discard Changes" (destructive) and
  "Keep Editing".
- **Gone**: an alert "This section no longer exists." with OK, which closes the sheet.
- **After saving**: the sheet closes, and VoiceOver announces "Basic information saved." once the
  transition ends (`announceAfterTransition`, as spec 014).
- **Dynamic Type**: no fixed heights. Two-column rows (duration, label + text) stack at accessibility
  sizes. The form scrolls.
- **Strings**: web wording (research R14), English and French in the String Catalog.

## Previews (`SectionEditScreen+Previews.swift`)

Light and dark, for: a section of every simple type (filled); the same empty with "Required" marks;
problems after a refused save; offline message; stale copy; read-only fields (no offer, hidden, avatar); a
repeater of two rows at its maximum; relation and file fields; a reminder on. Plus one preview at the
`accessibility3` text size.
