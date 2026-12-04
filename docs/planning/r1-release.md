# R.1 — first release and the release routine

Story: `docs/roadmap.md` R.1 (👍 Approved by the owner 2026-12-04: "go"). Driver: callers
(first Reloader, SA-9915) need a tagged commit to pin; nothing is released yet.

## Why (one paragraph)
ADR-002 makes this repository the only source of actions for Stakater workflows, and
ADR-006 says callers pin the full commit SHA of a release. With no release, a caller
can only pin an arbitrary commit of `main`, which says nothing about what was reviewed
and verified together. A written routine makes every later release the same.

## Governing constraints
- ADR-006: whole-repo semver `vX.Y.Z` through a GitHub release on a commit of `main`;
  `CHANGELOG.md` gets the release section in the same change; tags never move.
- CLAUDE.md boundaries: cutting a release is outward-facing — only with explicit
  authorization (given for v0.1.0 on 2026-12-04).
- ADR-007: the commit tagged has `make verify` and every test workflow green.

## Prior art
Keep a Changelog 1.1.0 and Semantic Versioning 2.0.0 (references §12); GitHub's
guidance to pin actions by full SHA (§1).

## Design
- `docs/releasing.md`: when to release, how to pick the version (including 0.x), the
  steps (release PR that moves `Unreleased` into a dated section → merge with a merge
  commit → dispatch every test workflow on that exact commit and require all green →
  create the tag ref via the API, which fails if it exists → `gh release create
  --verify-tag` with the section as notes → verify the tag is a commit ref to that
  SHA), what callers pin, and the owner settings that make tags immutable.
- The 15 action READMEs that showed `@<commit-sha> # main` now show a release pin.
- ADR-006 (Proposed) states the 0.x rule.
- `CHANGELOG.md`: `Unreleased` becomes `[0.1.0] - 2026-12-04`; a new empty `Unreleased`.
- `README.md` "Versioning" points to `docs/releasing.md`.
- Roadmap: R.1 🔨 now, ✅ once the release exists.
- Not changing: any action, any check.

## Checks (red first)
No automated check fits a one-off publish. Manual verification, run by the agent and
recorded in the PR and Jira:
1. `make verify` green on the release PR; every test workflow dispatched on the merge
   commit and green.
2. After the release: the tag ref is `commit <merge sha>`; `gh release view v0.1.0` shows
   the CHANGELOG section.

## Human steps and outward-facing actions
- Publishing the GitHub release (authorized by the owner for v0.1.0).
- ⚠️ Owner settings, not done by the agent: a tag ruleset on `v*` that blocks update and
  deletion; GitHub "immutable releases" for the repository.

## Out of scope
Release automation (a workflow that cuts releases), signed tags, release notes beyond
the CHANGELOG section. Caller migration is M.1–M.3.

## Done means
Roadmap R.1 Done line: `docs/releasing.md`, the CHANGELOG section, and the GitHub release
`v0.1.0` on the merge commit of this PR, verified as above.
