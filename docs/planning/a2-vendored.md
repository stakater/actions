# A.2 — vendored GitHub actions

> **Written after the implementation** (method deviation, see `docs/method.md`). It records what was built and why, so a cold session can maintain it.

Story: `docs/roadmap.md` A.2 (✅ Done; approved 2026-12-04). PR #2.

## Why (one paragraph)
checkout, the artifact actions and github-script need GitHub's runtime APIs and are
large; rewriting them is riskier than owning an exact, reviewed copy (ADR-003).

## Governing constraints
ADR-003 (vendoring rules), ADR-004 (7-day cooldown on the upstream release date).

## Prior art
`github/actions-sync` (§2).

## Design
Usage: `hack/vendor.sh [--allow-young "<reason>"] [--retag "<reason>"] <owner/repo> <tag> <dir>`.

- Owner must be allow-listed (`actions` only); `<dir>` is a new top-level name or one that already
  has an `UPSTREAM`.
- Cooldown: the tag's GitHub **release** `published_at` (via `gh api`) must be 7+ days old; no
  release fails. `--allow-young "<reason>"` overrides and writes `allow-young: <reason>` to
  `UPSTREAM`.
- Moved tag: same repo and tag with a different commit than `UPSTREAM` fails; `--retag "<reason>"`
  overrides and writes `retag: <reason>`.
- Shallow clone, tag → commit checked against `git ls-remote`; `action.yml` parsed as YAML: node
  runtime only, `main`/`pre`/`post` under `dist/`, no `uses` key, no duplicate keys; no symlinks among
  copied files. Copies `action.yml`, `dist/`, `LICENSE*`; idempotent.
- `hack/verify-vendored.sh` (CI): every node action anywhere (nested, hidden, any case of `node`) is a
  top-level dir with `UPSTREAM`; re-vendors each with the release-date cooldown unless `UPSTREAM`
  records `allow-young`; fails on `git status --porcelain --ignored` output.
- `hack/vendor_test.sh`: offline, against local repos (`VENDOR_GIT_BASE`, `file://` only) and a fake
  `gh`; every refusal asserts its reason.

Vendored: checkout v7.0.1, upload-artifact v7.0.2, download-artifact v8.0.2, github-script v9.0.0
(node24).

## Checks (red first)
Test workflow (amd64 + arm64): checkout into a subdirectory with and without persisted
credentials; upload then download in a second job (same job gives "Artifact not found");
github-script returns `context.repo`; negative cases whose failure reasons a final job reads
from the check-run annotations; `hack/verify-vendored.sh` on every PR and weekly.

## Human steps and outward-facing actions
Reviewers of a re-vendor read the upstream diff (minified `dist/`).

## Out of scope
Callers move from older majors (checkout v5, upload-artifact v4, github-script v7) in
M.1–M.3; github-script v9 drops `require('@actions/github')`. ⚠️ Network review was a
grep of URL literals and endpoint variables, not a full read; the artifact actions also
reach `*.blob.core.windows.net` (matters for E.1). ⚠️ Cooldown trusts GitHub's release date; an old
release whose tag is force-moved is caught only once the tag is in `UPSTREAM` (ADR-004).

## Done means
Roadmap A.2 Done line; the six test jobs green.
