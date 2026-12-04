# ADR-004: Every download is verified; images by digest; seven-day cooldown

- **Status:** Proposed
- **Date:** 2026-12-04
- **References:** upstream checksum and sigstore publication (§7); Go download metadata (§8); Renovate `minimumReleaseAge` (§6).

## Context
Pinning an action does not pin what it downloads. A tool fetched by tag from a
release page is exactly the gap a compromised release exploits.

## Decision
- Each installer carries a **table of sha256 per version and architecture**
  (linux/amd64, linux/arm64), taken from the upstream's published checksums and
  cross-checked (never computed from a file we just downloaded). An unknown version or
  architecture fails with "add its checksum"; there is no "latest".
- Where the upstream **signs** its checksums (cosign keyless), the installer also
  verifies the signature against the upstream's release workflow identity, using a
  cosign itself installed by pinned checksum.
- Go is the one exception to a full table: versions change too often, so `setup-go`
  takes the sha256 from go.dev over HTTPS, and for versions Stakater pins it also
  requires a hardcoded match.
- **Container images** an action runs (QEMU binfmt, BuildKit, test registries) are
  pinned by digest.
- **Cooldown:** a default version is at least 7 days old; Renovate waits 7 days
  (`minimumReleaseAge`); `hack/vendor.sh` refuses a tag whose GitHub release was published
  less than 7 days ago, or that has no release. The release date is set by GitHub, not by
  whoever pushes the tag. CI re-checks it unless `UPSTREAM` records an `allow-young` reason.

## Consequences
- \+ A swapped or tampered release asset fails the install.
- − Every version bump needs new checksums; Renovate cannot add them, so its PR fails
  CI until someone runs `hack/update-checksum.sh` and cross-checks. This is intended.
- ⚠️ go.dev-only versions trust TLS to go.dev alone; checking sum.golang.org is not done.
- ⚠️ Vendored cooldown residual risk: the release date proves the *release* is old, not the
  *commit*. A maintainer (or attacker with push rights) can force-move an old release's tag to
  new code. `hack/vendor.sh` catches that only for a tag already recorded in `UPSTREAM`
  (moved-tag check); on the **first vendor** of a tag, the reviewer's read of the `dist/` diff
  is the only control. We also trust GitHub's API for the date.
