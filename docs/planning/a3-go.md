# A.3 — Go toolchain

> **Written after the implementation** (method deviation, see `docs/method.md`). It records what was built and why, so a cold session can maintain it.

Story: `docs/roadmap.md` A.3 (👍 Approved 2026-12-04). PR #3.

## Why (one paragraph)
`actions/setup-go` downloads Go without an independent check and caches by default
(ADR-005); goreleaser-action downloads goreleaser unverified.

## Governing constraints
ADR-004 (Go trust model), ADR-005 (no cache).

## Prior art
go.dev download metadata (§8); goreleaser's cosign-signed checksums (§7).

## Design
`setup-go`: `go-version` or `go-version-file` (`toolchain` directive first, bare minor
resolves to latest patch), sha256 from go.dev JSON plus a hardcoded table for 1.26.10,
1.26.11, 1.25.14; sets GOROOT, PATH, `GOTOOLCHAIN=local`. `setup-goreleaser`: pinned
cosign verifies `checksums.txt.sigstore.json` against goreleaser's release workflow
identity, then sha256; no `latest`, no `args` (callers run goreleaser).

## Checks (red first)
amd64 + arm64: exact version, go.mod toolchain, bare minor, precedence, hello-world
build, `GOTOOLCHAIN=local` refuses go 1.99, bogus version and zeroed checksum fail
(log-checked reasons).

## Human steps and outward-facing actions
None.

## Out of scope
⚠️ No cooldown when resolving a bare minor (go.dev JSON has no dates); no
sum.golang.org check; Linux only; no `.go-version` file.

## Done means
Roadmap A.3 Done line; four test jobs green.
