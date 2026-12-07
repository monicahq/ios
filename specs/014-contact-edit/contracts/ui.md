# UI Contract: Edit contact

Sheet over the contact's page, opened by Edit (`ContactTopBarView`, now active).

```text
┌ Cancel                 Edit contact                     ┐
│ What the template does not decide about Pam.            │
│ ┌ Photo ───────────────────────────────────────────┐    │
│ │ (face 72)  Choose a photo ▾ (Library / Camera)    │    │
│ │            Remove the photo                       │    │
│ │ A square photo reads best. JPEG, PNG or WebP…     │    │
│ ┌ Change the name ─────────────────────────────────┐    │
│ │ Name: ways of writing (Display name badge), Add   │    │  (US6; hidden on older instances)
│ │ Prefix · First name · Middle name · Last name ·   │    │
│ │ Suffix · Reads as                                 │    │
│ │ Nickname · Name before marriage                   │    │
│ │                         [Save the name]           │    │
│ ┌ Template ────────────────────────────────────────┐    │  (only with a choice)
│ │ Template used for Pam   [Personal · Version 3 ▾] │    │
│ │ preview card: No data will be lost. … [Cancel] [Change template]
│ │ Changing a template will have some consequences. Read more
│ ┌ Keep Pam as a partial contact ───────────────────┐    │  (full contacts only)
│ │ lead + 3 lines            [Make a partial contact]│    │
│ ┌ Delete contact ──────────────────────────────────┐    │
│ │ They wait 30 days in the trash…  [Delete the contact] (destructive)
└──────────────────────────────────────────────────────────┘
```

- Cancel: closes; with unsaved name changes, an alert "Discard changes?" (reuses New vault's strings if
  they fit, else new ones). Swipe down is disabled while there are unsaved changes; escape = Cancel.
- Each confirmation is an `.alert` with the web's title, body and buttons (destructive role for delete
  and remove).
- Field errors sit under their field, announced; the first one takes VoiceOver focus.
- A failure of an action shows under its section with "Try again"; offline the screen shows the stale
  notice at the top.
- Unavailable actions: button disabled + the reason as visible text, tied with
  `accessibilityHint`/combined reading.
- Every control ≥ 44 pt; at accessibility sizes, field pairs stack; the sheet scrolls.
- Strings: web wording (`lang/en.json`, `lang/fr.json`) in the String Catalog, English and French.
