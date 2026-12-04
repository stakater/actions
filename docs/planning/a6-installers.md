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
Seven `setup-<tool>` composites; each `action.yml` calls `<name>/install.sh`. `version`
input with a Renovate marker, a table of sha256 per version and arch, outputs `version`
and `path`. **Signatures checked where upstream publishes keyless ones:** trivy and yq
(cosign verify of the checksums file against the release workflow identity, then the
signed file must list the pinned sha, before the artifact is downloaded), kubectl
(`kubectl.sig` + `kubectl.cert`, identity krel-staging@k8s-releng-prod). One cosign pin,
via `setup-cosign/install.sh`. helm and helm-unittest publish GPG signatures only, kind
none (⚠️ in their READMEs). setup-helm-unittest unpacks the verified tarball into the
first `HELM_PLUGINS` entry instead of `helm plugin install`, whose hook downloads
without a checksum. Every table entry is at least 7 days old.

## Checks (red first)
55 jobs: every table version (with and without a leading `v`) and a default-plus-failure
job per action, on amd64 and arm64. Negative cases call `install.sh` directly and grep
the reason: unknown version, unsupported arch, sha mismatch, wrong signer, cosign sha
mismatch, signed file not listing the pin, helm missing.

## Human steps and outward-facing actions
None.

## Out of scope
No `latest`, Linux only, no scan inputs in setup-trivy. Follow-ups in the roadmap.

## Done means
Roadmap A.6 Done line; 55 jobs green.
