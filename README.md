# stakater/actions

The **only** GitHub Actions Stakater workflows may use. Every third-party action we depended on is
replaced here by an installer, our own implementation, or a vendored copy we review and own
(Jira SA-9916). Workflows may also call reusable workflows from `stakater/.github`; nothing else.

Why: a third-party action runs with the workflow's token and secrets, and a tag can be moved or a
release compromised at any time. Owning the code (and pinning every tool by version + sha256) makes
every change to what runs in our CI a reviewed PR in this repo.

## Read first

`CLAUDE.md` (how this repo works), [`docs/vision.md`](docs/vision.md),
[`docs/method.md`](docs/method.md), [`docs/roadmap.md`](docs/roadmap.md) and the
decisions in [`docs/adr/`](docs/adr/). Run every check with `make verify`.

## Kinds of action

| Kind | What it is | Example |
|------|------------|---------|
| Installer (`setup-<tool>`) | Composite, bash only. Downloads a pinned version from the official release, verifies a hardcoded sha256, puts it on `PATH`. | `setup-trivy` |
| Own replacement | Composite, bash (+ `gh`, `curl`, `jq`, `git`, `docker`). Implements only the inputs/outputs our callers use. | |
| Vendored | Upstream `action.yml` + `dist/` + `LICENSE` copied at a release tag by `hack/vendor.sh`, with an `UPSTREAM` file recording repo, tag and commit. Only when the logic needs GitHub's runtime API or is too large to rewrite. | |

Each action lives in `<name>/` with an `action.yml` and a `README.md` (inputs, outputs, what it
replaces, what is intentionally not supported), and is tested by `.github/workflows/test-<name>.yaml`.

## Security rules

Enforced by [`ci.yaml`](.github/workflows/ci.yaml) on every PR and push to `main`
(actionlint, zizmor at medium+, shellcheck, and the guard below):

- **Only our actions.** No `uses:` of anything outside this repo, anywhere, including tests. Tests use
  `uses: ./<name>`; a workflow needing the repo checks it out with plain `git` (see any test workflow).
  `hack/check-uses.sh` fails the build on any non-local `uses:`.
- **No `${{ }}` in `run:`.** Pass inputs and contexts through `env:` and use `"$VAR"`. Every run block
  starts with `set -euo pipefail`.
- **Everything pinned.** Tools by version + sha256 from the upstream's published checksums; container
  images by digest (`image@sha256:...`). Default versions are at least 7 days old.
- **Secrets only via inputs**, never echoed; `::add-mask::` anything derived from one.
- **Least privilege.** Workflows set `permissions: {}` at the top and grant per job.

## How to call

Pin the full commit SHA of a release tag, with the tag in a comment:

```yaml
- uses: stakater/actions/setup-trivy@<full commit sha> # vX.Y.Z
```

Keeping that SHA current is the calling repo's job (its own Renovate/Dependabot).

## Versioning

The whole repo is versioned together with semver tags `vX.Y.Z`; every action at a tag is released
together. A release is cut by publishing a GitHub release for the tag on `main`. Breaking a caller-used
input or output is a major bump.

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
- Write the version **without** a leading `v`; a `v` on the upstream tag is stripped.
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
   citing the story; it needs an approving and a code-owner review.

Adding an action is a story (`docs/roadmap.md`, approved first, planning doc from
`docs/planning/TEMPLATE.md`); the `/add-action` skill walks through it.

## Actions

(#N) is the pull request that adds the action; the link works once it is merged.

| Action | Kind | Replaces | Description |
|--------|------|----------|-------------|
| [`check-semver-increased`](check-semver-increased/) | own | `aleoyakas/check-semver-increased-action` | Fail unless a version increased (#5) |
| [`checkout`](checkout/) | vendored | `actions/checkout` | Check out a repository (#2) |
| [`create-pull-request`](create-pull-request/) | own | `peter-evans/create-pull-request` | Commit changes to a branch and open/update a PR (#5) |
| [`docker-build-push`](docker-build-push/) | own | `docker/build-push-action` | buildx build/push with digest output; no cache inputs (#4) |
| [`docker-login`](docker-login/) | own | `docker/login-action` | Log in to a registry, password via stdin (#4) |
| [`download-artifact`](download-artifact/) | vendored | `actions/download-artifact` | Download a workflow artifact (#2) |
| [`ghcr-cleanup`](ghcr-cleanup/) | own | `dataaxiom/ghcr-cleanup-action` | Delete GHCR package versions by tag, safely (#5) |
| [`github-script`](github-script/) | vendored | `actions/github-script` | Run JavaScript against the GitHub API (#2) |
| [`helm-gh-pages`](helm-gh-pages/) | own | `stefanprodan/helm-gh-pages` | Package charts and publish to a gh-pages index (#5) |
| [`repository-dispatch`](repository-dispatch/) | own | `peter-evans/repository-dispatch` | Send a repository_dispatch event (#5) |
| [`semver-tag`](semver-tag/) | own | `anothrNick/github-tag-action` | Compute and create the next semver tag (#5) |
| [`setup-buildx`](setup-buildx/) | own | `docker/setup-buildx-action` | docker-container builder, BuildKit pinned by digest (#4) |
| [`setup-cosign`](setup-cosign/) | installer | `sigstore/cosign-installer` | Install cosign (#6) |
| [`setup-go`](setup-go/) | own | `actions/setup-go` | Install Go, verified; no cache; GOTOOLCHAIN=local (#3) |
| [`setup-goreleaser`](setup-goreleaser/) | installer | `goreleaser/goreleaser-action` | Install GoReleaser, cosign-verified (#3) |
| [`setup-helm`](setup-helm/) | installer | `azure/setup-helm` | Install Helm v3/v4 (#6) |
| [`setup-helm-unittest`](setup-helm-unittest/) | installer | `d3adb5/helm-unittest-action` | Install the helm-unittest plugin without its unverified hook (#6) |
| [`setup-kind`](setup-kind/) | installer | `(curl in callers)` | Install kind (#6) |
| [`setup-kubectl`](setup-kubectl/) | installer | `(curl in callers)` | Install kubectl (#6) |
| [`setup-qemu`](setup-qemu/) | own | `docker/setup-qemu-action` | Register QEMU binfmt, image pinned by digest (#4) |
| [`setup-trivy`](setup-trivy/) | installer | `aquasecurity/trivy-action` | Install trivy, cosign-verified checksums (#6) |
| [`setup-yq`](setup-yq/) | installer | `mikefarah/yq` | Install yq (#6) |
| [`slack-notify`](slack-notify/) | own | `8398a7/action-slack` | Post a job status to a Slack webhook (#5) |
| [`upload-artifact`](upload-artifact/) | vendored | `actions/upload-artifact` | Upload a workflow artifact (#2) |

## Security

See [SECURITY.md](SECURITY.md).
