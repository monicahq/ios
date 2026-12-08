# Quickstart: validate the settings menu and Profile

## Prerequisites

- `mise install`, then `xcodegen generate`.
- For the manual checks: an iPhone 17 simulator and a Monica instance from `main` at or after
  monicahq/monica#8163 (locally `https://monica.test`, see the "Sim on local Monica" notes), signed in
  with an account that has a password. Use a throwaway account for the deletion.

## Automated

```sh
xcodegen generate && swiftformat . && swiftlint --strict
rm -rf build/unit-tests.xcresult
xcodebuild test -project Monica.xcodeproj -scheme Monica \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:MonicaTests \
  -resultBundlePath build/unit-tests.xcresult
scripts/check-coverage.sh build/unit-tests.xcresult
```

Expected: green, coverage ≥ 80 %. The new suites: `AccountViewModelTests` (menu, pages, profile
reload), `ProfileViewModelTests` (every `ProfileUiState`, each event), `ProfileRepositoryTests`
(against `FakeMonica`: read, copy, names, photo, email, deletion, errors), `PhotoPreparationTests`,
`SettingsItemTests` (groups, order, availability), `OfflineCopyTests` (V6 erasure),
`SessionManagerTests` (`accountDeleted`, `updatePerson`), `LocalizationParityTests`.

## By hand (simulator)

1. List of vaults → tap the initials: the menu slides in with name, address, four groups; Profile is
   enabled, the others greyed. Tap the dimmed area: closed. Repeat with VoiceOver: escape gesture
   closes it, the disabled items read "Not available yet."
2. Menu → Profile: the bar shows the account button and "Profile". Open the menu: "Back to your vaults"
   on top, Profile selected. Back to your vaults → the list, where you were.
3. Change the first name → Save changes → "Saved." announced; the initials and the menu show it; the
   web shows it.
4. Choose a photo (a HEIC from the library) → it shows in Profile, the menu and the account button.
   Remove the photo → confirm → initials again.
5. Change the address with a wrong password → "That is not the right password."; with the right one →
   "We sent a message to … to confirm it." and the new address in the menu.
6. Airplane mode → relaunch → menu and Profile show the names with "Not up to date. Last updated…";
   Save changes says the instance cannot be reached.
7. Throwaway account: Delete your account → wrong password stays in the sheet → right password → the
   welcome screen says "Your account has been deleted."; nothing of it remains (reopen the app).
8. Largest accessibility text size, dark mode, Reduce Motion: everything readable, menu fades in.
9. Accessibility Inspector audit on the menu, Profile and the sheet: no issue. `accessibility-reviewer`
   agent on the diff.
