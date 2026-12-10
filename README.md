# Monica for iOS

The iOS version of [Monica](https://github.com/monicahq/monica), the open source personal CRM.
It aims to offer every feature of the web app, plus what only makes sense on a phone, and talks to
any Monica instance through its public API. Written in Swift with SwiftUI.

## Requirements

- Xcode (latest stable) with an iOS 18 or later simulator
- [mise](https://mise.jdx.dev), which installs the pinned XcodeGen, SwiftFormat and SwiftLint
  (`mise install`)

The Xcode project is generated from `project.yml` and is not committed. Generate it after cloning,
after pulling, and whenever `project.yml` changes:

```sh
mise install
xcodegen generate
open Monica.xcodeproj
```

## Common commands

```sh
DEST='platform=iOS Simulator,name=iPhone 17'
xcodebuild build -project Monica.xcodeproj -scheme Monica -destination "$DEST"   # build
xcodebuild test -project Monica.xcodeproj -scheme Monica -destination "$DEST" \
  -only-testing:MonicaTests                                                       # unit tests
swiftlint --strict                                                                # lint
swiftformat .                                                                     # format
```

## Continuous integration

CI (`.github/workflows/ci.yml`) runs the Lint, Unit tests and Build checks on every pull request
and every push to `main`. For now, it runs on a maintainer's Mac registered as a self-hosted runner,
because GitHub-hosted macOS runners are too slow. Jobs wait in the queue while that Mac is asleep
or off.

The runner's Mac needs:

- Xcode, selected with `xcode-select`, with an iPhone 17 simulator
- [mise](https://mise.jdx.dev) and `jq` (`brew install mise jq`)
- the runner itself: in the repository's Settings → Actions → Runners → New self-hosted runner
  (macOS, ARM64), follow the steps, then install it as a service of the logged-in user, which
  simulators need: `./svc.sh install && ./svc.sh start`

Pull requests from forks never run on that Mac: the repository is public, and the runner would run
their code. Their checks fail at once with a message, so they cannot be merged as they are. A
maintainer reads the change, then pushes its branch to this repository to run CI.

### Switching back to GitHub-hosted runners

In `.github/workflows/ci.yml`, set each job's `runs-on` to `macos-latest` and delete its
"Refuse pull requests from forks" step.

## Running against a local Monica

Debug builds accept `http://` instance addresses, so the app can sign in to a Monica running on
your machine: run Monica (see its README), then enter its address (for example
`http://localhost:8000`) in the instance sheet. Release builds only accept `https://`. Signing in
needs a Monica that knows the iOS app (`minimum_ios_version` in its `/api/v1/status`).

## Principles

The project rules are in the [constitution](.specify/memory/constitution.md). In short: simple code,
official Apple best practices, everything unit tested (no slow UI tests: screens stay thin), native iOS only.

- [Architecture](docs/architecture.md): how screens, view models and repositories fit together
- [Testing](docs/testing.md): what to test and how
- [Accessibility](docs/accessibility.md): mandatory rules and checks for every screen

## Spec-driven development

This repo uses [Spec Kit](https://github.com/github/spec-kit):

1. `/speckit-constitution`: project principles (once)
2. `/speckit-specify`: describe a feature (it first updates `main` and creates a dated branch from it)
3. `/speckit-clarify` (optional), then `/speckit-plan`
4. `/speckit-tasks`, then `/speckit-implement`

Specs live in `specs/`, the constitution in `.specify/memory/constitution.md`.

## License

Monica for iOS is licensed under the [Mozilla Public License 2.0](LICENSE.md).

This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0. If a copy of
the MPL was not distributed with this file, You can obtain one at http://mozilla.org/MPL/2.0/.

Every file says who holds its copyright and under which licence it is, following
[REUSE](https://reuse.software): source files start with an SPDX notice, and `REUSE.toml` covers
the files that cannot carry one. CI checks it with `reuse lint`. A new Swift file starts with:

```swift
// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0
```
