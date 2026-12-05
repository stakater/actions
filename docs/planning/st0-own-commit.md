# ST.0 — prove a standard workflow can use this repository's actions at its own commit

Story: `docs/roadmap.md` ST.0 (👍 approved by the owner 2026-12-05). Driver: ADR-008 §5,
which every standard pipeline (ST.1 onward) depends on and which is marked ⚠️ untried.

## Why (one paragraph)

A standard pipeline is a reusable workflow in this repository, called from another
repository. Inside it, `uses: ./x` resolves against the caller's workspace, and pinning
`stakater/actions/x@<sha>` from inside this repository breaks ADR-002 (only local `uses:`)
and forces each release to pin the previous one. ADR-008 §5 proposes instead that each
job fetches this repository at `job.workflow_sha` from `job.workflow_repository` with
plain git and calls the actions by local path. GitHub documents those contexts as "the
workflow file that defines the current job" (contexts reference, `job` context), but
nobody has run it from another repository. If it does not work, ADR-008 needs its
fallback before ST.1 is designed.

## Governing constraints

- ADR-002 / invariant 1: only local `uses:`; the spike workflow calls `./.stakater-actions/<x>`.
- Invariant 5: no `${{ }}` in `run:`; the contexts reach the script through step `env:`
  (the contexts reference lists `job` as available in `jobs.<id>.steps.env`).
- ADR-006: tags are never moved; the tag case is tested on the next real release, not
  on a throwaway tag.
- ADR-007: no real secret; the fetch is anonymous (this repository is public).

## Prior art

The checkout step every `test-*.yaml` here already uses (git init, fetch one SHA,
checkout FETCH_HEAD). GitHub's contexts reference for `job.workflow_*`. No external
project known to use this exact pattern: that is the risk the spike retires.

## Design

- `.github/workflows/spike-own-commit.yaml`, `on: workflow_call`, one job, read-only
  token, runs on `ubuntu-24.04`:
  1. prints the caller (`github.repository`, `github.sha`) and the called workflow
     (`job.workflow_repository`, `job.workflow_sha`, `job.workflow_ref`);
  2. fails if `job.workflow_repository` or `job.workflow_sha` is empty or the SHA is
     not 40 hex characters (an unsupported context must fail, never fall back);
  3. fetches `job.workflow_repository` at `job.workflow_sha` into
     `$GITHUB_WORKSPACE/.stakater-actions` and asserts `git rev-parse HEAD` equals it;
  4. runs `./.stakater-actions/setup-yq` and asserts `yq` is installed at the version
     the action reports, which proves an action from the fetched commit ran.
- `.github/workflows/test-spike-own-commit.yaml`: calls it from this repository on
  PRs that touch it, so `make verify` and CI cover it. Same-repository only; it proves
  the mechanics, not the cross-repository claim.
- The cross-repository run (the claim) is a caller workflow in a separate test
  repository (see Human steps), content:

  ```yaml
  on: workflow_dispatch
  permissions: {}
  jobs:
    spike:
      permissions: {contents: read}
      uses: stakater/actions/.github/workflows/spike-own-commit.yaml@<ref>
  ```

  run once with `<ref>` = this branch, once with `<ref>` = the next release tag.
  A non-local `uses:` is allowed there: that repository is not this one.

Not changing: no action, no ADR decision beyond recording the result in ADR-008 §5.
The spike workflow is not a supported interface and is not listed in `README.md`;
it is removed or turned into the first standard by ST.1.

## Checks (red first)

- Red: `test-spike-own-commit.yaml` committed before the spike workflow exists; CI
  fails because the called workflow is missing.
- Green: the same-repository run passes on the PR; the step-2 guard is shown to fail on
  an empty SHA by running its script locally with `WF_SHA=` (recorded in the PR).
- Manual (the claim): the cross-repository runs above; their log URLs and the
  printed SHAs go into ADR-008 §5.

## Human steps and outward-facing actions

- A test caller repository (owner chooses where; private is fine since the called
  repository is public). Creating it and running the dispatch is outward-facing.
- The tag case needs the next release (`docs/releasing.md`), cut only with the
  owner's authorization.

## Out of scope

The standards themselves (ST.1 onward). Private callers in stakater-ab calling this
public repository: the same mechanism, but not proven here beyond the test caller.
GitHub Enterprise Server (`job.workflow_sha` is documented as not available there; we
use github.com).

## Done means

The roadmap Done line: the cross-repository log shows the checked-out SHA equals the
called workflow's commit, for a branch and a release tag; ADR-008 §5 records the
result (or the fallback) and loses its ⚠️ for the cases proven. `make verify` green.
