# ADR-008: One standard pipeline per kind of project

- **Status:** Proposed (direction set by the owner on 2026-12-05: "there should be exactly
  one way of achieving something and everyone has to follow it")
- **Date:** 2026-12-05
- **References:** the survey `docs/evidence/ci-survey-2026-12-05.md`; the shared Go operator
  pipeline in `stakater/.github` (the one kind that already converges); GitHub reusable
  workflows; the `make verify` contract of `hardened-images`.

## Context
122 active repositories have CI. About half of the workflow files call shared workflows;
the rest are written per repository. The same job is done many ways (at least 6
pipelines for operators, about one per Go service, 5 ways to publish a chart, 5 tag-bump
tools, 3 Slack actions). Some services fake operator steps because no service pipeline
exists. Few repositories sign images or ship SBOMs. Auditing CI means reading every
repository, and a fix has to be made in each.

The owner's scope (2026-12-05): standardize **how** pipelines run (the actions, the
steps, the security controls), **not where artifacts are published**. Publishing
destinations stay as they are today.

## Decision

### 1. A small set of kinds, one standard each
Each kind has one set of standard reusable workflows in this repository under
`.github/workflows/`, released with the actions (ADR-006): a **PR** workflow and a
**release** workflow, plus, only where the kind needs them, standard **extras** (label-
triggered e2e, docs preview and cleanup, OperatorHub/Red Hat certification, PR-title
check, downstream dispatch). An extra is part of the kind's standard, never written per
repository.

| Kind | Build contract (`make`, run without secrets) | Standard extras |
|---|---|---|
| `go-operator` (OLM bundle and catalog) | `verify lint test docker-build bundle catalog-build test-e2e` | e2e on kind by label; OperatorHub/Red Hat certification |
| `go-service` (image and Helm chart; controllers such as Reloader; operators without OLM) | `verify lint test docker-build helm-lint helm-test test-e2e` | e2e by label; downstream dispatch |
| `go-cli` (binaries; libraries use only the PR side) | `verify lint test`; release builds through the repository's goreleaser config | — |
| `helm-chart` | `helm-lint helm-test test-e2e` | — |
| `node-app` (frontend image and chart) | `lint typecheck test docker-build` | — |
| `container-image` | `lint docker-build` | Red Hat container certification |
| `docs` (mkdocs; `versioned: true` uses mike) | none required: the standard runs the doc tools itself | preview and cleanup |
| `terraform-root` (plan on PR, apply on dispatch) and `terraform-module` (validate, tag) | `fmt validate plan` / `fmt validate` | — |

Not a kind (yet): AsciiDoc documents, GitOps lint, component monorepos, and one-off
platforms and tooling (including the shared-workflow repositories themselves). They keep
their pipelines as **exceptions** (ADR-009) until a kind fits them; each exception has an
owner and a date.

### 2. Build and publish are separate; the standard owns everything that needs a secret
`make` targets **build and test only**, in a build job with a read-only token and no
publishing credentials (scoped read-only credentials are passed only where a build needs
them, for example private Go modules or authenticated base images). They produce
artifacts in a known directory: a multi-platform OCI image layout (buildx
`--output type=oci`), packaged charts, bundles, binaries; these are uploaded as workflow
artifacts.

Separate jobs, on fresh runners, take over from there: one verifies the artifacts
(SBOM, provenance, vulnerability gate) without credentials, and one publishes the verified
digest and signs it, holding the credentials. Repository code never runs in a job that
holds credentials. The requirements for this, from the threat model, are in
`docs/threat-model-publishing.md` (P1–P10); the standard does not publish anything real
until they are met (ST.1).

### 3. Publishing destinations are declared, not standardized
Each repository declares where its artifacts go, as inputs of its thin caller: image
destinations (GHCR, Docker Hub, both), chart destinations (OCI on GHCR, the gh-pages Helm
repository, both), image variants (for example a UBI variant), platforms (including
`linux/arm`). The standard publishes to exactly those, the same way for every repository.

Destinations are chosen **from an allow-list in the standard**, not as free-form hosts:
each allowed destination is bound to its own credential (GHCR to the GHCR credential,
Docker Hub to the Docker Hub credential), so a repository cannot point a credential at a
host it controls. Image and chart names are bound to the calling repository (threat model P3), so a
repository cannot publish under another repository's name.

