# ST.1a — the `go-service` PR workflow, Reloader v2 PRs on it

Story: `docs/roadmap.md` ST.1a (👍 approved by the owner 2026-12-06 when ST.1 was split).
Driver: ADR-008 (one standard per kind; `go-service` first, Reloader the pilot); ST.0
proved §5 (fetch this repository at `job.workflow_sha`) for branch, tag and SHA.

## Why (one paragraph)

Reloader's PR CI is two workflows written for Reloader alone: one monolithic job (lint,
helm, unit, e2e, load test, image build), 13 third-party actions, kind and kubectl curled
without checksums, and a PR UBI image built from the last release instead of the PR
(inventory 2026-12-06, filed as tracker items). Every Go service has its own variant.
The PR side needs no secrets, so it can move to the standard now, before the release
side (ST.1b), which must first meet the publishing threat model.

## Governing constraints

- ADR-008 §1: the `go-service` build contract is `make` targets `verify lint test
  docker-build helm-lint helm-test test-e2e`, run without secrets.
- ADR-008 §4: the caller is thin: `on: pull_request`, `concurrency`, `permissions:
  contents: read`, `uses:` pinned by SHA, the declared inputs; no `secrets:`.
- ADR-008 §5 / ST.0: every job first fetches `job.workflow_repository` at
  `job.workflow_sha` with plain git into `.stakater-actions/` and uses actions from there.
- ADR-002: only local `uses:` (`./.stakater-actions/<x>`); `hack/check-uses.sh` accepts it.
- ADR-004: tools come from our installers (setup-go from `go.mod`, setup-helm,
  setup-helm-unittest, setup-kind, setup-kubectl, setup-qemu, setup-buildx), at their
  pinned defaults. ADR-005: no cache.
- Invariant 5: no `${{ }}` in `run:`; the one input is validated before use.
- Threat model P12: no `pull_request_target`; the token is read-only.
- `.github/actionlint.yaml`: the `job.workflow_*` ignore is extended to this file
  (tracked until actionlint ships rhysd/actionlint#707).

## Prior art

The ST.0 spike (`.github/workflows/spike-own-commit.yaml`), the shared Go operator
pipeline in `stakater/.github` (the one kind that already converged; ADR-008 context),
and the `make verify` contract of `hardened-images`.

## Design

`.github/workflows/go-service-pr.yaml`, `on: workflow_call`:

- **Input** `platforms` (string, default `linux/amd64,linux/arm64`): passed to
  `make docker-build` as `PLATFORMS`. Validated as a comma list of `linux/<arch>[/<v>]`.
  This is the only input: every other choice lives behind the make targets.
- **Five parallel jobs**, `ubuntu-24.04`, `permissions: contents: read`, `timeout-minutes`
  set, each starting with the same two steps:
  1. fetch this repository at `job.workflow_sha` into `$GITHUB_WORKSPACE/.stakater-actions`
     (the ST.0 step, with the same empty/malformed guard);
  2. `./.stakater-actions/checkout` with `path: src`, `persist-credentials: false`
     (the PR merge ref, the default for `pull_request`).

  Then a **contract check** (`make -C src -n <targets>`; a missing target fails with
  `::error::make target <t> missing (go-service contract, docs/pipelines.md)`), the
  installers the job needs, and the targets:

  | Job | Installers | Runs |
  |---|---|---|
  | `lint` | setup-go (`src/go.mod`) | `make verify lint` |
  | `test` | setup-go | `make test` |
  | `helm` | setup-helm, setup-helm-unittest | `make helm-lint helm-test` |
  | `image` | setup-go, setup-qemu, setup-buildx | `make docker-build PLATFORMS=… IMAGE_DIR=$RUNNER_TEMP/images`, then asserts at least one OCI archive `*.tar` in `IMAGE_DIR` |
  | `e2e` | setup-go, setup-helm, setup-kind, setup-kubectl | `make test-e2e` (the target creates its cluster) |

- **The `docker-build` contract** (fixed now so ST.1b does not change it): build every
  image variant for `$(PLATFORMS)` with buildx and write each as an OCI archive
  `$(IMAGE_DIR)/<variant>.tar` (`--output type=oci,dest=…`); push nothing. ST.1b's verify
  and publish jobs consume exactly these files.
- `docs/pipelines.md`: the kind's contract (targets, variables, what each job runs, the
  caller file), written for a team migrating a repository.
