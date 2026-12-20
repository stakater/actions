# stakater/actions

The **only** GitHub Actions Stakater workflows may use. Every third-party action we depended on is
replaced here by an installer, our own implementation, or a vendored copy we review and own. Workflows may also call reusable workflows from `stakater/.github`; nothing else.

Why: a third-party action runs with the workflow's token and secrets, and a tag can be moved or a
release compromised at any time. Owning the code (and pinning every tool by version + sha256) makes
every change to what runs in our CI a reviewed PR in this repo.

## Read first

`CLAUDE.md` (how this repo works), [`docs/vision.md`](docs/vision.md),
[`docs/method.md`](docs/method.md), [`docs/roadmap.md`](docs/roadmap.md) and the
decisions in [`docs/adr/`](docs/adr/). Run every check with `make verify`.

Adopting these actions: [migrating a repository](docs/migrating.md), [how they are
tested and what that does not prove](docs/testing.md), [the security model](docs/security-model.md),
and [enforcing "only `stakater/actions`"](docs/enforcement.md). Admin-only settings, with
what each means and how to do it: [owner steps](docs/owner-steps.md).

## Kinds of action

| Kind | What it is | Example |
|------|------------|---------|
| Installer (`setup-<tool>`) | Composite, bash only. Downloads a pinned version from the official release, verifies a hardcoded sha256, puts it on `PATH`. | `setup-trivy` |
| Own replacement | Composite, bash (+ `gh`, `curl`, `jq`, `git`, `docker`). Implements only the inputs/outputs our callers use. | |
| Vendored | Upstream `action.yml` + `dist/` + `LICENSE` copied at a release tag by `hack/vendor.sh`, with an `UPSTREAM` file recording repo, tag and commit. Only when the logic needs GitHub's runtime API or is too large to rewrite. | |

Each action lives in `<name>/` with an `action.yml` and a `README.md` (inputs, outputs, what it
replaces, what is intentionally not supported), and is tested by `.github/workflows/test-<name>.yaml`.

## Security rules

What enforces each rule (`make verify`, run by [`ci.yaml`](.github/workflows/ci.yaml) on every PR
and push to `main`), and what is left to review:

| Rule | Enforced by |
|---|---|
| **Only our actions.** In workflows, `uses:` only `./<name>`; inside an action file, no `uses:` at all (a composite's `./x` resolves against the caller's workspace). Tests check out the repo with plain `git`. | `hack/check-uses.sh` (parses the YAML, so quoted, flow-style and JSON forms are caught) |
| **No `${{ }}` in `run:`**; inputs and contexts through `env:`. | zizmor (workflows), shellcheck SC2296 (composite run blocks) |
| **Strict mode:** every bash run block starts with `set -euo pipefail`. | `hack/check-strict-mode.sh` |
| **Shell quality:** every composite run block passes shellcheck (bash as bash, sh as POSIX sh; other shells refused). | `hack/shellcheck-actions.sh`, actionlint for workflows |
| **Least privilege:** `permissions: {}` at the top, granted per job. | zizmor `excessive-permissions`; review |
| **Tools pinned** by version and sha256 from the upstream's published checksums; signature checked where published; defaults at least 7 days old. | each installer's test workflow (wrong checksum must fail); ⚠️ the cooldown and "from the published checksums" are checked in review, not automatically |
| **Images by digest** (`image@sha256:...`). | ⚠️ review only; `setup-buildx` refuses non-digest BuildKit images |
| **Secrets only via inputs**, masked, never echoed or on a command line. | ⚠️ review only |

## How to call

Pin the full commit SHA of a release tag, with the tag in a comment:

```yaml
- uses: stakater/actions/setup-trivy@<full commit sha> # vX.Y.Z
```

Keeping that SHA current is the calling repo's job (its own Renovate/Dependabot).

## Versioning

The whole repo is versioned together with semver tags `vX.Y.Z`; every action at a tag is released
together. A release is cut by publishing a GitHub release for the tag on `main`. Breaking a caller-used
input or output is a major bump. The routine: [`docs/releasing.md`](docs/releasing.md).

## Pinned tool versions and Renovate

Renovate ([`renovate.json`](renovate.json)) updates any version that has a marker comment on the line
directly above it, in `*/action.yml` and `.github/workflows/*.yaml`:

```yaml
inputs:
  version:
    description: trivy version to install
    # renovate: datasource=github-releases depName=aquasecurity/trivy
    default: "0.58.0"
```

