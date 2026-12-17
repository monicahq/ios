# Quickstart: validating offline photos

1. `xcodegen generate && swiftformat . && swiftlint --strict`, then the unit tests and coverage check
   of `CLAUDE.md` (`definition-of-done`).
2. By hand on a simulator with the fake instance (Debug build): open the Contacts list of a vault with
   photos, a contact page with a relationship and an image field, Profile with a photo, the vaults list.
3. Stop the fake instance (or airplane mode) and relaunch the app: every photo of step 2 shows, with
   the stale notice; a contact never opened shows initials.
4. Open a screen twice online within an hour: the second time shows photos at once (no flash) and the
   fake instance logs no second request for them.
5. Log out and sign in again offline-first: no photo of the previous session appears.
6. Run the Accessibility Inspector audit and VoiceOver on those screens (no change expected, photos
   stay decorative); record how in the pull request.

Details: [data-model.md](data-model.md), [contracts/photos.md](contracts/photos.md).
