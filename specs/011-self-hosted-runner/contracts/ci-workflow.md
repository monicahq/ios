# Contract: CI workflow on the self-hosted runner

What `.github/workflows/ci.yml` promises after this change. Check names are part of the contract:
the `main` ruleset requires `Lint`, `Unit tests` and `Build`.

## Runner selection (every job)

| Event | Runner | Outcome |
|-------|--------|---------|
| `push` to `main` | `self-hosted` | full job |
| `workflow_dispatch` | `self-hosted` | full job |
| `pull_request` from a branch of `monicahq/ios` (Dependabot included) | `self-hosted` | full job |
| `pull_request` from a fork | `ubuntu-latest` | first step fails with the fork message; nothing is checked out |

## Jobs

| Check name | Steps (unchanged unless noted) |
|------------|--------------------------------|
| `Lint` | SwiftFormat `--lint`, SwiftLint `--strict` |
| `Unit tests` | boot simulator (boots only if needed), build for testing, unit tests, coverage XML, SonarQube scan and quality gate (same-repo, non-Dependabot only), upload result bundle |
| `Build` | unsigned Release build, now with `-derivedDataPath build/derived-data` |

## Guarantees

- No code from a fork runs on the self-hosted runner.
- A fork pull request has its three required checks failed, so it cannot be merged without a run
  from a branch of this repository.
- Every run starts from a clean checkout (`build/` and `Monica.xcodeproj` removed); no job writes
  build products outside the workspace.
- Switching back: replace the runner expression of each job with `macos-latest` and delete the
  fork step.
