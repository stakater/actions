# A.5 — GitHub and notification glue

> **Written after the implementation** (method deviation, see `docs/method.md`). It records what was built and why, so a cold session can maintain it.

Story: `docs/roadmap.md` A.5 (👍 Approved 2026-12-04). PR #5.

## Why (one paragraph)
Seven small third-party actions handled our tokens and webhooks (one, action-slack,
is archived upstream). Each does little that `gh`, `curl`, `jq` and `git` cannot.

## Governing constraints
ADR-003 (only what callers use), invariant 5 (no `${{ }}` in run), invariant 6 (secrets).

## Prior art
The upstream actions' documented behaviour (semver-tag follows github-tag-action 1.75.0).

## Design
slack-notify, repository-dispatch, create-pull-request, semver-tag,
check-semver-increased, helm-gh-pages, ghcr-cleanup; each `<name>/<name>.sh` +
README listing unsupported inputs. Tokens go in headers, never URLs; the Slack webhook
reaches curl through a config on stdin.

## Checks (red first)
Local fakes only: an HTTP listener for Slack, bare git remotes, a fake `gh`/`curl` on
PATH; failure cases (bad JSON, JS-style payload, invalid versions, a tag shared by
other tags) fail for their reason.

## Human steps and outward-facing actions
First real `ghcr-cleanup` use runs with `dry-run`.

## Out of scope
slack-notify needs strict JSON (two stakater/.github payloads must be rewritten);
semver-tag drops `RELEASE_BRANCHES` (no effect for callers); ghcr-cleanup has no
`delete-untagged`. ⚠️ None has run against real Slack, GitHub or GHCR; a platform
manifest shared by two tagged images is not detected by ghcr-cleanup.

## Done means
Roadmap A.5 Done line; all test jobs green.
