# Quickstart: Edit and Delete a Contact

## Checks (every pull request)

```sh
xcodegen generate && swiftformat . && swiftlint --strict
rm -rf build/unit-tests.xcresult
xcodebuild test -project Monica.xcodeproj -scheme Monica \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:MonicaTests \
  -resultBundlePath build/unit-tests.xcresult
scripts/check-coverage.sh build/unit-tests.xcresult
```

## By hand (simulator on a local Monica ≥ v6.0.0-preview.2)

1. Open a contact → Edit: fields filled; change last name and nickname → Save the name: page and People
   show the new name; the web too.
2. Type something, Cancel → discard question; Keep editing keeps it; Discard closes.
3. Empty a field over the limit (paste 300 characters into First name) → the instance's message under it.
4. Delete the contact → confirmation → back to People without them; airplane mode + relaunch: still gone;
   the web shows them in the trash.
5. Your own contact → Delete and Make partial unavailable with the web's reasons.
6. Photo from the library and from the camera (device or simulator camera if available) → face changes on
   the edit screen, page, People, dashboard; Remove → initials everywhere.
7. Turn off file upload on the instance → choosing a photo says "Uploads are unavailable on this account
   for now."; Remove still works.
8. Make a full contact partial → Partial badge; People lists them under Partial.
9. Template: choose another → preview lists set-aside fields → Change template → page shows new sections;
   Cancel changes nothing.
10. Ways of writing: add a katakana name, save → web shows both; try a pronunciation as display → refused.
11. Airplane mode → Edit opens with "Not up to date"; Save → "cannot be reached" + Try again, text kept.
12. VoiceOver through the whole sheet; largest accessibility text size; dark mode; Accessibility Inspector
    audit; French.
