# Feature Specification: Run CI on a self-hosted runner

**Feature Branch**: `2026-12-05-self-hosted-runner`

**Created**: 2026-12-05

**Status**: Draft

**Input**: User description: "let's switch, for now, from github runner to local runner (`runs-on: self-hosted` for each job) because on github it's way too slow"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Pull request checks finish fast (Priority: P1)

A maintainer opens or updates a pull request. Every check CI runs today (formatting, lint, unit
tests with coverage and the quality gate, release build) runs on the maintainer's own Mac, which is
registered as a self-hosted runner, instead of a GitHub-hosted macOS machine, and reports its result
on the pull request much sooner.

**Why this priority**: it is the whole point of the change: GitHub-hosted macOS runners are too
slow and hold up every pull request.

**Independent Test**: open a pull request with the change while the self-hosted runner is online;
all checks run on that runner, pass, and finish faster than the last runs on GitHub-hosted runners.

**Acceptance Scenarios**:

1. **Given** the self-hosted runner is online, **When** a maintainer pushes to a pull request from a
   branch of this repository, **Then** the lint, unit tests and build jobs all run on the
   self-hosted runner and report their results on the pull request.
2. **Given** a push to `main`, **When** CI starts, **Then** it runs on the self-hosted runner too.
3. **Given** a check fails on the self-hosted runner, **When** the maintainer reads the pull
   request, **Then** the failure and its logs (test results bundle included) are as readable as on
   a GitHub-hosted runner.

---

### User Story 2 - Runs do not interfere with each other or with the Mac (Priority: P2)

Consecutive runs on the same machine give the same result as a fresh machine would: files left by
an earlier run (build products, result bundles, a simulator already booted) neither break nor
falsely pass a later run, and a run does not damage the maintainer's own work on that Mac.

**Why this priority**: a self-hosted runner is reused; without this, CI results become flaky or
wrong.

**Independent Test**: run CI twice in a row on the same commit; both runs pass with the same
results. Run it once more with the simulator already booted; it still passes.

**Acceptance Scenarios**:

1. **Given** a previous run left build products and a test result bundle, **When** a new run
   starts, **Then** it uses only what it builds itself and its reported results are its own.
2. **Given** the iPhone 17 simulator is already booted, **When** the unit tests job starts,
   **Then** it uses or reboots it without failing.
3. **Given** a newer push cancels a run in progress, **When** the next run starts, **Then** it is
   not blocked by what the cancelled run left behind.

---

### User Story 3 - Easy to switch back (Priority: P3)

The change is meant "for now". A maintainer can return to GitHub-hosted runners by changing the
runner of each job back, with nothing else to undo.

**Why this priority**: keeps the door open once GitHub-hosted runners are fast enough or the Mac
is unavailable for a long time.

**Independent Test**: reading the workflow shows the only difference with today is the runner each
job asks for (plus any step a reused machine needs), and the docs say how to switch back.

**Acceptance Scenarios**:

1. **Given** the maintainer wants GitHub-hosted runners again, **When** they set each job's
   runner back to `macos-latest`, **Then** CI works as it did before this change.

---

### Edge Cases

- The self-hosted runner is offline (Mac asleep, off, or away): jobs wait in the queue until it is
  back (GitHub cancels a job queued for more than 24 hours); nothing falls back silently.
- A pull request from a fork of this public repository: none of its code runs (FR-006); its
  required checks fail with a message saying why, so it cannot be merged until a maintainer pushes
  it to a branch of this repository.
- Dependabot pull requests (GitHub Actions updates): they run like other pull requests from this
  repository; the SonarQube steps stay skipped for them as today.
- Two pull requests pushed at once: with one runner, jobs run one after the other; none fails
  because another is running.
- The Mac's Xcode, simulator runtime or tools differ from what CI expects: the job fails with a
  clear message rather than passing on the wrong setup.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Every job of the CI workflow (lint, unit tests, build) MUST run on the self-hosted
  runner instead of a GitHub-hosted macOS runner.
- **FR-002**: CI MUST keep running every check it runs today, with the same pass/fail rules:
  formatting, lint, unit tests, coverage report and SonarQube quality gate, unsigned release build.
- **FR-003**: Each run MUST start from a clean checkout and MUST NOT reuse build products or result
  bundles from an earlier run.
- **FR-004**: The unit tests job MUST succeed whether the iPhone 17 simulator is shut down or
  already booted when it starts.
- **FR-005**: The runner machine's requirements (Xcode version, iPhone 17 simulator, the tools the
  workflow expects to find) MUST be written down in the project docs, with how to register the
  runner and how to switch back to GitHub-hosted runners.
- **FR-006**: Pull requests from forks of this public repository MUST NOT run their code anywhere,
  and never reach the maintainer's Mac; their required checks MUST fail (a skipped check would
  count as passed and let them merge). A maintainer checks such a pull request locally or
  pushes it to a branch of this repository to get CI.
- **FR-007**: Secrets and credentials used by CI (SonarQube) MUST stay available only to the runs
  that get them today (pushes and pull requests from this repository, not Dependabot).

### Key Entities

- **Self-hosted runner**: the maintainer's Mac, registered for the `monicahq/ios` repository,
  identified by the `self-hosted` label; runs one job at a time.
- **CI job**: lint, unit tests, build; each asks for a runner and runs its steps there.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A full CI run on a pull request finishes in at most half the time of the median of
  the last 5 runs on GitHub-hosted runners.
- **SC-002**: Two consecutive runs on the same commit give the same result in 100% of tries.
- **SC-003**: No check that ran before the change is missing after it: the same check names appear
  on a pull request.
- **SC-004**: Switching back to GitHub-hosted runners takes one change to the workflow, described
  in the docs.
- **SC-005**: A pull request from a fork starts no job on the self-hosted runner and cannot be merged
  as it is.

## Clarifications

### Session 2026-12-05

- Q: How should pull requests from forks be handled, given the repository is public? → A: Skip CI
  for them entirely; a maintainer checks them locally or pushes them to a branch here.

## Assumptions

- The maintainer registers and keeps the runner on their Mac themselves; it is a manual,
  one-time step outside this repository, done before the change is merged.
- One runner is enough: jobs queue rather than run in parallel, and that is still faster than
  GitHub-hosted runners.
- The runner's Mac has Xcode, an iPhone 17 simulator and Homebrew tools (`jq`) installed; mise
  installs the pinned tools (XcodeGen, SwiftFormat, SwiftLint) as today.
- The `self-hosted` label alone is enough to pick the runner, as only one is registered for the
  repository.
- The change is temporary ("for now"); no attempt is made to run on both kinds of runner at once
  for the same job.
- The branch rules requiring CI checks keep the same check names, so they need no change.
