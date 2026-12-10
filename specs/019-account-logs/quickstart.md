# Quickstart: validating Account Logs

## Prerequisites

- `mise install` and `xcodegen generate`.
- An "iPhone 17" simulator.
- For the real check, a local Monica at `https://monica.test` (Herd, trusted CA). The account needs a
  few log entries and at least 6 emails sent (for example, ask for a sign-in link several times).

## Unit tests (every story)

```sh
xcodegen generate && swiftformat . && swiftlint --strict
rm -rf build/unit-tests.xcresult
xcodebuild test -project Monica.xcodeproj -scheme Monica \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:MonicaTests \
  -resultBundlePath build/unit-tests.xcresult
scripts/check-coverage.sh build/unit-tests.xcresult
```

These suites are expected to pass: `LogsViewModelTests`, `LogsViewModelOfflineTests`,
`EmailsViewModelTests` (the full list and one email), `LogsUiStateTests`, `PagedListTests`,
`EmailTextTests`, `AccountLogsRepositoryTests`, `LogDecodingTests`, `OfflineMigrationTests` (the
migration from V6) and `SettingsItemTests` (Logs is available).

## By hand on the fake instance (Debug)

1. Sign in to the fake instance and open the settings menu. **Logs** is enabled. Tap it: the page
   opens and Logs is highlighted.
2. Activity shows a person, a person who left, the system ("No address, so this was the application
   itself"), an unknown key and an IPv6 address. Tap Load more: the entries go up to 60, none
   repeats, and the button goes.
3. Emails sent shows 5 emails with the four statuses, as words. **Browse all emails** opens 7 emails.
4. Open the email whose copy holds a table and entities: the text reads cleanly, and there is no link.
   Open the one with no copy: "This copy was not kept."
5. Turn on the fake's "next page fails" switch and tap Load more: the footer shows the message, and
   Try again loads the page.
6. Turn on airplane mode and reopen Logs: the copy shows at once with "Not up to date. Last updated…".
   The end of Activity says older entries need a connection. An email opened before still reads, and
   one never opened shows the connection error.
7. Log out and back in offline: no copy is shown, and the connection error appears.

## By hand on monica.test

Compare the first entries, the emails and their statuses with `https://monica.test/settings/account/logs`.
Do this in English, and in French (Settings › Monica › Language).

## Accessibility

- Run the `accessibility-reviewer` agent on the change.
- Run the Accessibility Inspector audit on the three screens, in light and dark.
- With VoiceOver, check that each row is read whole, that the footer states are announced, and that
  the status is read as a word.
- Check the largest accessibility text size.