- Same-job trust note: repository code runs after our actions were fetched and could edit
  `.stakater-actions/`; the job holds no secret and a read-only token, so nothing is gained.
  ST.1b's publish job must not share a job with repository code (P1, P2).

**Reloader** (a PR to `stakater/Reloader` `v2`, after this merges and is released):
- Makefile: add `verify` (for now `fmt` check + `go mod tidy` diff), `helm-lint`,
  `helm-test`, `test-e2e` (= `e2e-ci`), and make `docker-build` honour `PLATFORMS` and
  `IMAGE_DIR` (distroless and UBI variants, UBI built from this build's binary, which
  also fixes the PR UBI build).
- Replace `pull_request.yaml` and `pull_request-helm.yaml` with one thin caller.
- Not moved in ST.1a (stay as they are, listed as exceptions for ST.2): `loadtest.yml`
  (label-triggered full load test; the quick load test that ran inside the PR job is
  dropped, the label run remains), the doc QA job (moved to its own `docs-qa.yaml` until
  the `docs` kind exists), `pr-title.yaml`, `security-scan.yaml` (ST.1b's verify job
  owns the vulnerability gate), and all push/release workflows (ST.1b/ST.1c).

Not supported: `pull_request_target`, secrets of any kind, caches, per-repository steps.

## Checks (red first)

- **Static (here):** `test-go-service-pr.yaml` called the standard from this repository;
  committed first, actionlint failed on the missing file (red). Removed before v0.5.0:
  dispatched by the release check it fails by design (this repository is not a Go
  service), and actionlint checks `go-service-pr.yaml` itself. The fixture is the test.
- **Fixture (`stakater/actions-e2e`):** a minimal Go service (one `main.go`, a unit
  test, a Dockerfile with two variants, a chart with one helm-unittest test, a
  `test-e2e` that creates a kind cluster and applies the chart) and its thin caller
  pinned to the branch here. Positive: all five jobs pass, two `.tar` archives exist.
  Negative, one PR each, must fail **for the stated reason** (read the log):
  1. a contract target removed → contract check error naming it;
  2. a failing unit test → `test` job, `go test` failure;
  3. a failing helm-unittest → `helm` job;
  4. `docker-build` writes nothing → the archive assertion;
  5. `platforms: linux/amd64;rm -rf` → input validation error;
  6. a caller adding `secrets: inherit` still has no secret visible in any job (the
     standard declares none).
- **Pilot:** a Reloader PR on the thin caller passes all five jobs.

## Human steps and outward-facing actions

- Merging here and the release that callers pin (owner authorizes).
- The Reloader PR is opened by the agent; a Reloader maintainer reviews and merges.
- Making the new check names required in Reloader's branch protection (repository admin),
  replacing the old ones.

## Out of scope

The release side, SBOM, signing, vulnerability gate, publishing, tag creation (ST.1b,
ST.1c). Label-triggered e2e and other extras (later, when a second caller needs them).
`pipeline-policy` (ST.2). Running the fixture automatically from this repository's CI
(needs a cross-repository token; tracked as a follow-up). arm64 runners for the PR jobs
(images are multi-arch through QEMU).

## Done means

The roadmap Done line; `make verify` green here; the fixture's positive and six negative
runs linked in the PR; `docs/pipelines.md`, `README.md` (standard workflows section),
`CHANGELOG.md` updated; the spike workflow kept until ST.1b replaces its role.
