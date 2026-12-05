---

description: "Tasks to run CI on a self-hosted runner"
---

# Tasks: Run CI on a self-hosted runner

**Input**: Design documents from `/specs/011-self-hosted-runner/`

**Prerequisites**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md),
[contracts/ci-workflow.md](contracts/ci-workflow.md), [quickstart.md](quickstart.md)

**Tests**: no Swift code changes, so no unit tests apply (plan, Constitution Check). Each story is
validated by real CI runs following [quickstart.md](quickstart.md).

**Organization**: tasks are grouped by user story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependencies)
- **[Story]**: the user story the task belongs to (US1, US2, US3)

---

## Phase 1: Setup (outside the repository)

- [X] T001 Maintainer registers the Mac as a self-hosted runner of `monicahq/ios` (macOS ARM64) and
  installs it as a service with `./svc.sh install && ./svc.sh start`; check it is online with
  `gh api repos/monicahq/ios/actions/runners --jq '.runners[] | {name, status}'` (quickstart.md,
  Prerequisites)

**Checkpoint**: the runner is listed `online`. Until then, jobs pushed on `self-hosted` stay queued.

---

## Phase 2: Foundational

None: the runner switch and the fork guard must land together (US1), and the other stories
build on that.

---

## Phase 3: User Story 1 - Pull request checks finish fast (Priority: P1) 🎯 MVP

**Goal**: `Lint`, `Unit tests` and `Build` run on the Mac for pushes, manual runs and pull requests
from branches of this repository; fork pull requests never reach the Mac and fail their checks.

**Independent Test**: quickstart.md scenarios 1 (same-repo pull request) and 5 (fork pull request).

- [X] T002 [US1] In `.github/workflows/ci.yml`, for each of the three jobs (`lint`, `unit-tests`,
  `build`): replace `runs-on: macos-latest` with
  `runs-on: ${{ github.event.pull_request.head.repo.fork && 'ubuntu-latest' || 'self-hosted' }}`,
  and add as the job's first step "Refuse pull requests from forks"
  (`if: github.event.pull_request.head.repo.fork`) that prints
  `::error::CI does not run on pull requests from forks. A maintainer pushes the branch to monicahq/ios to run it.`
  and exits 1 (contracts/ci-workflow.md, Runner selection; research.md §1). Add a short comment
  above the first expression explaining why the job fails instead of being skipped (a skipped job
  counts as a passed required check). Keep job names and every other step unchanged.
- [X] T003 [US1] Open the pull request of this branch and validate quickstart.md scenario 1: all three
  jobs run on the Mac ("Runner name" in each job log) and pass; record the run time against the
  median of the last 5 hosted runs (SC-001) for the pull request description.
- [ ] T004 [US1] Validate quickstart.md scenario 5 from a fork: the three checks fail with the fork
  message on `ubuntu-latest`, nothing is checked out, the runner shows no job, the pull request
  cannot be merged; close it (FR-006, SC-005).

**Checkpoint**: CI is on the Mac and forks are blocked: the MVP can be merged on its own.

---

## Phase 4: User Story 2 - Runs do not interfere with each other or with the Mac (Priority: P2)

**Goal**: a reused machine gives the same results as a fresh one and does not touch the
maintainer's own Xcode state.

**Independent Test**: quickstart.md scenarios 2, 3 and 4.

- [X] T005 [P] [US2] In `.github/actions/boot-simulator/action.yml`, replace
  `xcrun simctl boot "$0" && xcrun simctl bootstatus "$0" -b > /dev/null` with
  `xcrun simctl bootstatus "$0" -b > /dev/null`, and update the comment above the step to say a
  self-hosted runner may find the simulator already booted (research.md §3, FR-004).
- [X] T006 [US2] In `.github/workflows/ci.yml`, job `build`, step "Build release for devices
  (unsigned)": add `-derivedDataPath build/derived-data` so the build stays in the workspace that
  checkout cleans (research.md §2, FR-003).
- [X] T007 [US2] Validate quickstart.md scenarios 2 (re-run all jobs, same result), 3 (simulator
  booted beforehand, `Unit tests` passes and the boot log shows the warm-up) and 4 (no new
  `Monica-*` folder in `~/Library/Developer/Xcode/DerivedData`) (SC-002).

**Checkpoint**: consecutive runs are reproducible.

---

## Phase 5: User Story 3 - Easy to switch back (Priority: P3)

**Goal**: anybody can return to GitHub-hosted runners from the docs alone.

**Independent Test**: quickstart.md scenario 6.

- [X] T008 [P] [US3] In `README.md`, add a "Continuous integration" section after "Common commands":
  CI runs on a self-hosted Mac because hosted macOS runners are too slow; what the Mac needs
  (Xcode selected with `xcode-select`, an iPhone 17 simulator, `jq`, `mise`), how to register the
  runner and install it as a service, that jobs queue while the Mac sleeps or is off, that pull
  requests from forks fail their checks and a maintainer pushes their branch to `monicahq/ios` to
  run CI, and "Switching back to GitHub-hosted runners": set each job's `runs-on` to
  `macos-latest` and delete the "Refuse pull requests from forks" step (FR-005, SC-004).
- [ ] T009 [US3] Validate quickstart.md scenario 6 on a throwaway branch following only the README:
  CI runs on `macos-latest`; delete the branch, do not merge.

**Checkpoint**: all user stories are independently functional.

---

## Phase 6: Polish & Cross-Cutting Concerns

- [X] T010 Run the `definition-of-done` checks that apply (`xcodegen generate && swiftformat . && swiftlint --strict`)
  and check the YAML parses: `ruby -ryaml -e 'YAML.load_file(".github/workflows/ci.yml"); YAML.load_file(".github/actions/boot-simulator/action.yml")'`.
  No `docs/FEATURES.md` entry: it lists app features, and this change only touches CI.
- [X] T011 Commit following the `commits` skill (`ci(ci): ...`) and open the pull request following
  the `pull-requests` skill, with the timing from T003 and a note that the runner must be online.

---

## Dependencies & Execution Order

- T001 (runner online) before any validation task (T003, T004, T007, T009).
- US1 (T002) before US2 and US3: their validation runs on the self-hosted runner.
- T005 (action file) and T008 (README) touch their own files: they can be done in parallel with
  T002 and T006, which both edit `ci.yml` and so run one after the other.
- Validation tasks need the pull request open, so in practice: T002, T005, T006, T008 → T010 →
  T011 (open the pull request) → T003, T004, T007, T009 on that pull request.

## Parallel Example

```text
T002 + T006 (ci.yml, one after the other)  |  T005 (boot-simulator)  |  T008 (README)
```

## Implementation Strategy

- **MVP**: Phase 1 and US1 (T001–T004): CI on the Mac with forks blocked.
- Then US2 (reproducible runs) and US3 (docs to switch back); all small enough to ship in the same
  pull request.
