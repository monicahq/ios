# Quickstart: validating the whole timeline

## Automated

```sh
xcodegen generate && swiftformat . && swiftlint --strict
rm -rf build/unit-tests.xcresult
xcodebuild test -project Monica.xcodeproj -scheme Monica \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:MonicaTests \
  -resultBundlePath build/unit-tests.xcresult
scripts/check-coverage.sh build/unit-tests.xcresult
```

Expected to cover (see [data-model.md](data-model.md), "State transitions"):

- `WholeTimelineTests`: first load, merging, duplicate skipped, short page and `meta.total` complete a
  slice, past page dropped while upcoming continues, `next`, `sections` with full counts and a year split
  across pages, undated last, empty.
- `ContactPageRepositoryTimelineTests` (fake instance): the three requests and their query strings,
  later pages, copy kept after the first load only, read back, forgotten with the contact, 404, offline.
- `ContactTimelineViewModelTests`: every state of the table, refresh during a page load, `loadMore`
  ignored while loading or complete, announcements.
- `ContactPageRepositoryTests` / `ContactPageDecodingTests`: `upcoming` read for the block, older copy
  without it still decodes, `hasMore` with upcoming only.
- `VaultDestinationTests`: opening the timeline once, removing it with a deleted contact.

## By hand (simulator, fake instance or local Monica)

1. Open Chandler Bing → Overview → "See the whole timeline": the screen opens with Upcoming first, then
   years with their full counts.
2. Open the fake contact with 75 life events: scroll to the end; pages of 30 arrive, a year spanning two
   pages keeps one heading, the list ends after the oldest.
3. Turn on airplane mode, go back and reopen: the first page shows at once with "Not up to date. Last
   updated…"; scrolling to the end shows "The next entries could not be loaded." and "Try again".
4. Pull to refresh online: the timeline starts again from the top.
5. VoiceOver: title read as a header, years as headers, swipe past the last row loads and announces the
   next page. Largest Dynamic Type: nothing cut. Light and dark.
6. Accessibility Inspector audit of the screen: no issue.
7. French: titles, headings and messages in French.
