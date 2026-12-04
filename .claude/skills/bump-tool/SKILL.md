---
name: bump-tool
description: Bump a tool version in an installer (setup-*) of stakater/actions together with its checksums. Use for a Renovate PR that changed a version default (its CI fails until checksums are added), for a CVE in a pinned tool, or when asked to update trivy, helm, cosign, kubectl or similar.
---

# Bump a pinned tool

Read `CLAUDE.md` first if you have not. A version bump is routine work: no story.

1. **Cooldown.** The release must be at least 7 days old (ADR-004). A CVE fix may go
   sooner only with the owner's explicit approval, noted in the PR.
2. **Checksums, both architectures.** For each linux/amd64 and linux/arm64 asset:
   `hack/update-checksum.sh <owner/repo> <tag> <asset>`, then confirm the value against
   the upstream's own checksums file for that release. Never take a checksum from a
   file you just downloaded alone.
3. **Signature.** If the action verifies a signature (setup-trivy, setup-yq,
   setup-kubectl, setup-goreleaser), confirm the new release is signed with the same
   identity. If cosign moves: update the checksum table in `setup-cosign/install.sh`,
   the `COSIGN_VERSION` in setup-trivy, setup-yq and setup-kubectl `action.yml` (their
   tests check they equal setup-cosign's), and setup-goreleaser's own copy (version
   and checksums in its `action.yml`).
4. Add the new version to the table and move the default. Keep older versions that
   callers still pin.
5. `CHANGELOG.md` line under `Unreleased`. `make verify`; push; the action's test
   workflow must be green on both architectures.
