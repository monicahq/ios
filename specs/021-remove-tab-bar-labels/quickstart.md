# Quickstart: Vault tab bar without labels

Prerequisites: `mise install`, `xcodegen generate`, an iPhone 17 simulator.

1. Open the previews of `VaultTabBarView` (Xcode canvas): light, dark, French, largest text. Only
   icons show, the current one is filled, Things and Add are dimmed.
2. Run the app, open a vault. On Dashboard, People, Contact, Knowledge and Note, the bar shows four
   icons and Add, no text. Tap each of the three working tabs: it opens; tap the current one: nothing
   changes.
3. Set the language to French and Settings > Accessibility > Larger Text to the largest size. The bar
   looks the same, nothing is cut.
4. VoiceOver: each tab is announced with its name, "selected" for the current one, "dimmed" for
   Things and Add. The bar is announced as "Tabs"-like group (`dashboard_tabs`).
5. Large Content Viewer (Settings > Accessibility > Touch): long press an icon, its name and a large
   icon appear.
6. Accessibility Inspector audit on the screen: no contrast or hit-region issue.
7. Definition of done: `xcodegen generate && swiftformat . && swiftlint --strict`, the unit tests and
   `scripts/check-coverage.sh`.
