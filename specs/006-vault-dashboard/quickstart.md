# Quickstart: Vault Dashboard

How to check that the feature works. Details: [contracts/monica-api.md](contracts/monica-api.md),
[contracts/ui.md](contracts/ui.md), [data-model.md](data-model.md).

## Prerequisites

- A Monica instance including PR #8114 (`origin/main` of `../monica` at or after `c4b0aa05f`),
  reachable from the simulator (Debug builds accept `http`).
- An account with two vaults or more. In one vault: five past life events with participants, one
  life event known only to the month, one reminder date overdue, one today and one in four days, a
  reminder about a group, twelve favourites (two with a photo), and three contacts opened on the web
  today, yesterday and last week. Another vault empty.
- `mise install`, then `xcodegen generate`.

## Automated checks

```sh
xcodegen generate && swiftformat . && swiftlint --strict
rm -rf build/unit-tests.xcresult
xcodebuild test -project Monica.xcodeproj -scheme Monica \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:MonicaTests \
  -resultBundlePath build/unit-tests.xcresult
scripts/check-coverage.sh build/unit-tests.xcresult
```

Expected: every test passes, coverage at least 80%. The new tests cover each section's request and
decoding (rows dropped, null ids, null `last_consulted_at`), the 422 on `last-viewed`, the copy's
V2 → V3 migration, a section kept and replaced on its own, the vault's 404 erasing its sections,
`relativeDay`, and every `DashboardUiState` the view model produces: loading, loaded, stale, one
section failed, unavailable, not found, folded, the vault menu.

## By hand (simulator)

1. Sign in and open the full vault. "Dashboard" shows with four sections; items and counts match the
   web dashboard of that vault (Timeline counts the past only).
2. Fold and unfold each section: the count stays, the chevron turns. Turn Reduce Motion on: no
   animation.
3. Tap the vault's name: the menu lists every vault, the current one checked. Choose the empty vault:
   its dashboard shows the four empty states. Choose "All my vaults": the list shows.
4. Tap the account button: the account sheet opens. Search, People, Things, Knowledge, Add contact
   and the "See all" links are dimmed and do nothing.
5. VoiceOver: the order and labels of [contracts/ui.md](contracts/ui.md#voiceover); headers say
   expanded or collapsed; tabs say selected or dimmed.
6. Largest accessibility text size, then dark mode, then Increase Contrast and Reduce Transparency:
   nothing cut, the last section clears the tab bar, the bars stay readable. Run the Accessibility
   Inspector audit in light and dark.
7. French: every text in French.
8. Network off, relaunch, open the vault: the sections show the last rows and counts, faces as
   initials, "Not up to date. Last updated …"; relative days still right the next day.
9. Network back, but make one section fail (fake instance switch, or block the route with a proxy):
   the other three refresh, the failed one keeps its copy said not up to date.
10. Against an instance before PR #8114: Recently viewed is left out, the rest works.
11. Delete the vault on the web while its dashboard is open, pull back and reopen: "This vault no
    longer exists" with "Back to your vaults".
12. Log out, sign in to another account: nothing of the first account's dashboard shows, offline
    included.
