# A.3 — Go toolchain

> **Written after the implementation** (method deviation, see `docs/method.md`). It records what was built and why, so a cold session can maintain it.

Story: `docs/roadmap.md` A.3 (✅ Done; approved 2026-12-04). PR #3.

## Why (one paragraph)
`actions/setup-go` downloads Go without an independent check and caches by default
(ADR-005); goreleaser-action downloads goreleaser unverified.

## Governing constraints
ADR-004 (Go trust model), ADR-005 (no cache).

## Prior art
go.dev download metadata (§8); goreleaser's cosign-signed checksums (§7).

## Design
`setup-go`: `go-version` or `go-version-file` (the higher of the `go` and `toolchain`
directives, as Go does; a bare minor resolves to the latest patch), sha256 from go.dev
JSON, plus a pinned table (in `action.yml`, `GO_SHA256`) that must also match for the
versions Stakater pins; every `go` command, inside the action too, runs with
`GOTOOLCHAIN=local`. `setup-goreleaser`: **only pinned versions** (table in
`action.yml`, Renovate marker; an unpinned version fails with "add its checksum");
cosign (its own pinned copy, kept equal to setup-cosign's by hand; see follow-ups) verifies `checksums.txt.sigstore.json`
against goreleaser's release workflow identity at that tag, the signed file must list
the pinned sha, then the tarball is checked. Every failure prints `::error`.

## Checks (red first)
amd64 + arm64. Negative cases call `setup.sh` directly and grep the reason (fake curl
on PATH for network failures and tampered downloads): bogus, invalid, range and
unpinned versions, missing go.mod or directive, tarball and cosign sha mismatch, cosign
verify failure, 404 vs network error, workflow-command injection through input.

## Human steps and outward-facing actions
None.

## Out of scope
⚠️ No cooldown when resolving a bare minor (go.dev JSON has no dates); no
sum.golang.org check; Linux only; no `.go-version` file.

## Done means
Roadmap A.3 Done line; four test jobs green.
