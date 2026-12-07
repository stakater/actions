# ST.1b — the `go-service` release workflow, images only, on test repositories

Story: `docs/roadmap.md` ST.1b (👍 approved by the owner 2026-12-07: "start ST.1b";
scoped the same day to a thin slice: "Thin slice first"). Driver: ADR-008 §2–§3,
ADR-009 control 2, `docs/threat-model-publishing.md` (P1–P12), ADR-008 question 1
(answered: a person creates a release through the standard's release workflow).

## Why (one paragraph)

The PR side of the `go-service` standard is released (ST.1a, v0.5.0). The release side is
where the risk is: it holds registry credentials and a signing identity, and today every
Go service publishes from its own workflow, with repository code running next to the
credentials (Reloader pushes from `pull_request: closed`, with a PAT, after running its
own Makefile in the same job). The threat model says the standard may publish nothing
real until its requirements are met. This story builds the thinnest release that is
complete end to end, **images only**, and proves it on `stakater/actions-e2e`, so the
design is tested before charts (ST.1d) and binaries and the other destinations (ST.1e)
are added to it.

## Governing constraints

- ADR-008 §2: build runs repository code without credentials; verify runs without
  credentials; publish holds credentials and runs no repository code.
- ADR-008 §3 and threat model P3, P5: destinations are not inputs. The image name is
  `ghcr.io/<github.repository, lowercased>`; the host is fixed (GHCR only in this story).
- ADR-008 question 1: a maintainer dispatches the release with a version; the standard
  validates it and creates the tag, last, as the release identity.
- ADR-008 §5: every job fetches this repository at `job.workflow_sha`; in publish, first
  and into a directory artifacts cannot reach (P2).
- ADR-009 control 2 and P7: credentials live in the caller repository's `release`
  environment; its deployment policy allows only protected branches.
- ADR-004, ADR-005: verified tools (setup-oras, setup-cosign, setup-trivy), no cache.
- ADR-007: no real secret in this repository's tests. The real credentials exist only
  in `stakater/actions-e2e`'s `release` environment (owner step).
- Invariants 5 and 6: inputs and secrets reach scripts through `env:`; secrets masked,
  never on a command line (registry login with `--password-stdin`).

## Prior art

`hardened-images` (build → scan → push by digest → sign → attest, the same split);
SLSA's separation of build and publish; `docs/threat-model-publishing.md`.

## Design

### The caller (in the repository; documented in `docs/pipelines.md`)

```yaml
name: release
on:
  workflow_dispatch:
    inputs:
      version: {description: "Version to release, e.g. 2.1.0 or 2.1.0-rc.1", required: true}
concurrency: {group: release, cancel-in-progress: false}
permissions: {}
jobs:
  standard:
    permissions: {contents: read, id-token: write, packages: write, attestations: write}
    uses: stakater/actions/.github/workflows/go-service-release.yaml@<sha> # vX.Y.Z
    with:
      version: ${{ inputs.version }}
      platforms: linux/amd64,linux/arm64
      primary-variant: distroless
```

No `secrets:`. Credentials come from the caller's `release` environment, which the
publish and release jobs name (⚠️ that environment secrets of the caller reach a called
workflow's job that sets `environment:` is documented behaviour, not yet run here: the
first fixture run proves it).

### `.github/workflows/go-service-release.yaml` (`workflow_call`)

Inputs: `version` (required), `platforms` (as in the PR standard), `primary-variant`
(default `distroless`: the archive published without a suffix).

| Job | Credentials | Does |
|---|---|---|
| `prepare` | none (`contents: read`) | Validate `version` (SemVer 2.0, optional leading `v`; tag `v<version>`); refuse if the tag exists; find the highest existing tag of the same major line and require an increase (`check-semver-increased`, pre-releases allowed); refuse unless the run is on the default branch (`github.ref`). Outputs `tag`, `prerelease`. |
| `build` | none (`contents: read`) | The PR standard's image job at `github.sha`, plus `VERSION=<version>` to `make docker-build`; uploads `images` (the `*.tar` only) as an artifact. |
| `verify` | none (`contents: read`) | Downloads `images`; per archive: the image index digest (`hack`-tested script), `trivy image --input` vulnerability gate (HIGH and CRITICAL with a fix fail; the repository's `.trivyignore` is **not** honoured: ignores belong in this repository's exception list, ST.2), a CycloneDX SBOM. Outputs the digests; uploads `sboms`. |
| `publish` | `release` environment: `GHCR_TOKEN`; `id-token: write`, `packages: write`, `attestations: write` | Fetches stakater/actions first; downloads `images` and `sboms` by name into `$RUNNER_TEMP/in`; re-computes each digest and requires it to equal `verify`'s; logs in to GHCR (stdin); `oras cp --from-oci-layout <extracted dir>@<digest>` to `ghcr.io/<repo>:<tag>` (primary) and `:<tag>-<variant>`; checks the registry digest equals; `cosign sign` the digest (keyless); `cosign attest --type cyclonedx` the SBOM; `attest` build provenance pushed to the registry. Runs no repository code and does not check the repository out. |
| `release` | `release` environment: `RELEASE_APP_ID`, `RELEASE_APP_PRIVATE_KEY` | Mints an installation token with the new `github-app-token` action; creates tag `<tag>` at `github.sha` and a GitHub release (`--generate-notes`, `--prerelease` when the version has a `-`), body listing each image with its digest and the `cosign verify` command (P4). |

Order: `prepare` → `build` → `verify` → `publish` → `release`. Nothing is tagged in Git
unless publishing succeeded. `publish` signs each image right after pushing it, so a
failed run leaves at most pushed, signed images whose version has no Git tag yet; a
re-run with the same version rebuilds and re-pushes (the build is not bit-for-bit
reproducible, so the GHCR tag may move to a new digest; only this workflow can move it,
and only before the Git tag exists).

### New action: `github-app-token` (own replacement)

Replaces `actions/create-github-app-token` (used across the organisations). Bash +
`openssl`: builds the RS256 JWT, finds the installation for `github.repository`'s owner,
requests a token limited to the calling repository and to `contents: write`, masks it,
outputs `token`. A composite action has no post step, so the `release` job revokes the
token itself in a final `if: always()` step (`DELETE /installation/token`).
Added with `/add-action`: README, tests against a local fake API (key handling, wrong key,
no installation, token masked), and a real run in the fixture.

### Contract change (documented in `docs/pipelines.md`)

`make docker-build` also receives `VERSION` (without `v`). Backward compatible: a
Makefile that ignores it still builds.

### Scripts, so the logic is unit-tested

`standard/go-service/oci-digest.sh` (index digest of an OCI archive or layout; rejects a
file without `index.json` or with more than one top-level manifest) and
`standard/go-service/release-version.sh` (validate, normalise, compare against existing
tags). Each with `hack/*_test.sh` cases. The workflows call them from
`.stakater-actions/standard/go-service/`.

## Checks (red first)

- **Unit (here, `make test`):** `oci-digest_test.sh`, `release-version_test.sh`,
  `github-app-token` tests with a fake API. Written first, failing.
- **Static:** `make verify` (actionlint ignore extended to the new workflow).
- **Fixture (`stakater/actions-e2e`, release caller on `main`), positive:** dispatch
  `0.1.0`: images `ghcr.io/stakater/actions-e2e:v0.1.0` and `:v0.1.0-scratch` exist with
  the verified digests; `cosign verify` with the documented identity passes; the SBOM
  attestation and provenance verify; tag `v0.1.0` and its release exist, created by the
  app.
- **Fixture, negative, each failing for the stated reason:**
  1. version `1.2` → `prepare`: not SemVer;
  2. version `0.0.9` after `0.1.0` → `prepare`: not an increase;
  3. version `0.1.0` again → `prepare`: tag exists;
  4. dispatched from an unprotected branch → `prepare` refuses, and independently the
     environment rejects the deployment (P7: both shown);
  5. a variant built on a base with a fixable CRITICAL → `verify` gate, nothing pushed;
  6. `cosign verify` naming another source repository → fails (P4);
  7. a run without `GHCR_TOKEN` in the environment → `publish` fails before any push.
- **Not testable by a run, shown by construction:** P1 digest mismatch (unit test of the
  comparison; no way to alter an artifact between jobs without the build job's identity).

## Human steps and outward-facing actions

For `stakater/actions-e2e` (public), before the fixture's positive run (owner or admin):

1. Branch protection (or ruleset) on `main`.
2. Environment `release`: deployment branches = protected branches only; secrets
   `GHCR_TOKEN` (classic PAT, `write:packages`, from the machine account, P8),
   `RELEASE_APP_ID`, `RELEASE_APP_PRIVATE_KEY`.
3. A GitHub App "stakater-release" (contents: write; metadata: read), installed on
   `stakater/actions-e2e` only for now.
4. Tag ruleset `v*`: block update and deletion, bypass = the app only (P6); immutable
   releases on.
5. After the first publish: package `actions-e2e` → Actions access for the repository
   read-only; "inherit access" off (P6).

Merging here and the release that ships the workflow: owner authorization.

## Out of scope

Charts (OCI, gh-pages) → ST.1d. GoReleaser binaries, Docker Hub, floating tags (`:v2`),
downstream dispatch, Slack → ST.1e. Reloader itself → ST.1c. The audit of environments
and new packages (P8, P9) → ST.2/ADR-009 control 5. Running the fixture from this
repository's CI → the tracked follow-up for ST.1a's fixture. A check that each platform's binary
matches its architecture (the Reloader UBI bug) → noted for ST.1e; config `architecture`
alone would not have caught it.

## Done means

Unit tests and `make verify` green; the fixture's positive run and seven negative cases
linked in the PR with their failure reasons; `docs/pipelines.md` (release caller,
environment, owner steps, `cosign verify` command), `README.md`, `CHANGELOG.md`,
`github-app-token/README.md`; `docs/threat-model-publishing.md` statuses updated for
P1–P5, P7, P11 (built and tested), P6, P8, P9 (owner steps / audit, still open).