Publishing credentials reach the publish job through its `environment:` (ADR-009 control
2); only non-publishing values go through the caller's explicit `secrets:` mapping. Never
`secrets: inherit`. Every caller input is treated as untrusted (passed through `env:`,
validated), never interpolated into a script.

### 4. A repository holds thin callers only
A thin caller contains only: `on:` (exactly the triggers the kind documents; anything
else, such as an undocumented `pull_request_target` or `workflow_dispatch`, is
rejected), `concurrency:`,
`permissions:` on the calling job (exactly what the standard documents for that workflow;
a called workflow cannot raise them), the `uses:` of a standard workflow pinned by full
SHA, the inputs the standard declares, and an explicit `secrets:` mapping. No `run:`
steps, no other `uses:`, no job-level `if:` beyond what the kind documents.

### 5. How the standard workflows use this repository's actions
Inside a reusable workflow called from another repository, `uses: ./x` resolves against
the **caller's** checkout, so it cannot be used. Each standard job therefore fetches this
repository with a plain `git fetch` (no checkout action, which would itself be a pinned
reference) at `job.workflow_sha` from `job.workflow_repository` (GitHub's contexts for
"the workflow file that defines the current job", which for a reusable workflow is that
file), into a private path, and calls the actions from there by local path. The workflow
and its actions always come from the same reviewed commit, with no self-pinning across
releases.

**Proven (spike ST.0, 2026-12-06)** for all three ways a caller can reference a standard
workflow: a branch (`@feat/st0-own-commit`), a release tag (`@v0.4.0`) and a full
commit SHA (`@804e402… # v0.4.0`, the form callers use). Called from a public caller in
`stakater` and a private caller in `stakater-ab` (`actions-e2e` in each): in every run
`job.workflow_repository` was `stakater/actions`, `job.workflow_sha` was the called
commit (branch head `ec12142`; `804e402` for the tag and the SHA), never the caller's;
the plain-git fetch checked out exactly that SHA, and `setup-yq` ran from it. Public
runs: [branch](https://github.com/stakater/actions-e2e/actions/runs/47699401498),
[tag](https://github.com/stakater/actions-e2e/actions/runs/47700777360),
[SHA](https://github.com/stakater/actions-e2e/actions/runs/47700879562); the
`stakater-ab` runs are private. The contexts reach the script through step `env:`.
The fallback (pinning `stakater/actions/<x>@<sha of the previous release>`) is not needed.

actionlint v1.7.12 does not know the `job.workflow_*` properties (rhysd/actionlint#707,
open); `.github/actionlint.yaml` ignores exactly those names in each standard workflow
until a release has the fix.

### 6. The same rules for every kind
- **Versioning:** a release is a tag matching the kind's documented pattern (`vX.Y.Z`,
  with pre-releases such as `v2.0.0-beta.1`; a repository with several products in one,
  such as Reloader's app and chart, uses documented prefixes). One mechanism creates tags
  (`stakater/actions/semver-tag`).
- **Go version:** from `go.mod` only.
- **Notifications:** `stakater/actions/slack-notify` only.
- **Secrets:** one naming scheme, written with ST.1 (`docs/pipelines.md`).
- **Tokens:** `permissions: {}` at the top, least privilege per job.
- **No caching** (ADR-005).
- **Signing identity:** images are signed by the standard workflow's identity in this
  repository; the verify command is documented with ST.1.

## Consequences
- \+ One audit point: CI is the workflows in this repository plus each repository's build
  targets, which hold no secrets.
- \+ A fix or a security control lands once and reaches every repository of that kind
  with its next pin bump. Nothing changes for the users of the artifacts.
- − Repositories change: Makefile targets that build without pushing, thin callers.
- − A project that needs something new changes the standard (a reviewed PR here), not its
  own workflow. Slower for one team, by design.
- − No caching makes builds slower; accepted (ADR-005).
- − Downstream consumers that build from a repository's source (for example a release
  pipeline rebuilding Reloader's tag) depend on its Makefile and Dockerfile; renames need
  coordination.

## Open questions (owner decisions)
1. ~~**Tag creation.**~~ Answered by the owner 2026-12-06: **by a person, through the
   standard's release workflow.** A maintainer dispatches it with a version; the standard
   checks it (semver, greater than the line's last release, prerelease if it has a `-`),
   creates the tag with the release identity, and publishes. Fits hand-chosen versions,
   prereleases and several maintained lines. Built in ST.1b.
2. **Sunset date** for the CI workflows in `stakater/.github` (its other contents stay).
