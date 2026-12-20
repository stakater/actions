# Standard pipelines

One standard per kind of project (ADR-008). A repository of that kind keeps only a thin
caller in `.github/workflows/` and exposes its build through `make` targets; everything
else (tools, order of steps, security controls) lives here and is reviewed here.

| Kind | Pull request | Release |
|---|---|---|
| `go-service` | `go-service-pr.yaml` (ST.1a) | `go-service-release.yaml` (ST.1b: images only; ⚠️ not yet run end to end) |

Other kinds follow in ST.3 and ST.4.

## `go-service`

For a Go service shipped as an image and a Helm chart (controllers such as Reloader,
operators without OLM).

### The caller

`.github/workflows/pull_request.yaml` in the repository, and nothing else for PRs:

```yaml
name: pull-request
on:
  pull_request:
concurrency:
  group: pr-${{ github.event.pull_request.number }}
  cancel-in-progress: true
permissions: {}
jobs:
  standard:
    permissions:
      contents: read
    uses: stakater/actions/.github/workflows/go-service-pr.yaml@<full sha> # vX.Y.Z
    with:
      platforms: linux/amd64,linux/arm64   # optional; this is the default
```

No `secrets:`: the PR standard uses none and declares none. Renovate keeps the SHA
current, as for the actions.

### The build contract

The repository's `Makefile` must have these targets. They run **without secrets**, with a
read-only token, from the repository root, on `ubuntu-24.04`.

| Target | Job | Must |
|---|---|---|
| `verify` | `lint` | Check that generated and formatted files are up to date (e.g. `gofmt`, `go mod tidy -diff`). |
| `lint` | `lint` | Run the linters. |
| `test` | `test` | Run unit tests. |
| `helm-lint` | `helm` | Lint the chart(s). |
| `helm-test` | `helm` | Run `helm unittest` on the chart(s). |
| `docker-build` | `image` | Build **every** image variant for `$(PLATFORMS)` and write each as an OCI archive `$(IMAGE_DIR)/<variant>.tar` (`docker buildx build --platform $(PLATFORMS) --output type=oci,dest=$(IMAGE_DIR)/<variant>.tar`). Push nothing. |
| `test-e2e` | `e2e` | Create its own kind cluster, deploy, test, and delete the cluster. |

A missing target fails the job with `make target '<t>' missing or broken (go-service
contract, docs/pipelines.md)`. `docker-build` that writes no `*.tar`, or a file that is
not an OCI archive, fails the `image` job. The release side (ST.1b) publishes exactly the
archives `docker-build` writes, so a variant built only on release does not exist.

### Tools on the runner

Installed by the standard at the versions pinned in this repository, verified by checksum:

| Job | Tools |
|---|---|
| `lint`, `test` | Go from `go.mod` (`setup-go`; `GOTOOLCHAIN=local`) |
| `helm` | `helm`, `helm-unittest` |
| `image` | Go, QEMU, buildx |
| `e2e` | Go, `helm`, `kind`, `kubectl` |

Tools the Makefile needs beyond these come from `go.mod`'s `tool` block (`go tool …`),
never from a download inside the Makefile without a checksum.

### What the standard does not do

- No caching (ADR-005), no secrets, no `pull_request_target`, no comments on the PR.
- No repository-specific steps. A need the contract cannot express is a change to this
  standard, by PR here, or an owned, expiring exception (ADR-009).
- Extras such as a label-triggered load test or docs checks are not part of the PR
  standard yet.

### Releasing (images)

A maintainer releases by dispatching the repository's `release` workflow with a version.
The standard checks it, builds, verifies, publishes and only then tags. Charts, binaries,
Docker Hub and downstream dispatch come in ST.1d and ST.1e.

`.github/workflows/release.yaml` in the repository:

```yaml
name: release
on:
  workflow_dispatch:
    inputs:
      version:
        description: Version to release, e.g. 2.1.0 or 2.1.0-rc.1
        required: true
concurrency:
  group: release
  cancel-in-progress: false
permissions: {}
jobs:
  standard:
    permissions:
      contents: read
      packages: write
      id-token: write
      attestations: write
    uses: stakater/actions/.github/workflows/go-service-release.yaml@<full sha> # vX.Y.Z
    with:
      version: ${{ inputs.version }}
      platforms: linux/amd64,linux/arm64   # optional; this is the default
      primary-variant: distroless          # optional; the archive published without a suffix
```

| Job | Holds | Does |
|---|---|---|
| `prepare` | nothing | Refuses a run not on the default branch; the version must be SemVer without build metadata, new, and greater than the last release of its major line. |
| `build` | nothing | `make docker-build PLATFORMS=… IMAGE_DIR=… VERSION=<version>` at the dispatched commit. |
| `verify` | nothing | Per archive: digest, a vulnerability gate (fixable HIGH or CRITICAL on any platform fails; the repository's `.trivyignore` is not used) and a CycloneDX SBOM. |
| `publish` | `release` environment | Re-checks every digest against `verify`, pushes by digest to `ghcr.io/<owner>/<repo>` (lowercase; not configurable), signs with cosign (keyless), attaches the SBOM, records build provenance. Runs no repository code. |
| `release` | `release` environment | Creates the Git tag at the dispatched commit and the GitHub release (pre-release if the version has a `-`), as the release GitHub App; revokes its token. |

Tags: the primary variant gets `v<version>`, every other variant `v<version>-<variant>`.

**The repository needs, before its first release** (admin steps):

1. `main` (the default branch) protected by a branch protection rule.
2. An environment `release`, deployment branches = protected branches only, with secrets
   `GHCR_TOKEN` (classic token, `write:packages`, of the machine account),
   `RELEASE_APP_ID` and `RELEASE_APP_PRIVATE_KEY` (the release GitHub App, installed on the
   repository with contents: write).
3. A tag ruleset `v*` restricting creation, update and deletion, bypass: the release App.
4. Immutable releases on.
5. After the first release: the package's Actions access read-only, not inherited from the
   repository.

Why each one exists: `docs/threat-model-publishing.md`.

**Verifying an image** (the release notes print it with the real digest):

```sh
cosign verify ghcr.io/<owner>/<repo>@<digest> \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity-regexp '^https://github\.com/stakater/actions/\.github/workflows/go-service-release\.yaml@' \
  --certificate-github-workflow-repository <owner>/<repo>
```

The identity says the go-service standard signed it; the workflow repository says which
repository it was built from (threat model P4).

### Example

`stakater/actions-e2e` is the reference repository: a minimal Go service that implements
the contract and is tested on every change to the standard.
