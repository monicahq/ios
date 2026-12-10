# Quickstart: checking Account Preferences

## Unit tests (the definition of done)

```sh
xcodegen generate && swiftformat . && swiftlint --strict
rm -rf build/unit-tests.xcresult
xcodebuild test -project Monica.xcodeproj -scheme Monica \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:MonicaTests \
  -resultBundlePath build/unit-tests.xcresult
scripts/check-coverage.sh build/unit-tests.xcresult
```

Expected: the new suites `PreferencesViewModelTests`, `PreferencesUiStateTests`,
`PreferenceFormatsTests` and `ProfileRepositoryPreferencesTests` pass, along with the extended
`SettingsItemTests`, the Profile decoding tests and `LocalizationParityTests`. Non-UI line coverage
stays at 80% or more.

## By hand, against the fake instance (Debug build)

1. Sign in to the fake instance. Open the menu with the account button: **Preferences** is enabled.
   Tap it. The page shows the five rows, the preview, the switch and Europe/… as the zone.
2. Tap **Date format** and pick **Year first**. The sheet closes, "Your preferences are saved." shows
   and is announced, and the preview now writes the date as `2026-12-21`.
3. Tap **Language** and pick **Français**. The row reads "Français". The app itself stays in the
   phone's language, as the note says.
4. Search `lis`, pick **Lisbon, Portugal**: "Your time zone is saved.", Europe/Lisbon, +00:00. Tap
   **Use my device**: the simulator's zone becomes the current one.
5. Turn **Show the list of vaults** off ("You now go straight to your default vault."), then on again.
6. Open each help button: the web's question and answer show.
7. Turn the fake's older-instance switch on and reopen the page: the rows and the search are disabled
   with the update line, while the switch and Use my device still work.
8. Go offline (the fake's offline switch, or airplane mode) and reopen the page: the copy shows at once
   with "Not up to date. Last updated…", and every control is disabled with the connection line.

## Against a real instance (Monica `main` with #8176)

As in `docs/` and the `sim-local-monica` note: sign in to `monica.test`, repeat steps 2 to 5, and
reload `/settings/account/preferences` on the web after each one. It shows the same values.

## Accessibility

Run the `accessibility-reviewer` agent on the change, then the Accessibility Inspector audit on the
page and on one sheet, in light and dark. With VoiceOver, go through steps 1 to 6. Check that each row
is read as one element, that "Français" is read in French, and that the search results and
confirmations are announced. Check the largest accessibility text size in French.