- Format: `# renovate: datasource=<datasource> depName=<name> [versioning=<scheme>]`, next line
  `<key>: <version>` (any key, e.g. `default:` or `FOO_VERSION:`).
- The scripts accept the version with or without a leading `v`. Renovate strips a `v`
  from upstream tags, so after a bump the value may lose its `v`; both work.
- Renovate waits `minimumReleaseAge: 7 days` before proposing a release.
- **Renovate cannot update checksums.** Its PR bumps the version only; CI then fails on the stale
  sha256. Add the new checksums in the same PR:

  ```sh
  hack/update-checksum.sh aquasecurity/trivy v0.59.0 trivy_0.59.0_Linux-64bit.tar.gz
  ```

  It prints the sha256 GitHub recorded for the asset; cross-check it with the upstream's checksums
  file before committing.

## Adding an action

1. Get the story approved and the planning doc committed. Branch, create `<name>/action.yml` and `<name>/README.md` (and `UPSTREAM` if vendored, produced
   only by `hack/vendor.sh`).
2. Add `.github/workflows/test-<name>.yaml`: `permissions: {}`, triggered on `pull_request` for
   `<name>/**` and its own path plus `workflow_dispatch`; assert real behaviour (installers: right
   version on `ubuntu-24.04` and `ubuntu-24.04-arm`, and a bad checksum fails).
3. Run `make verify` (CI runs exactly this).
4. Add a row to the index below and a line under `Unreleased` in `CHANGELOG.md`. Open a PR
   citing the story; merge needs the checks green. ⚠️ Branch protection does not yet require an approving or code-owner review (owner step: CODEOWNERS + protection); record each review as a PR comment.

Adding an action is a story (`docs/roadmap.md`, approved first, planning doc from
`docs/planning/TEMPLATE.md`); the `/add-action` skill walks through it.

## Standard pipelines

One reusable workflow per kind of project (ADR-008); a repository keeps only a thin caller
and its `make` targets. Contract and caller files: [`docs/pipelines.md`](docs/pipelines.md).

| Kind | Pull request | Release |
|------|--------------|---------|
| `go-service` | [`go-service-pr.yaml`](.github/workflows/go-service-pr.yaml) | [`go-service-release.yaml`](.github/workflows/go-service-release.yaml) (images; ⚠️ not yet run end to end, ST.1b) |

## Actions

