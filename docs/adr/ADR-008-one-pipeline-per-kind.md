# ADR-008: One standard pipeline per kind of project

- **Status:** Proposed (direction set by the owner on 2026-12-05: "there should be exactly
  one way of achieving something and everyone has to follow it")
- **Date:** 2026-12-05
- **References:** the survey `docs/evidence/ci-survey-2026-12-05.md`; the shared Go operator
  pipeline in `stakater/.github` (the one kind that already converges); GitHub reusable
  workflows; the `make verify` contract of `hardened-images`.

## Context
122 active repositories have CI. Only 40% of their workflow files call shared workflows;
the rest are written per repository. The same job is done many ways: at least 6
pipelines for operators, 9 for 9 Go services, 5 for publishing a chart, 5 tag-bump tools,
3 Slack actions. Two Go services fake operator steps (`make bundle` stubs) because no
service pipeline exists. Only 2 repositories sign images or ship SBOMs. Auditing CI means
reading 122 repositories, and a fix has to be made 122 times.

## Decision

### 1. A small set of kinds, one pipeline each
Each kind has exactly one PR workflow and one release workflow, in this repository under
`.github/workflows/`, released with the actions (ADR-006):

| Kind | PR workflow | Release workflow (tag `vX.Y.Z`) | `make` contract |
|---|---|---|---|
| `go-operator` (OLM bundle and catalog) | `go-operator-pr.yaml` | `go-operator-release.yaml` | `verify lint test docker-build bundle catalog-build test-e2e`; release: `docker-push bundle-push catalog-push` (+ `helm-release` if it ships a chart) |
| `go-service` (image and Helm chart; controllers such as Reloader; operators without OLM) | `go-service-pr.yaml` | `go-service-release.yaml` | `verify lint test docker-build helm-lint helm-test test-e2e`; release: `docker-push helm-release` |
| `go-cli` (binaries; libraries use only the PR side) | `go-cli-pr.yaml` | `go-cli-release.yaml` | `verify lint test`; release via goreleaser config in the repository |
| `helm-chart` | `helm-chart-pr.yaml` | `helm-chart-release.yaml` | `helm-lint helm-test test-e2e`; release: `helm-release` |
| `node-app` (frontend image and chart) | `node-app-pr.yaml` | `node-app-release.yaml` | `lint typecheck test docker-build`; release: `docker-push helm-release` |
| `container-image` | `container-image-pr.yaml` | `container-image-release.yaml` | `lint docker-build`; release: `docker-push` |
| `docs` (mkdocs; `versioned: true` uses mike) | `docs-pr.yaml` | `docs-release.yaml` | `docs-lint docs-build`; release: `docs-publish` |
| `terraform` (root config: plan/apply; module: validate/tag) | `terraform-pr.yaml` | `terraform-apply.yaml` | `fmt validate plan`; apply: `apply` |

Not a kind (yet): AsciiDoc documents, GitOps lint, component monorepos, and one-off
platforms and tooling (including the shared-workflow repositories themselves). They keep
their pipelines as **exceptions** (ADR-009) until a kind fits them; each exception has an
owner and a date.

### 2. A repository holds thin callers only
A repository's `.github/workflows/` contains only files that call its kind's standard
workflows by full SHA, passing only the inputs those workflows declare. No `run:` steps,
no other `uses:`. Everything specific to the project is behind the `make` targets of its
kind; the standard workflow never changes per repository.

### 3. The same rules for every kind
- **Images:** multi-arch, pushed to GHCR (`ghcr.io/stakater/...`), signed (cosign keyless),
  with an SBOM and provenance attached, and gated on fixable HIGH/CRITICAL
  vulnerabilities (trivy; govulncheck for Go).
- **Versioning:** a release is a `vX.Y.Z` tag; one mechanism creates it
  (`stakater/actions/semver-tag`). Release lines (Reloader v1/v2) are tag patterns.
- **Go version:** from `go.mod` only.
- **Notifications:** `stakater/actions/slack-notify` only.
- **Secrets:** one naming scheme, written down with the first standard workflow (story
  ST.1, `docs/pipelines.md`); nothing passes `secrets: inherit`.
- **Tokens:** `permissions: {}` at the top, least privilege per job; no
  `pull_request_target` except where a standard workflow defines it.
- **No caching** (ADR-005).

## Consequences
- \+ One audit point: CI is the workflows in this repository plus each repository's
  `make` targets.
- \+ A fix or a security control (signing, SBOM, a scanner) lands once and reaches every
  repository of that kind with its next pin bump.
- \+ The two services stop faking operator steps.
- − Repositories must change: Makefile targets, thin callers, image registry, chart
  publishing. Large migration (ADR-009 order).
- − A project that needs something new changes the standard (a PR here, reviewed), not
  its own workflow. Slower for one team, by design.
- − No caching makes builds slower; accepted (ADR-005).

## Open questions (owner decisions)
1. **Docker Hub.** Reloader, Forecastle and IngressMonitorController publish there for
   their users. GHCR only (with a deprecation notice), or GHCR plus a mirror to Docker
   Hub as part of the standard?
2. **Chart publishing.** OCI on GHCR only, or also the gh-pages Helm repository that
   Reloader's users install from today?
3. **Tag creation.** On every merge to the default branch (patch by default, markers for
   minor/major), or by a person through a release workflow?
4. **Sunset date** for `stakater/.github` CI workflows and `stakater-ab/.github`.
