# Quickstart: Edit a Section of a Contact's Page

## Checks (every pull request)

```sh
xcodegen generate && swiftformat . && swiftlint --strict
rm -rf build/unit-tests.xcresult
xcodebuild test -project Monica.xcodeproj -scheme Monica \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:MonicaTests \
  -resultBundlePath build/unit-tests.xcresult
scripts/check-coverage.sh build/unit-tests.xcresult
```

The unit tests cover the draft, changes, checks, error keys, multipart flattening, the repository against
`FakeMonica`, and every state and event of `SectionEditViewModel` and of the page's pencil (see
[data-model.md](data-model.md), "Transitions").

## Prerequisites by hand

A simulator signed in to a local Monica built from `main` after monicahq/monica#8160 (`monica.test`, see
the project memory on the local instance). The instance needs a test contact whose template holds one
field of every type: a section with text, textarea, number with bounds, duration, boolean, select, radio
and a multiselect taking new choices; a section with a labelled phone, email, url and address; a birthday
(recurring date) with a reminder; a repeater with at most 3 rows; a relation to contacts and one to an
"Organization" record; a file field (PDF) and an image field; an avatar; a sensitive field.

## By hand (PR 1: US1 + US2)

1. Open the contact, tab "General": a pencil beside each section title, none on a section of only
   headings and help.
2. Pencil → the sheet is titled with the section, every field filled; Save is disabled.
3. Change text, number, boolean, select, radio and multiselect (add a new choice) → Save: the sheet
   closes, the section shows the new values, and so does the web; the new choice exists on the web.
4. Empty a required field → Save: "required" under it, nothing sent; type a number outside its bounds →
   the bound's message.
5. Change a phone's label to "Work", type a wording on the "Other" label, change an address's postal code
   and country (search "fra") → the page shows "work" and the new address.
6. Birthday: "I do not know the year" on, 19 April, reminder on, every year at 08:30 → the bell shows; the
   Overview's reminders list it; turn it off → the bell goes, the date stays.
7. Type something, Cancel → "Discard Changes" / "Keep Editing"; swipe down → the same.
8. Airplane mode: the page shows "Not up to date"; pencil → the sheet opens with it; Save → "cannot be
   reached" + Try again, values kept; airplane mode off → Try again saves.
9. Delete the contact on the web, then Save → "This section no longer exists."; OK → the page reloads.
10. VoiceOver through the pencil and the sheet, errors focused; largest accessibility text size; dark mode;
    Accessibility Inspector audit; French.

## By hand (PR 2: US3 + US4)

11. Repeater: add a row (even with no row before), remove one, change one → Save: the page shows the rows
    in order; at 3 rows, "Add another" gives way to "This is as many as this field takes."
12. Relation: Change → search "mon" → pick Monica → Save: the page links her; Remove → "Not recorded".
    The Organization relation searches only organizations.
13. File: Replace with a PDF from Files → Save: the tile shows the new name and size; a file over the
    instance's limit is refused before sending. Image: Replace from the photo library (no permission
    prompt). Remove → gone after Save.
14. Turn off uploads on the instance → "Uploads are unavailable on this account for now.", Remove still
    works.
15. On an instance before monicahq/monica#8160: choice, label, relation, file and repeater fields are read
    only with "Edit this field on the web for now."; text fields still save.
