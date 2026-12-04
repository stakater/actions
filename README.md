# stakater/actions

The **only** GitHub Actions Stakater workflows may use. Every third-party action we depended on is
replaced here by an installer, our own implementation, or a vendored copy we review and own
(Jira SA-9916). Workflows may also call reusable workflows from `stakater/.github`; nothing else.

Why: a third-party action runs with the workflow's token and secrets, and a tag can be moved or a
release compromised at any time. Owning the code (and pinning every tool by version + sha256) makes
every change to what runs in our CI a reviewed PR in this repo.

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

1. Branch, create `<name>/action.yml` and `<name>/README.md` (and `UPSTREAM` if vendored, produced
   only by `hack/vendor.sh`).
2. Add `.github/workflows/test-<name>.yaml`: `permissions: {}`, triggered on `pull_request` for
   `<name>/**` and its own path plus `workflow_dispatch`; assert real behaviour (installers: right
   version on `ubuntu-24.04` and `ubuntu-24.04-arm`, and a bad checksum fails).
3. Run `actionlint`, `zizmor --min-severity medium .`, `hack/shellcheck-actions.sh` and
   `hack/check-uses.sh` locally.
4. Add a row to the index below. Open a PR; it needs an approving and a code-owner review.

## Actions

| Action | Kind | Replaces | Description |
|--------|------|----------|-------------|
| _(none yet)_ | | | |

## Security

See [SECURITY.md](SECURITY.md).
