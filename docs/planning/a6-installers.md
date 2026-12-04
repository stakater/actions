# A.6 — tool installers

> **Written after the implementation** (method deviation, see `docs/method.md`). It records what was built and why, so a cold session can maintain it.

Story: `docs/roadmap.md` A.6 (👍 Approved 2026-12-04). PR #6.

## Why (one paragraph)
Callers installed trivy, cosign, yq, helm, helm-unittest, kind and kubectl through
third-party actions or unverified `curl`.

## Governing constraints
ADR-004 (checksum table, signature where published, cooldown).

## Prior art
Upstream checksum files and cosign signatures (§7).

## Design
Seven `setup-<tool>` composites: `version` input with a Renovate marker, table of
sha256 per version and arch, outputs `version` and `path`. setup-trivy also verifies
trivy's cosign signature on its checksums file (cosign pinned inside the action).
setup-yq reads the SHA-256 column via `checksums_hashes_order`. setup-helm-unittest
unpacks the verified tarball into the plugin dir instead of `helm plugin install`,
whose hook downloads again without a checksum.

## Checks (red first)
40 jobs: every table version and a default-plus-failure job per action, on amd64 and
arm64; bogus version and zeroed checksums fail (trivy's log read; others same pattern).

## Human steps and outward-facing actions
None.

## Out of scope
No `latest`, Linux only, no scan inputs in setup-trivy. setup-trivy's internal cosign
pin must be kept in step with setup-cosign by hand (no Renovate marker).

## Done means
Roadmap A.6 Done line; 40 jobs green.
