# A.7 — operator installers and `pr-comment`

Story: `docs/roadmap.md` A.7. Approved by the owner on 2026-12-05 as part of M.1/M.2
(owner's message in the working session: "go for M.1, migrate Reloader to stakater
actions but we start with adding to stakater/.github first"). Driver: the inventory of
`stakater/.github` (draft PR #11), which found these tools installed unverified or
through third-party actions. The same day M.2 was reframed from migrating `stakater/.github`
as it is to standard pipelines per kind of project; ⚠️ whether A.7 still stands under the
reframe is for the owner to confirm (the actions are the tool chain a Go operator
pipeline needs either way). PRs #12 and #13.

## Why (one paragraph)
The Go operator and docs pipelines (in `stakater/.github` today, standard pipelines
later) install `preflight`, `operator-sdk`, `opm`, `oras` and `vale` unverified or through
third-party actions, and comment on PRs through `mshick/add-pr-comment`. Each needs a
verified installer or an own replacement before any of those pipelines can use only
`stakater/actions`.

## Governing constraints
ADR-002, ADR-003 (an action only when reused or non-trivial: `setup-uv` and
`download-run-artifact` were dropped in favour of inline shell), ADR-004 (checksums from
upstream, signatures where published, 7-day cooldown), ADR-007 (tests on amd64 and
arm64 with negative cases that assert the reason).

## Prior art
The installer pattern of A.6 (`setup-trivy`, `setup-kubectl`: checksum table, signature
where upstream signs, `install.sh`) and the own-replacement pattern of A.5
(`create-pull-request`, `ghcr-cleanup`: logic in a script, fakes in tests).

## Design
- Installers `setup-preflight`, `setup-operator-sdk`, `setup-opm`, `setup-oras`,
  `setup-vale`: checksum table per version and architecture, covering every tool
  version callers pass today; PGP signature checked where upstream signs
  (operator-sdk, oras).
- `pr-comment`: replaces `mshick/add-pr-comment` for what its 7 callers use; updates only
  a bot-written comment that starts with the marker.

## Checks (red first)
Each action's test workflow, with negative cases asserting the reason; the `pr-comment`
filters were mutation-checked during review (PR #12 comments); `make verify`.

## Human steps and outward-facing actions
Merging after two reviews; the next release.

## Out of scope
Which pipeline uses them (ADR-008, the standardization plan).

## Done means
The roadmap A.7 Done line.
