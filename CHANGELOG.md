# Changelog

All notable changes to this repository. Format: Keep a Changelog 1.1.0; versions:
Semantic Versioning (ADR-006). Every user-visible change adds a line under
`Unreleased` in the same PR.

## [Unreleased]

## [0.1.0] - 2026-12-04

First release: the 24 actions Stakater workflows may use (ADR-002).

### Added
- Repository method: `CLAUDE.md`, vision, method, roadmap, references, ADR-001 to
  ADR-007, planning template, verify hook and skills (DX.1, DX.2).
- CI: `make verify` (actionlint, zizmor, shellcheck, only-local-uses guard, script
  tests), tools installed by pinned checksum (A.1).
- Vendored: `checkout`, `upload-artifact`, `download-artifact`, `github-script`, and
  `hack/vendor.sh` (A.2).
- `setup-go`, `setup-goreleaser` (A.3).
- `docker-login`, `setup-qemu`, `setup-buildx`, `docker-build-push` (A.4).
- `slack-notify`, `repository-dispatch`, `create-pull-request`, `semver-tag`,
  `check-semver-increased`, `helm-gh-pages`, `ghcr-cleanup` (A.5).
- `setup-trivy`, `setup-cosign`, `setup-yq`, `setup-helm`, `setup-helm-unittest`,
  `setup-kind`, `setup-kubectl` (A.6).
- `docs/releasing.md`: the release routine (R.1).

### Notes
- Vendored `checkout` is v7.0.1 (upstream fix #2530); callers coming from v4/v5 should read
  `checkout/README.md` for the breaking changes. Each action's README lists what it
  does not support compared with the action it replaces.
- Non-blocking follow-ups from the reviews are listed in `docs/roadmap.md`.
