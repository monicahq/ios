# Research: Run CI on a self-hosted runner

## 1. Keeping fork pull requests off the Mac without letting them merge unchecked

- **Decision**: each job picks its runner with an expression: `self-hosted` for pushes, manual runs
  and pull requests from a branch of this repository; `ubuntu-latest` (GitHub-hosted, disposable)
  for a pull request from a fork. On a fork, the job's first step fails at once with a message
  ("CI does not run on pull requests from forks: a maintainer pushes the branch to monicahq/ios
  to run it"); no step after it checks out or runs the fork's code.
- **Rationale**: GitHub reports a job skipped by `jobs.<id>.if` as **Success**, even when it is a
  required check ("It will not prevent a pull request from merging, even if it is a required
  check", GitHub Actions docs, *Control jobs with conditions*). Skipping would let a fork pull request
  merge with no CI at all. A failed check named `Lint`, `Unit tests` and `Build` keeps the
  ruleset's required checks red, so the pull request cannot merge until a maintainer runs CI from a
  branch of this repository. No fork code runs anywhere: the job fails before the checkout.
- **Alternatives considered**:
  - Job-level `if` that skips forks: rejected, skipped counts as passed (see above).
  - A separate guard job that the others `need`: rejected for the same reason, the dependent jobs
    are skipped and so reported as passed.
  - Path or branch filters on the trigger (they leave checks pending): they cannot tell a fork
    from a branch of this repository.
  - Run forks on `macos-latest` as today: the user chose to skip CI for forks (spec clarification).

Fork test: `github.event.pull_request.head.repo.fork`, `true` only for a pull request whose head
repository is a fork, empty for pushes and manual runs.

## 2. Clean state between runs (FR-003)

- **Decision**: rely on `actions/checkout`, whose default `clean: true` runs `git clean -ffdx` and
  `git reset --hard HEAD` on a reused workspace: `build/` (derived data, result bundles, coverage
  XML) and the generated `Monica.xcodeproj` are ignored files, so they are deleted before every
  run. Give the **Build** job `-derivedDataPath build/derived-data` like the unit tests job, so it
  no longer writes to `~/Library/Developer/Xcode/DerivedData`, which the maintainer's own Xcode
  uses.
- **Rationale**: no new step; the one place a run touched state outside its workspace is removed.
- **Alternatives considered**: an explicit `rm -rf build` step (redundant with checkout); a
  separate macOS user for the runner (safer isolation, but more setup than "for now" warrants:
  documented as an option).

## 3. Simulator already booted (FR-004)

- **Decision**: in `boot-simulator`, replace `xcrun simctl boot "$0" && xcrun simctl bootstatus "$0" -b`
  with `xcrun simctl bootstatus "$0" -b`, which boots the device only if needed and then waits.
- **Rationale**: on a hosted runner the simulator is always shut down. On the Mac it may already be
  booted (an earlier run, or the maintainer's own use), and `simctl boot` then exits with an error,
  which today skips the warm-up launch. `bootstatus -b` handles both cases in one command.
- **Alternatives considered**: `simctl shutdown` first (slower, and closes the maintainer's
  simulator for nothing); `simctl boot || true` (works, but two commands for what one does).

## 4. Runner label

- **Decision**: `runs-on: self-hosted`, as the user asked.
- **Rationale**: one runner is registered for the repository. Adding `macOS`/`ARM64` labels would
  only matter with several runners.
- **Alternatives considered**: `[self-hosted, macOS, ARM64]`: more precise, not needed today.

## 5. Things that work unchanged on the Mac

- `jdx/mise-action` installs the tools pinned in `mise.toml` into the Mac's mise directory; same
  versions as the maintainer uses, so nothing conflicts. Its GitHub cache stays on (harmless, and
  keeps the switch back a one-line change per job).
- `actions/cache` for `~/.sonar/cache`, the SonarQube build wrapper, OIDC auth (`id-token: write`)
  and `upload-artifact` all work on self-hosted runners.
- `$RUNNER_TEMP` is emptied by the runner after each job, so `simulator-boot.pid` and `.log` never
  leak between jobs.
- `jq` (used by `boot-simulator`) comes from Homebrew on the Mac; it is preinstalled on hosted
  images.
- `concurrency` keeps cancelling superseded pull request runs; with one runner, jobs queue.
- Xcode: the runner uses the Xcode selected with `xcode-select` (27.2 today).

## 6. Runner as a service

- **Decision**: document installing the runner with its `svc.sh install` (a LaunchAgent of the
  logged-in user), since simulators need a user session; and that a sleeping Mac leaves jobs queued.
- **Rationale**: a runner started by hand stops when its terminal closes.
