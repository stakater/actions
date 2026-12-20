# Changelog

All notable changes to this repository. Format: Keep a Changelog 1.1.0; versions:
Semantic Versioning (ADR-006). Every user-visible change adds a line under
`Unreleased` in the same PR.

## [Unreleased]

### Added
- `.github/workflows/go-service-release.yaml`: the `go-service` standard, release side, images
  only: build and verify without credentials, publish by digest to GHCR with cosign
  signature, SBOM and provenance, then tag and release as the release app. Caller,
  environment and owner steps: `docs/pipelines.md`. ⚠️ Not yet run end to end (ST.1b).
- `github-app-token`: mint a GitHub App installation token in bash, masked, optionally
  limited to `contents: read|write`; replaces `actions/create-github-app-token` (ST.1b).

## [0.8.0] - 2026-12-20

### Added
- `check-dockerfile`: fail a pull request whose Dockerfiles pull a base image by tag instead of
  digest (`from-digest`), from a registry not on an allow-list (`from-registry`), by `latest`
  (`no-latest`), run as root in the final stage (`user`) or pipe a download into a shell
  (`no-pipe-to-shell`); a `baseline` file lists files with known findings (`KNOWN`, with a reason
  each) and fails when an entry is stale (`FIXED`), so it only shrinks; output `findings`. Replaces
  `hadolint/hadolint-action` for these rules and the per-repository scripts (A.11).
- `check-helm-secrets`: fail a pull request whose Helm chart Secret templates carry a literal
  value under `data:` or `stringData:` (an inline or block-scalar value with no template
  expression; rule `literal-secret-data`), scanned as text so template-wrapped documents and
  `.tpl` helpers count; the value is never printed whole; a `baseline` file lists templates with
  known findings (`KNOWN`, with a reason each) and fails when an entry is stale (`FIXED`), so it
  only shrinks; output `findings`. Replaces per-repository scripts (A.12).

## [0.7.0] - 2026-12-19

### Added
- `setup-scorecard`: install the OpenSSF Scorecard CLI by pinned sha256 from the release checksums
  file, and verify the release's signed SLSA provenance with cosign at run time (identity: the SLSA
  generic generator, source repository `ossf/scorecard`, source ref the release tag); replaces
  `ossf/scorecard-action` for callers that run Scorecard and upload the SARIF with `upload-sarif`
  without publishing to the Scorecard API (A.10).

## [0.6.0] - 2026-12-18

### Added
- `setup-crossplane`: install the Crossplane CLI by pinned sha256 from the upstream's published
  `.sha256`, as `crossplane` for both URL schemes (`crank` from `releases.crossplane.io` before
  v2.3.0, `crossplane` from `cli.crossplane.io` from v2.3.0); replaces `curl … install.sh | sh`
  in callers (A.9).
- `setup-golangci-lint`: install golangci-lint by pinned sha256 from the release checksums file;
  replaces `golangci/golangci-lint-action` (install only; no cache, no annotations) (A.9).
- `setup-kcl`: install the KCL CLI by pinned sha256 from the release checksums file; replaces
  running `kcl` from a container image pulled by tag in callers (A.9).
- `setup-actionlint`, `setup-zizmor`: install the workflow linters this repository runs on
  itself, by pinned sha256 (zizmor publishes no checksums file: its pin is GitHub's recorded
  asset digest, cross-checked with the upstream's artifact attestation); replaces unverified
  `curl` in callers (A.9).

## [0.5.0] - 2026-12-07

### Added
- `.github/workflows/go-service-pr.yaml`: the `go-service` standard, pull request side.
  Five jobs run the kind's `make` contract (`verify lint test docker-build helm-lint
  helm-test test-e2e`) with a read-only token and no secrets, using only this
  repository's actions fetched at the workflow's own commit (ADR-008 §5). Contract and
  caller: `docs/pipelines.md` (ST.1a).

## [0.4.0] - 2026-12-06

### Added
- `.github/workflows/spike-own-commit.yaml`: spike for ADR-008 §5 (ST.0). A reusable
  workflow that fetches this repository at `job.workflow_sha` and runs `setup-yq` from
  it. Not a supported interface: ST.1 removes it or turns it into the first standard.
  `.github/actionlint.yaml` ignores the `job.workflow_*` properties actionlint does not
  know yet (rhysd/actionlint#707), in that file only.

## [0.3.0] - 2026-12-05

### Added
- `attest`: vendored `actions/attest` v4.2.2; replaces `actions/attest-build-provenance`, a
  composite wrapper around it. `hack/vendor.sh` now accepts `runs.main: ./dist/...` (A.8).
- `deploy-pages`: vendored `actions/deploy-pages` v5.0.1. `actions/upload-pages-artifact` gets
  no action: `docs/migrating.md` replaces it with a `tar` step and `upload-artifact` (A.8).
- `upload-sarif`: upload one SARIF file to code scanning and wait for processing; replaces
  `github/codeql-action/upload-sarif` (A.8).

## [0.2.0] - 2026-12-05

### Added
- Adoption docs: `docs/migrating.md` (what replaces what, how to migrate safely),
  `docs/testing.md`, `docs/security-model.md`, `docs/enforcement.md` (DX.3).
- `harden-runner`: vendored `step-security/harden-runner` v2.23.0, for a per-job egress
  audit (`egress-policy: audit` only); `hack/vendor.sh` allow-lists the `step-security`
  owner (ADR-003 revision 2). Its agent download is pinned by sha256 in upstream's code but
  not signature-verified; see its README (E.1).
- `pr-comment`: comment on a pull request or update one marked comment; replaces
  `mshick/add-pr-comment` (A.7).
- `setup-preflight`, `setup-operator-sdk`, `setup-opm`, `setup-oras`, `setup-vale`: installers
  for the tools `stakater/.github` installs through `redhat-actions/openshift-tools-installer`,
  `oras-project/setup-oras` and an unverified `wget` (A.7).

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

Callers moving from the upstream actions: the vendored actions are newer majors than
most Stakater workflows use today — `checkout` v7.0.1, `upload-artifact` v7.0.2,
`download-artifact` v8.0.2, `github-script` v9.0.0 — and each README has a "Breaking
changes for callers" section. Our own replacements implement only the inputs Stakater
callers use; most READMEs list what is not supported, and the action's `inputs:` are
the complete list. Non-blocking follow-ups from the reviews are in `docs/roadmap.md`.

[Unreleased]: https://github.com/stakater/actions/compare/v0.8.0...HEAD
[0.8.0]: https://github.com/stakater/actions/releases/tag/v0.8.0
[0.7.0]: https://github.com/stakater/actions/releases/tag/v0.7.0
[0.6.0]: https://github.com/stakater/actions/releases/tag/v0.6.0
[0.5.0]: https://github.com/stakater/actions/releases/tag/v0.5.0
[0.4.0]: https://github.com/stakater/actions/releases/tag/v0.4.0
[0.3.0]: https://github.com/stakater/actions/releases/tag/v0.3.0
[0.2.0]: https://github.com/stakater/actions/releases/tag/v0.2.0
[0.1.0]: https://github.com/stakater/actions/releases/tag/v0.1.0
