# Quickstart: Remove unused settings entries

Prerequisites: `mise install`, `xcodegen generate`, an iPhone 17 simulator.

1. Run the unit tests: `xcodebuild test -project Monica.xcodeproj -scheme Monica
   -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:MonicaTests`.
   `SettingsItemTests` passes with 3 groups and 14 items.
2. Run the app, sign in, open the settings menu from your initials. The "You" group lists Profile,
   Security and access, Preferences and Logs. There is no Notifications, no Export and import, no
   Billing and no "Account" heading. Contacts and more and Possessions are as before.
3. Open Profile, Preferences and Logs: each opens its screen and shows as the current line.
4. Switch the language to French, then set Larger Text to the largest size: the menu looks as before
   minus the removed lines, nothing cut or overlapping.
5. VoiceOver: swipe through the menu. Group titles are headings, the removed lines and the Account
   heading are never announced, and the lines not available yet are announced as dimmed.
6. Definition of done: `xcodegen generate && swiftformat . && swiftlint --strict`, the unit tests and
   `scripts/check-coverage.sh`.
