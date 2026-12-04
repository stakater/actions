# A.5 — GitHub and notification glue

> **Written after the implementation** (method deviation, see `docs/method.md`). It records what was built and why, so a cold session can maintain it.

Story: `docs/roadmap.md` A.5 (✅ Done; approved 2026-12-04). PR #5.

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
reaches curl through a config on stdin. Every boolean accepts exactly `true`/`false`
(helm's `linting`: `on`/`off`); `dry-run` has no side effects anywhere.
**create-pull-request** refuses a head branch equal to the base, the default branch or a
protected one (fails closed if protection cannot be read); every fetch and push URL git
will really use (after `insteadOf`, `pushInsteadOf`, `pushurl`) must be exactly
`https://github.com/<github.repository>`; credentials are never printed; pushes use
`--force-with-lease`. **ghcr-cleanup** has no owner/package defaults; validates every
entry before any API call; reads every manifest it needs before deleting anything and
aborts on any failed read; keeps children and platform manifests that a kept tagged
image references; deletes each version once, leaves first (cosign artifacts, children,
tagged indexes) so an interrupted run converges on re-run; lists what remains on
failure. **check-semver-increased** compares under `LC_ALL=C` with arbitrary-length
numbers.

## Checks (red first)
Local fakes only: an HTTP listener for Slack, bare git remotes, a fake `gh`/`curl`/`git`
on PATH (the git fake reroutes only `push` and `ls-remote` to `origin`, so the URL checks
see the real config). Negative cases grep their reason: bad JSON, JS-style payload, invalid
versions and booleans, base/default/protected/unverifiable branches, each redirected
origin route, failed manifest reads, a failed DELETE (remaining plan listed), shared
children, pagination.

## Human steps and outward-facing actions
First real `ghcr-cleanup` use runs with `dry-run`.

## Out of scope
slack-notify needs strict JSON (two stakater/.github payloads must be rewritten);
semver-tag drops `RELEASE_BRANCHES` (no effect for callers); ghcr-cleanup has no
`delete-untagged`. ⚠️ None has run against real Slack, GitHub or GHCR; a platform
manifest shared by two tagged images is not detected by ghcr-cleanup.

## Done means
Roadmap A.5 Done line; all test jobs green.
