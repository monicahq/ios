# Implementation Plan: Run CI on a self-hosted runner

**Branch**: `2026-12-05-self-hosted-runner` | **Date**: 2026-12-05 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/011-self-hosted-runner/spec.md`

## Summary

Run the three CI jobs (`Lint`, `Unit tests`, `Build`) on the maintainer's Mac, registered as a
`self-hosted` runner, because GitHub-hosted macOS runners are too slow. Pull requests from forks
never reach the Mac: their jobs go to a disposable `ubuntu-latest` runner and fail at the first
step, so the required checks stay red (a skipped job would count as passed). Two small fixes make a
reused machine behave like a fresh one: the simulator boots only if needed, and the Build job keeps
its derived data in the workspace. The README explains the runner setup and how to switch back.

## Technical Context

**Language/Version**: GitHub Actions workflow YAML, bash (composite actions)

**Primary Dependencies**: GitHub Actions self-hosted runner (macOS ARM64), Xcode 27.2, mise, jq

**Storage**: N/A

**Testing**: no unit tests apply (no Swift change); validated by real CI runs, see
[quickstart.md](quickstart.md)

**Target Platform**: the maintainer's Mac (Apple silicon) as the runner; `ubuntu-latest` for the fork
guard only

**Project Type**: CI configuration of the iOS app

**Performance Goals**: a full pull request run in at most half the median of the last 5 hosted runs
(SC-001)

**Constraints**: public repository: no fork code on the Mac; required check names `Lint`,
`Unit tests`, `Build` unchanged; switching back is one change per job

**Scale/Scope**: 1 workflow, 1 composite action, README section

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle / rule | Status |
|------------------|--------|
| I. Simplicity | Pass: one runner expression and one guard step per job, one simulator command simplified; no new action, script or tool |
| II–VIII (app code, tests, UI, languages, accessibility, offline) | Not affected: no Swift, string or screen change |
| III. Unit tested | N/A: no non-UI Swift code; CI itself is validated by runs (quickstart) |
| Workflow: CI MUST be green before merging, with SwiftFormat, SwiftLint, unit tests, coverage, builds | Pass: every check kept with the same names and rules; fork pull requests fail rather than skip, so the gate is never bypassed |
| Branches and pull requests only, never `main` | Pass: branch `2026-12-05-self-hosted-runner` |
| Documentation is part of done | Pass: README gains a "Continuous integration" section |

Post-design re-check: same result, no violations. Complexity Tracking left empty.

## Project Structure

### Documentation (this feature)

```text
specs/011-self-hosted-runner/
├── plan.md              # This file
├── research.md          # Phase 0
├── quickstart.md        # Phase 1: validation runs
├── contracts/
│   └── ci-workflow.md   # Phase 1: runner selection, check names, guarantees
└── tasks.md             # Phase 2 (/speckit-tasks)
```

No `data-model.md`: the feature has no data. The two "entities" of the spec (runner, job) are
described in the contract.

### Source Code (repository root)

```text
.github/
├── workflows/ci.yml                     # runs-on expression + fork guard step in each job;
│                                        # Build gets -derivedDataPath build/derived-data
└── actions/boot-simulator/action.yml    # `simctl bootstatus -b` instead of `boot && bootstatus -b`
README.md                                # "Continuous integration": runner setup, forks, switching back
```

**Structure Decision**: change the existing workflow and composite action in place; no new file
besides the spec folder.

## Design

Each job:

```yaml
runs-on: ${{ github.event.pull_request.head.repo.fork && 'ubuntu-latest' || 'self-hosted' }}
steps:
  - name: Refuse pull requests from forks
    if: github.event.pull_request.head.repo.fork
    run: echo "::error::..." && exit 1
  # existing steps unchanged
```

`head.repo.fork` is `true` only for a pull request whose head is a fork; it is empty for pushes and
manual runs. Steps that run on `failure()` or `always()` (SwiftLint, upload of the result bundle)
then find nothing checked out and fail or upload nothing, on the disposable runner.
See [research.md](research.md) §1 for why the job fails instead of being skipped.

## Outside the repository (maintainer)

- Register the Mac as a runner of `monicahq/ios` and install it as a service, before merging.
- Keep the Mac awake while CI is expected; jobs queue while it sleeps.

## Complexity Tracking

None.
