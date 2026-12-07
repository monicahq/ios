# Quickstart: check the favourite star

## Automated

```sh
xcodegen generate && swiftformat . && swiftlint --strict
rm -rf build/unit-tests.xcresult
xcodebuild test -project Monica.xcodeproj -scheme Monica \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:MonicaTests \
  -resultBundlePath build/unit-tests.xcresult
scripts/check-coverage.sh build/unit-tests.xcresult
```

Expected: `ContactPageRepositoryFavouriteTests` and `ContactViewModelFavouriteTests` pass with the
rest; coverage stays at or above 80%.

## By hand, on a simulator

Against the fake instance (DEBUG) or a local Monica (`monica.test`, see `docs/`):

1. Open a vault, then a contact who is not a favourite: the face carries an outlined star.
2. Tap it: progress shows briefly, then the star is filled. On the web, reload the contact: favourite.
3. Tap the filled star: it becomes outlined; the web shows the contact is no longer a favourite.
4. Go back to the list: the row carries (or no longer carries) the favourite mark; the Favourites
   filter and the dashboard's Favourites agree.
5. Airplane mode, relaunch, open the same contact: the star shows the last confirmed state. Tap it: it
   stays, the card says Monica cannot be reached. Dismiss it.
6. VoiceOver on: swipe to the star, hear "Add … to favourites, button"; double-tap, hear "Marked as a
   favourite."; it now reads "Remove … from favourites, selected, button".
7. Largest accessibility text size, dark mode, Reduce Motion: the badge keeps its size and contrast,
   no animation.
8. Accessibility Inspector audit on the contact's page: no issue about the star.

See [contracts/ui.md](contracts/ui.md) for the expected looks and wording.
