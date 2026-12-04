# A.1 — the repository checks itself

> **Written after the implementation** (method deviation, see `docs/method.md`). It records what was built and why, so a cold session can maintain it.

Story: `docs/roadmap.md` A.1 (✅ Done; approved 2026-12-04). PR #1. Jira SA-9916.

## Why (one paragraph)
A repository that enforces "only our actions" on others must meet it first, and must
reject insecure workflow patterns in its own actions before they reach callers.

## Governing constraints
ADR-002 (only local `uses:`), ADR-004 (tools by pinned checksum), ADR-007 (CI = `make verify`).

## Prior art
zizmor (§5); hardened-images' `make verify` (§10).

## Design
`.github/workflows/ci.yaml` (plain-git checkout, `hack/install-tools.sh`, `make verify`);
`hack/check-uses.sh` (only lines of the form `uses:`/`- uses:`; the inline `{uses: x}`
form is not detected — recorded as a `shortcut:` comment); `hack/shellcheck-actions.sh`
(extracts bash run blocks from `*/action.yml` with Ruby's YAML library, because
actionlint does not look inside composite actions); `hack/update-checksum.sh`;
`renovate.json` (marker-comment regex manager, `minimumReleaseAge: 7 days`).

## Checks (red first)
Guard self-test (`hack/check-uses_test.sh`); CI proves actionlint uses the pinned shellcheck.

## Human steps and outward-facing actions
Branch protection is set; CODEOWNERS file and team are the owner's choice.

## Out of scope
⚠️ The Renovate config was not run through `renovate-config-validator` (only its regex
was tested). Online zizmor audits (impostor commits) do not run (`--offline`).

## Done means
Roadmap A.1 Done line; CI `verify` green.
