# A.2 — vendored GitHub actions

> **Written after the implementation** (method deviation, see `docs/method.md`). It records what was built and why, so a cold session can maintain it.

Story: `docs/roadmap.md` A.2 (👍 Approved 2026-12-04). PR #2.

## Why (one paragraph)
checkout, the artifact actions and github-script need GitHub's runtime APIs and are
large; rewriting them is riskier than owning an exact, reviewed copy (ADR-003).

## Governing constraints
ADR-003 (vendoring rules), ADR-004 (7-day cooldown on tags).

## Prior art
`github/actions-sync` (§2).

## Design
`hack/vendor.sh [--allow-young] <owner/repo> <tag> <dir>` (shallow clone, tag → commit
checked against `git ls-remote`, refuses young tags, nested `uses:`, missing `dist/` and
symlinks; copies `action.yml`, `dist/`, `LICENSE*`; idempotent); `hack/vendor_test.sh`
(offline, against local repos via `VENDOR_GIT_BASE`). Vendored: checkout v6.1.0,
upload-artifact v7.0.2, download-artifact v8.0.2, github-script v9.0.0 (node24).

## Checks (red first)
Test workflow: checkout into a subdirectory; upload then download in a second job (same
job gives "Artifact not found"); github-script returns `context.repo`; a job re-runs
`vendor.sh` for every `UPSTREAM` and fails on any diff.

## Human steps and outward-facing actions
Reviewers of a re-vendor read the upstream diff (minified `dist/`).

## Out of scope
Callers move from older majors (checkout v5, upload-artifact v4, github-script v7) in
M.1–M.3; github-script v9 drops `require('@actions/github')`. ⚠️ Network review was a
grep of URL literals and endpoint variables, not a full read; the artifact actions also
reach `*.blob.core.windows.net` (matters for E.1). Tag age uses the git tag date.

## Done means
Roadmap A.2 Done line; the six test jobs green.
