# Quickstart: A contact's page

How to prove the feature works. Contracts: [contracts/monica-api.md](contracts/monica-api.md),
[contracts/ui.md](contracts/ui.md). States and transitions: [data-model.md](data-model.md).

## Prerequisites

- `mise install`, then `xcodegen generate`.
- A local Monica at `817dc7049` or later (the pages endpoint, #8120), on `monica.test` via Herd (see
  the memory note), with groups switched on, and in a vault "Family":
  - Chandler Bing, favourite, born 08/04/1968, on a template with pages "General" and "Ways to connect"
    holding two phone numbers (a repeater), an email, an address and a sensitive "Notes" field; one
    overdue monthly reminder and three upcoming ones; parents Helena (a record) and Nora (named only);
    two children; a current partner Monica; three groups (one left); six past life events over three
    years;
  - Ross Geller on another template with a single page "Work" and no reminder, group or life event.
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

Expected: all green, coverage ≥ 80%. New suites: `ContactPageDecodingTests`,
`ContactPageRepositoryTests`, `ContactPagesTests` (filled, counts, shown values, links, reach),
`ImmediateFamilyTests`, `ContactPageTextTests` (subtitle, repeat phrase, membership dates, years),
`ContactUiStateTests`, `ContactViewModelTests`, plus cases in `OfflineMigrationTests` (V4 → V5),
`ContactRepositoryTests` (forget also removes contact parts), `VaultDestinationTests` (contact
destinations, back to the dashboard), `PeopleViewModelTests` / `SearchViewModelTests` if their events
change, and `LocalizationParityTests`.

## By hand on the simulator

1. **Open (US1)**: People → tap Chandler. Face with the star, "Chandler Bing", "58 years old · …",
   facts Last in touch, Reminders "1 awaiting an answer", Template. Edit and ⋯ dimmed. Swipe from
   the edge → People, same scroll position and filter.
2. **From search**: dashboard → search "chan" → tap Chandler → the same page; Back → the results.
3. **Overview (US2)**: Reminders All shows four; Overdue one with its red "Overdue" pill and dimmed
   "I remembered" / "I forgot"; Today "Nothing today". Family: Parents (Helena with a chevron, Nora
   without), Children, Current partner; tap Helena → her page, Back → Chandler. Groups with "Left"
   on the left one. Timeline by year with counts, "See the whole timeline" dimmed.
4. **Templates (US3)**: tabs Overview, General, Ways to connect, Relationships with counts. Ways to
   connect: both numbers with their labels, the email as a link, the address on its lines, "Notes"
   reads "Hidden" (the app's token lacks the sensitive scope). Open Ross: tabs Overview, Work,
   Relationships; his empty blocks say the web's lines.
5. **Relationships tab (US3)**: every link grouped by type, ended ones marked; tap a record → their
   page.
6. **Quick actions (US4)**: Chandler: call → iOS asks to call the first number; message → Messages;
   mail → Mail (on a simulator without Mail, the "No app" message shows). Ross without phone or email:
   only "event" (dimmed).
7. **Tab bar**: on Chandler's page, tap Dashboard → the vault's dashboard; open him again, tap
   People → People.
8. **Offline (US5)**: open Chandler and each tab online; stop the local instance; relaunch, open him
   from People → everything shows with "Not up to date. Last updated …". A tab never opened, on
   another contact → only that tab says it cannot connect. Restart the instance, pull back to the
   page → the line goes.
9. **Not found**: delete Ross on the web, tap his row in the (stale) People list → "This contact can't
   be found…" and Go back; offline afterwards, his page is not kept.
10. **Session end**: log out → the welcome screen; log in again offline → no contact page shows from a
    copy.
11. **Accessibility**: VoiceOver through the whole page (name and section headings by the rotor,
    tabs read "General, 4 entries on this page, selected", disabled controls read "dimmed"), the
    largest accessibility text size (nothing cut; actions under headings), dark mode, Reduce
    Transparency (solid bars), Accessibility Inspector audit with no issue, `accessibility-reviewer`
    agent on the diff.
12. **French**: switch the app to French in Settings → every text the app writes is French; values
    keep what was typed.
