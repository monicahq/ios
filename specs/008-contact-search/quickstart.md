# Quickstart: Contact Search

How to prove the feature works. Contracts: `contracts/monica-api.md`, `contracts/ui.md`. States and
transitions: `data-model.md`.

## Prerequisites

- `mise install`, then `xcodegen generate`.
- A local Monica with the search engine running (see the memory note on `monica.test` via Herd), and
  a vault "Work" where Dwight Schrute's employer is "Schrute Farms", Pam Beesly in a vault "Family",
  and one archived contact.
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

Expected: all green, coverage ≥ 80%. The new suites are `SearchTextTests`, `SearchDecodingTests`,
`SearchRepositoryTests`, `SearchUiStateTests`, `SearchViewModelTests`, plus new cases in
`ContactRepositoryTests` (`keptPeople`), `ApiErrorTests` (503), `VaultDestinationTests` (path with
search) and `LocalizationParityTests`.

## By hand on the simulator

1. **Find by a detail (US1)**: open "Work", tap the magnifying glass. The keyboard is up, "This vault"
   chosen, "Nothing searched yet". Type `farms`: one result, Dwight, "Employer · Schrute Farms" with
   "Farms" in bold, count line "1 result for “farms” in this vault". Type `dwight`: no second line.
2. **Too short**: type `d` → "Type at least two letters or digits to search."; nothing in the
   instance's log.
3. **Clear and back**: the clear button → "Nothing searched yet"; swipe from the left edge → the
   dashboard.
4. **Every vault (US3)**: from "Work", search `pam` → "Nothing matches “pam”" with "search every
   vault"; choose "Every vault" → Pam, with "Family" on her row.
5. **Offline (US2)**: open People in "Work" once, then stop the local instance (or cut the Mac's
   network). Search `pam` from "Work" with "Every vault" → Pam under the offline notice with its
   date if "Family"'s People was opened, else the no-match line. Search `farms` → the no-match line,
   never "Nothing matches". Restart the instance, Try Again → online results, notice gone.
6. **Search engine down**: stop the search engine only → "Search is unavailable right now" and the
   explanation. Other screens keep working.
7. **Archived and paging**: search a word shared by more than 25 people → rows load while scrolling,
   none twice; the archived contact shows "Archived".
8. **Accessibility**: VoiceOver reads each row as one element and announces the count line and each
   state; the segmented control reads "This vault, selected, 1 of 2"; Accessibility Inspector audit
   clean in light and dark; largest accessibility text size: nothing cut; French: every text French.
9. **Screenshots** for the pull request with the `take-screenshot` skill: idle, results, every
   vault, offline, unavailable.
