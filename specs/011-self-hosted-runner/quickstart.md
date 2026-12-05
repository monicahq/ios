# Quickstart: validate CI on the self-hosted runner

## Prerequisites

- The Mac is registered as a runner of `monicahq/ios` (Settings → Actions → Runners → New
  self-hosted runner, macOS ARM64) and installed as a service (`./svc.sh install && ./svc.sh start`),
  status **Idle**.
- Xcode selected with `xcode-select`, an iPhone 17 simulator, `jq` and `mise` installed.

Check: `gh api repos/monicahq/ios/actions/runners --jq '.runners[] | {name, status}'` shows the
runner `online`.

## Scenarios

1. **Same-repo pull request (US1, SC-001, SC-003)**: open the pull request of this branch. Expected:
   `Lint`, `Unit tests`, `Build` run on the Mac (job log header "Runner name: <your Mac>") and pass.
   Compare the run time with the median of the last 5 hosted runs:
   `gh run list --workflow CI --limit 10 --json databaseId,createdAt,updatedAt,conclusion`.
2. **Rerun on a reused workspace (US2, SC-002)**: re-run all jobs of the same run. Expected: same
   result.
3. **Simulator already booted (FR-004)**: `xcrun simctl boot "iPhone 17"` (or leave it running),
   then re-run `Unit tests`. Expected: passes; the boot log shows the warm-up.
4. **No shared DerivedData**: after a run, `ls -t ~/Library/Developer/Xcode/DerivedData | head`
   shows no new `Monica-*` folder from CI.
5. **Fork pull request (FR-006, SC-005)**: from a fork, open a draft pull request. Expected: the three
   checks fail on `ubuntu-latest` with the fork message, the runner's job history shows nothing, and
   the pull request cannot be merged. Close it.
6. **Switch back (SC-004)**: follow "Switching back to GitHub-hosted runners" in `README.md` on a
   throwaway branch; CI runs on `macos-latest`. Do not merge.
