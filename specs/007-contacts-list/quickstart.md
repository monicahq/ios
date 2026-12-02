# Quickstart: People (the contacts of a vault)

How to check that the feature works. Details: [contracts/monica-api.md](contracts/monica-api.md),
[contracts/ui.md](contracts/ui.md), [data-model.md](data-model.md).

## Prerequisites

- A Monica instance (`../monica` `main`), reachable from the simulator (see the `sim-local-monica`
  notes: `monica.test` through Herd).
- An account with two vaults. In one: 150 contacts or more (enough for two pages), names starting
  with several letters, one with an accent (Élodie), one starting with a digit, one unnamed, five
  favourites (two with a photo), three partial contacts (named in relationships), the person's own
  contact, contacts with and without a last-spoke date, and the vault's columns left at the defaults.
  The other vault empty.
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

Expected: every test passes, coverage at least 80%. The new tests cover the request per filter, page
and query; decoding (columns, missing fields, rows dropped); `secondLine`, `indexLetter`,
`shortElapsed`, `matches`; the copy's V3 → V4 migration and its refresh rules (page 1 replaces a
filter, later pages append, a contact shared by two filters is one row, searches not kept, a 404
forgets the vault, erasure at session end); and every `PeopleUiState`: loading, loaded, stale,
failed, empty, no results, more pages, page failed, offline search, latest search only.

## By hand (simulator)

1. Open the vault: Dashboard shows, its People tab enabled. Tap People: "People", the search field,
   Everybody selected, letters and cards in the web's order. Compare with the web's People screen.
2. Scroll to the end: the next 100 load. Tap "R" in the index: the R card is at the top.
3. Type "elo": Élodie is listed. Type "zzzz": "No Results". Clear: everybody again.
4. Favourites: only favourites, with the star. Partial: only partial contacts, "Partial contact".
5. Tap Dashboard, then People: same filter, same scroll position.
6. Vault menu → the empty vault: its People screen, "Nobody here yet".
7. Airplane mode, relaunch, open the vault, People: the people loaded before, "Not up to date…";
   search "elo" still finds Élodie; faces show initials.
8. Log out and back in offline: no copy, the connection error with "Try again".
9. VoiceOver: read a row, the filter, the index (adjust up/down), the dimmed More, Things, Knowledge
   and Add somebody. Largest accessibility text size: rows wrap, the index hides, nothing is cut.
   Accessibility Inspector audit in light and dark. French: every text in French.
