# DX.1 + DX.2 — the method, the decisions, and `make verify`

Story: `docs/roadmap.md` DX.1 and DX.2 (👍 Approved by the owner 2026-12-04: "follow the
same strategy as kube-ward and other repos … CLAUDE.md, ADRs, stories"). Driver: the
repository was created and filled the same day without the method in place.

## Why (one paragraph)
Every Stakater pipeline will depend on this repository. Without written decisions,
stories and a single definition of done, the next person (or agent) re-derives the
rules from chat history, or breaks one without knowing it exists.

## Governing constraints
- ADR-001: decisions recorded, never rewritten.
- ADR-002: the repository itself uses only local `uses:`.
- ADR-007: CI runs exactly `make verify`.

## Prior art
`stakater/hardened-images` (CLAUDE.md, method.md, TEMPLATE.md, verify hook) and
`kube-ward/docs/method.md` (references §10).

## Design
- `CLAUDE.md`; `docs/{vision,method,roadmap,references}.md`; `docs/adr/ADR-001..007`;
  `docs/planning/TEMPLATE.md` and one planning doc per story A.1–A.6.
- `Makefile` (`verify` = lint + check-uses + test); `hack/install-tools.sh` (CI tools
  by pinned checksum); `ci.yaml` reduced to install + `make verify`.
- `hack/verify-hook.sh` + `.claude/settings.json`: `make verify` after edits to checked files.
- Skills `/add-action`, `/bump-tool`, `/revendor` in `.claude/skills/`.
- `CHANGELOG.md` (Keep a Changelog), `.gitignore` (OS and editor cruft).
- Not changing: any action (none exist on this branch).

## Checks (red first)
- `hack/check-uses_test.sh`: the guard rejects `actions/checkout@v5` and accepts `./x`.
- `hack/verify-hook_test.sh`: the hook runs verify for a script, skips a Markdown file,
  and fails when verify fails.
- CI `verify` job green on PR #1.

## Human steps and outward-facing actions
- The owner approves the vision and accepts or revises each ADR (review of PR #1).
- CODEOWNERS team and private vulnerability reporting (repository settings).

## Out of scope
Release routine (R.1), caller migration (M.1–M.3), egress control (E.1), the scheduled
audit (Q.1).

## Done means
The DX.1 and DX.2 Done lines in the roadmap; `make verify` green locally and in CI.
