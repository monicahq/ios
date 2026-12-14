# Quickstart: Full-width vault switcher

1. `xcodegen generate`, then run the app on an iPhone 17 simulator against the debug fake instance.
2. Open a vault; tap the vault name in the top bar on the dashboard, People and Knowledge: a sheet
   spans the full width, current vault checked, "All vaults" last.
3. Choose another vault: the sheet closes and that vault opens on the same tab. Choose the current
   one: nothing changes. Choose "All vaults": the vaults list shows.
4. Dismiss with swipe down and with Close. Rotate to landscape while open.
5. Largest accessibility text size, a very long vault name, dark mode, French, VoiceOver and the
   Accessibility Inspector audit.
6. Tests: `xcodebuild test … -only-testing:MonicaTests` (see CLAUDE.md), then
   `scripts/check-coverage.sh`.
