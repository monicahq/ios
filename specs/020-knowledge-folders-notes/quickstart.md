# Quickstart: Knowledge folders and notes

## Prerequisites

```sh
mise install
xcodegen generate
```

## Unit tests (every story)

```sh
rm -rf build/unit-tests.xcresult
xcodebuild test -project Monica.xcodeproj -scheme Monica \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:MonicaTests \
  -resultBundlePath build/unit-tests.xcresult
scripts/check-coverage.sh build/unit-tests.xcresult
```

Expect green tests for `KnowledgeViewModelTests`, `NoteViewModelTests`, `KnowledgeContentsTests`,
`NoteBlocksTests`, `KnowledgeDecodingTests`, `KnowledgeRepositoryTests`, `OfflineMigrationTests`,
`VaultDestinationTests` (`VaultsDestination.note`) and the fake's routes, and coverage of at least 80%.

## By hand on the fake instance (Debug)

1. Sign in on the fake instance, open a vault, tap **Knowledge**: the summary, "Home", "Travel",
   "Health" in that order, notes and lists together by title, the empty folder saying "Nothing in this
   folder yet.", lists dimmed with "Not in the app yet".
2. Open the note with every formatting: headings, nested lists, tasks, quote, code, table, rule;
   raw HTML shown as text; the image as its alt text; the `https` link opens Safari, the
   `javascript:` one is plain text.
3. Open the 50,000-character note: no freeze; scroll to the end.
4. Open the empty note: "This note is empty."
5. On a contact's page, tap the Knowledge tab: the vault shows Knowledge.
6. Turn the fake offline: Knowledge and the notes read before show with "Not up to date"; a note
   never read shows the connection error and Try again.
7. Fake case "no folder": "Nothing in Knowledge yet" and the explanation. Fake case "note deleted":
   "This note no longer exists." and Go back.
8. Log out and back in offline: no copy left (connection error).

## By hand on monica.test

Write a note on the web with every formatting the editor offers, compare with the app; delete it on
the web and pull to refresh in the app.

## Accessibility

Run the `accessibility-reviewer` agent on the change, the Accessibility Inspector audit on both
screens, and VoiceOver: headings rotor on a note, list rows read with "Not in the app yet", task
states read, the largest accessibility text size in light and dark.