(#N) is the pull request that added the action.

| Action | Kind | Replaces | Description |
|--------|------|----------|-------------|
| [`attest`](attest/) | vendored | `actions/attest-build-provenance`, `actions/attest` | Build provenance attestation (A.8) |
| [`check-dockerfile`](check-dockerfile/) | own | `hadolint/hadolint-action` (in part), per-repository scripts | Fail on a Dockerfile whose FROM is not pinned by digest, is from an unapproved registry or is `latest`, that runs as root or pipes a download into a shell; shrinking baseline (A.11) |
| [`check-helm-secrets`](check-helm-secrets/) | own | per-repository scripts | Fail on a literal value under `data:`/`stringData:` in a chart's Secret templates; shrinking baseline (A.12) |
| [`check-semver-increased`](check-semver-increased/) | own | `aleoyakas/check-semver-increased-action` | Fail unless a version increased (#5) |
| [`checkout`](checkout/) | vendored | `actions/checkout` | Check out a repository (#2) |
| [`create-pull-request`](create-pull-request/) | own | `peter-evans/create-pull-request` | Commit changes to a branch and open/update a PR (#5) |
| [`deploy-pages`](deploy-pages/) | vendored | `actions/deploy-pages` | Deploy a Pages artifact to GitHub Pages (A.8) |
| [`docker-build-push`](docker-build-push/) | own | `docker/build-push-action` | buildx build/push with digest output; no cache inputs (#4) |
| [`docker-login`](docker-login/) | own | `docker/login-action` | Log in to a registry, password via stdin (#4) |
| [`download-artifact`](download-artifact/) | vendored | `actions/download-artifact` | Download a workflow artifact (#2) |
| [`ghcr-cleanup`](ghcr-cleanup/) | own | `dataaxiom/ghcr-cleanup-action` | Delete GHCR package versions by tag, safely (#5) |
| [`github-app-token`](github-app-token/) | own | `actions/create-github-app-token` | Mint a masked, scoped GitHub App installation token (ST.1b) |
| [`github-script`](github-script/) | vendored | `actions/github-script` | Run JavaScript against the GitHub API (#2) |
| [`harden-runner`](harden-runner/) | vendored | `step-security/harden-runner` | Per-job egress audit (`egress-policy: audit` only) (E.1) |
| [`helm-gh-pages`](helm-gh-pages/) | own | `stefanprodan/helm-gh-pages` | Package charts and publish to a gh-pages index (#5) |
| [`pr-comment`](pr-comment/) | own | `mshick/add-pr-comment` | Comment on a PR, or update the comment it posted (A.7) |
| [`repository-dispatch`](repository-dispatch/) | own | `peter-evans/repository-dispatch` | Send a repository_dispatch event (#5) |
| [`semver-tag`](semver-tag/) | own | `anothrNick/github-tag-action` | Compute and create the next semver tag (#5) |
| [`setup-buildx`](setup-buildx/) | own | `docker/setup-buildx-action` | docker-container builder, BuildKit pinned by digest (#4) |
| [`setup-actionlint`](setup-actionlint/) | installer | `(curl in callers)` | Install actionlint (A.9) |
| [`setup-cosign`](setup-cosign/) | installer | `sigstore/cosign-installer` | Install cosign (#6) |
| [`setup-crossplane`](setup-crossplane/) | installer | `(curl in callers)` | Install the Crossplane CLI, `crank` and `crossplane` URL schemes (A.9) |
| [`setup-go`](setup-go/) | own | `actions/setup-go` | Install Go, verified; no cache; GOTOOLCHAIN=local (#3) |
| [`setup-golangci-lint`](setup-golangci-lint/) | installer | `golangci/golangci-lint-action` | Install golangci-lint; run it yourself (A.9) |
| [`setup-goreleaser`](setup-goreleaser/) | installer | `goreleaser/goreleaser-action` | Install GoReleaser, cosign-verified (#3) |
| [`setup-helm`](setup-helm/) | installer | `azure/setup-helm` | Install Helm v3/v4 (#6) |
| [`setup-helm-unittest`](setup-helm-unittest/) | installer | `d3adb5/helm-unittest-action` | Install the helm-unittest plugin without its unverified hook (#6) |
| [`setup-kcl`](setup-kcl/) | installer | `(a container image in callers)` | Install the KCL CLI (A.9) |
| [`setup-kind`](setup-kind/) | installer | `(curl in callers)` | Install kind (#6) |
| [`setup-kubectl`](setup-kubectl/) | installer | `(curl in callers)` | Install kubectl (#6) |
| [`setup-operator-sdk`](setup-operator-sdk/) | installer | `redhat-actions/openshift-tools-installer` (`operator-sdk:`) | Install operator-sdk, PGP-verified checksums (#13) |
| [`setup-opm`](setup-opm/) | installer | `redhat-actions/openshift-tools-installer` (`opm:`) | Install opm (#13) |
| [`setup-oras`](setup-oras/) | installer | `oras-project/setup-oras` | Install oras, PGP-verified checksums (#13) |
| [`setup-preflight`](setup-preflight/) | installer | `redhat-actions/openshift-tools-installer` (`preflight:`) | Install Red Hat preflight (#13) |
| [`setup-qemu`](setup-qemu/) | own | `docker/setup-qemu-action` | Register QEMU binfmt, image pinned by digest (#4) |
| [`setup-scorecard`](setup-scorecard/) | installer | `ossf/scorecard-action` | Install the OpenSSF Scorecard CLI, cosign-verified SLSA provenance; run it and `upload-sarif` yourself (A.10) |
| [`setup-trivy`](setup-trivy/) | installer | `aquasecurity/trivy-action` | Install trivy, cosign-verified checksums (#6) |
| [`setup-vale`](setup-vale/) | installer | `(wget in callers)` | Install Vale (#13) |
| [`setup-yq`](setup-yq/) | installer | `mikefarah/yq` | Install yq (#6) |
| [`setup-zizmor`](setup-zizmor/) | installer | `(curl in callers)` | Install zizmor (A.9) |
| [`slack-notify`](slack-notify/) | own | `8398a7/action-slack` | Post a job status to a Slack webhook (#5) |
| [`upload-sarif`](upload-sarif/) | own | `github/codeql-action/upload-sarif` | Upload a SARIF file to code scanning (A.8) |
| [`upload-artifact`](upload-artifact/) | vendored | `actions/upload-artifact` | Upload a workflow artifact (#2) |

## Security

See [SECURITY.md](SECURITY.md).
