# Quickstart: Every field type on a contact's template pages

How to prove the feature works. Contracts: [contracts/monica-api.md](contracts/monica-api.md),
[contracts/ui.md](contracts/ui.md). Types and events: [data-model.md](data-model.md).

## Prerequisites

- `mise install`, then `xcodegen generate`.
- A local Monica at `d316e5ffe` (monicahq/monica#8129) or later, plus the pull request adding
  `value_label` and `unlabelled_value` (research R2) for Story 2's labels, on `monica.test` via Herd,
  with the `file-upload` flag on.
- In vault "Family", Chandler Bing on a template whose "General" page holds the design's sample:
  sections Identity, Dates (birthday with a reminder), About (booleans, one unanswered, a
  multiselect of six, a three-line textarea), a divider, Ways to connect (two labelled phones, two
  emails, a website without scheme, two addresses, a help text), People and records (a relation to
  Monica Geller and one to the organisation "Ad agency"), Health (a repeater "Vaccines" of two rows
  and a help text), Files and photos (a PDF, a .docx, three image fields); one sensitive field; a
  second page "Work" with no section.
- A token without the sensitive fields scope, and one with it.
- An iPhone 17 simulator (iOS 26.1).

## Automated checks

```sh
xcodegen generate && swiftformat . && swiftlint --strict
rm -rf build/unit-tests.xcresult
xcodebuild test -project Monica.xcodeproj -scheme Monica \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:MonicaTests \
  -resultBundlePath build/unit-tests.xcresult
scripts/check-coverage.sh build/unit-tests.xcresult
```

Expected: all green, coverage ≥ 80%. Suites touched or new: `ContactPageDecodingTests` (new keys,
hidden clears them, 009-era JSON and copy still decode), `ContactPagesTests` (`blocks`, `display` for
every type and fallback, `rowLabel`, row titles, `images`, counts, `webLink` without scheme, Maps
link), `ContactFileRepositoryTests` (download, 404, outside address refused, no copy open, remove),
`SessionManagerImageTests` (`authorizedFile`), `OfflineCopyTests` (`downloads` inside, erased),
`ContactViewModelTests` (thumbnails loaded, gallery open/page/close, file preview each state, session
end during a download), `ContactUiStateTests`.

## By hand (simulator, VoiceOver, Accessibility Inspector)

1. Open Chandler, tab "General": sections in order, titles as headings; values as on the web page of
   the same contact (English, then French); no purple tag.
2. Birthday: bell; VoiceOver reads the reminder phrase.
3. "Organ donor" unanswered: "Not recorded" in grey. Multiselect: six pills wrapping.
4. Ways to connect: rows "mobile" and "work" above bare numbers; tap a phone → call prompt; email →
   Mail (or the "no app" notice); website → Safari on https; address → Maps directions. The help
   text under the card; the divider line above the section.
5. Monica Geller's relation → her page, back returns to "General". "Ad agency": no chevron, no action.
6. Vaccines: two boxes "Flu", "COVID-19 booster", two columns; at the largest accessibility size, one
   column, nothing cut.
7. Lease: tile "PDF", "PDF · 240 KB"; tap → Quick Look; close → back. Three photos in a row; tap the
   second → full screen "2 of 3", swipe to the third, swipe down / Close / escape closes.
8. Sensitive field with the limited token: "Hidden", inside the repeater too; its file never asked.
9. Tab "Work": empty state "Nothing in Work yet", "Add Details" dimmed.
10. Airplane mode, relaunch, open Chandler: the page shows from the copy with "Not up to date"; a
    photo never seen and a file say "Not available offline".
11. Log out: `Downloads` and the copy are gone (Files app / container check).
12. Accessibility Inspector audit on "General": no issue, light and dark.
