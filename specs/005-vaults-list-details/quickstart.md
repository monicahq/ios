# Quickstart: Vault Card Details

How to check that the feature works. Details: [contracts/vault-card.md](contracts/vault-card.md),
[data-model.md](data-model.md).

## Prerequisites

- A Monica instance that includes PR #8062 (`origin/main` of `../monica` after `311e289e4`), reachable
  from the simulator (Debug builds accept `http`).
- An account with at least three vaults: one opened on the web today, one opened days ago, one
  never opened; one vault with six contacts, two of them with a photo; one empty vault; one reminder
  due this month and one overdue in the same vault.
- `mise install`, then `xcodegen generate`.

## Automated checks

```sh
xcodegen generate && swiftformat . && swiftlint --strict
rm -rf build/unit-tests.xcresult
xcodebuild test -project Monica.xcodeproj -scheme Monica \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:MonicaTests \
  -resultBundlePath build/unit-tests.xcresult
scripts/check-coverage.sh build/unit-tests.xcresult
```

Expected: every test passes, coverage at least 80%. The new tests cover the repository asking
`sort=recent` and reading the new attributes, the copy's V1 → V2 migration, the avatar cache (expiry,
size, owner change, failures not kept, foreign address refused without a request), each card state
of `VaultCard`, and the view model loading photos.

## By hand (simulator)

1. Sign in. The vaults appear in the web vaults page's order; each opened line and dates count
   matches the web page.
2. The six-contact vault shows four faces (two photos, two initials) and "and 2 more"; the empty vault
   says "Nobody in it yet".
3. Turn VoiceOver on: each card is read once as "name, opened line, Default vault, N contacts, N dates
   this month", as a button; faces are not read one by one.
4. Set the largest accessibility text size, then dark mode: nothing is cut, faces wrap, counts stay
   readable. Run the Accessibility Inspector audit on the list in light and dark.
5. Switch the simulator's language to French: every new text is in French.
6. Turn the network off (Network Link Conditioner, or stop the instance) and relaunch: the cards keep
   their order, opened lines, faces (initials only) and counts, under "Not up to date".
7. Install the build from `main` first, load the list, then install this build over it: the app opens
   on today's cards from the copy, then shows the details once the instance answers.
8. Against an instance without PR #8062: the cards are today's cards, in the account's order.
9. Log out and sign in to another account: no face shows a photo of the first account.
