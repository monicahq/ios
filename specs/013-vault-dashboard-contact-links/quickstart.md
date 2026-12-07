# Quickstart: Open a Contact From the Vault Dashboard

## Checks

```sh
xcodegen generate && swiftformat . && swiftlint --strict
rm -rf build/unit-tests.xcresult
xcodebuild test -project Monica.xcodeproj -scheme Monica \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:MonicaTests \
  -resultBundlePath build/unit-tests.xcresult
scripts/check-coverage.sh build/unit-tests.xcresult
```

New tests: `DashboardSectionKind.opensContacts`, `[VaultsDestination].opening(_:)`, and the dashboard
loading again after a contact's page (`DashboardViewModelTests`).

## By hand (simulator signed in to a local Monica, see `docs/`)

1. Vault with favourites and contacts opened before: open the dashboard, scroll a little, fold
   Timeline, tap a favourite → their page. Back → same scroll, Timeline still folded.
2. Tap the second person of Recently viewed → their page. Back → they are first, "Today" (with a queue
   worker, pull the next load if the visit was not recorded yet).
3. Tap a Timeline or Needs your attention row → nothing happens.
4. Tap a row twice fast → one page, one Back to the dashboard.
5. Airplane mode, relaunch, open the vault: tap a contact opened before → their page from the copy,
   "Not up to date"; tap one never opened → connection error with "Try again".
6. VoiceOver: each person row reads name (and when), "button"; double tap opens. Largest accessibility
   text size: rows wrap, chevron visible. Accessibility Inspector audit: no new issue.
