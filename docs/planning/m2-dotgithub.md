# M.2 — `stakater/.github` uses only `stakater/actions` (with A.7 and A.8)

Story: `docs/roadmap.md` M.2, A.7, A.8 (👍 M.2 approved by the owner 2026-12-05: "go for
M.1 … but we start with adding to stakater/.github first"; A.7's scope was corrected by
the plan review, see §Owner decisions). M.1 (Reloader) follows the first M.2 PR.

## Why (one paragraph)
`stakater/.github` holds the reusable workflows and composite actions most Stakater
repositories call (Reloader calls `pull_request_doc_qa`; reloader-enterprise also calls
`release_template`). Until they use only `stakater/actions`, no caller is clean, and the
org policy (`docs/enforcement.md`) cannot be switched on. It is also the one change that
reaches most repositories at once.

## Where we are (inventory of `stakater/.github` main, ccd16f3, 2026-12-05)

24 reusable workflows, 10 composite actions under `.github/actions/`. Counts checked
twice (the second time by the plan review).

### Third-party actions (15: 14 direct, 1 nested)

| Action | Uses | Replacement |
|---|---|---|
| actions/checkout, docker/login, docker/setup-qemu, docker/setup-buildx, docker/build-push, 8398a7/action-slack, anothrNick/github-tag-action, actions/setup-go, azure/setup-helm, actions/upload-artifact | 31, 14, 6, 6, 5, 10, 8, 8, 3, 2 | existing actions in v0.1.0 (`docs/migrating.md`) |
| mshick/add-pr-comment | 7 | **new `pr-comment`** (A.7) |
| redhat-actions/openshift-tools-installer (installs `preflight`, `operator-sdk` and `opm`) | 3 | **new `setup-preflight`, `setup-operator-sdk`, `setup-opm`** (A.7) |
| oras-project/setup-oras | 1 | **new `setup-oras`** (A.7) |
| actions/setup-python (to `pip install mike` and its plugin) | 4 | runner `python3` with `pip install --require-hashes -r <pinned requirements>` (no new action, ADR-003) |
| dawidd6/action-download-artifact (artifact from an earlier run on a branch) | 1 | inline `gh run list` to find the run, then the vendored `download-artifact` with `run-id` (keeps digest checking; no new action) |
| gaurav-nelson/github-action-markdown-link-check, nested **inside** Wandalen/wretry.action | 1 | `ghcr.io/tcort/markdown-link-check` pinned by digest, with a retry loop in bash that reproduces its file discovery (`max-depth: 3`, quiet/verbose) |
| nosborn/github-action-markdown-cli | 1 | `ghcr.io/igorshubovych/markdownlint-cli` pinned by digest |
| reviewdog/action-languagetool | 1 | owner decision (below) |
| vladopajic/go-test-coverage | 1 | its upstream image `ghcr.io/vladopajic/go-test-coverage` pinned by digest (it must still produce the `report` output the comment step reads) |
| ad-m/github-push-action **@master** | 2 | inline `git push` with the token as an HTTP header (as `create-pull-request` does) |
| actions/create-release, softprops/action-gh-release | 2, 1 | inline `gh release create` |
| jwalton/gh-find-current-pr **@master** | 1 | inline `gh pr list --head` |
| MeilCli/regex-match | 1 | inline bash `[[ =~ ]]` |
| Wandalen/wretry.action | 1 | inline retry loop |

### Self-references at `@main` (about 25)

The reusable workflows load the repository's own composite actions
(`stakater/.github/.github/actions/...@main`) and `operator_e2e.yaml` at `@main`. Three
consequences: a caller pinned to a tag still gets composite changes the moment they
merge; a PR branch cannot test its own composite changes (it calls `main`'s); and the
org's "require full-length SHA" policy would likely refuse them. ⚠️ The last point is
inferred, not tested. Some callers also call the workflows themselves at `@main`
(IPShield, UptimeGuardian, rhbk-operator), so every merge reaches them untested.

### Downloads without verification (ADR-004)

| Where | What |
|---|---|
| `pull_request_doc_qa.yaml` | `vale` by `wget`, no checksum; then `vale sync` downloads style packages |
| `pull_request_closed.yaml`, `branch_deleted.yaml` | `pip3 install mike` and `mkdocs-mermaid2-plugin`, unpinned |
| operator `vulncheck` composite | `go install govulncheck@latest` by default |
| `helm.mk` (called by workflows) | `curl … get-helm-3 \| bash` from helm's main branch; `helmify@latest` |
| `setup-kind-cluster.sh` (from `operator_e2e`) | kind by curl, no checksum |
| `docs-screenshots.mk` | `capture.sh` by curl, unpinned |
| several | BuildKit images by tag (`v0.10.6`, `v0.9.3`); go-test-coverage image by tag |

Callers' patterns that must change at the same time (from the A.4/A.5 reviews): the
JavaScript-style Slack payloads in `publish_operator_image_and_bundle.yaml`;
`cache-to: type=inline`.

## Governing constraints
ADR-002 (only our actions), ADR-003 (rewrite in shell before adding an action; add an
action only when reused or non-trivial), ADR-004 (every download verified; images by
digest), ADR-005 (no cache), ADR-006 (pin by SHA; releases), ADR-007 (tests with
negative cases).

## Design
1. **A.7 in `stakater/actions`**: `pr-comment`, `setup-preflight`, `setup-operator-sdk`,
   `setup-opm`, `setup-oras`, `setup-vale`. Every tool version callers pass today
   (`OPM_VERSION`, `OPERATOR_SDK_VERSION`, `PREFLIGHT_VERSION`, Go versions) must be
   in the checksum tables, or callers break.
2. **A.8 in `stakater/actions` (owner decision 1)**: move the 10 composite actions from
   `stakater/.github/.github/actions/` into this repository (`operator-build`,
   `operator-docker`, … and `generate-crd-api-reference`), rewritten on top of
   `stakater/actions` with tests, so `stakater/.github` pins them by SHA like any other
   action. This removes the `@main` self-references. Then release **v0.2.0**.
3. **M.2 in `stakater/.github`**, in PRs by area, each reviewable and revertible alone:
   - **doc QA** (`pull_request_doc_qa`, `pull_request_versioned_doc`, `push_versioned_doc`,
     `pull_request_closed`, `branch_deleted`, `docs-*`) first, because Reloader calls it.
     It ships with `reviewdog/action-languagetool` unchanged unless the owner has decided
     (option c below);
   - **containers** (`push_container*`, `pull_request_container_build`);
   - **operators** (`operator_*`, `publish_operator_image_and_bundle`), after A.8;
   - **release and the rest** (`release*`, `push.yaml`, `push_tekton`, `pull_request_tekton`,
     `rdlm_*`, `generate-api-reference`, `pull_request_coverage`).

   Each PR also adds `permissions: {}` defaults, moves `${{ }}` out of `run:` where it
   touches a file, replaces the unverified downloads in its area, and replaces the
   `@main` self-references in its area with SHA pins. `stakater/.github`'s own
   `push.yaml` tags every merge (`v0.0.N`), so each area PR produces a tag.
4. **M.1** (Reloader `master` and `v2`, then reloader-enterprise) starts after the doc-QA
   PR's tag; the Enterprise release path waits for the "release and the rest" PR.

**What callers see:**
- Callers pinned to a tag need a tag bump, plus a supported tool version: the
  installers accept only versions in their tables, so an `OPM_VERSION` or `GO_VERSION`
  outside the table now fails.
- Callers at `@main` get every merge immediately.
- Inputs and outputs of the reusable workflows do not change.

## Checks (red first)
- `stakater/actions`: each new action with its test workflow (amd64 + arm64 where it
  installs a binary) and negative cases asserting the reason; `make verify`.
- `stakater/.github`: it has no tests today. The first M.2 PR adds a CI job: actionlint,
  zizmor, and the `check-uses` logic, which fails on any `uses:` outside `stakater/*`
  and on any `@main`/`@master`/tag reference. Before each area PR merges, each migrated
  reusable workflow is run once from a test caller repository pinned to the PR branch:
  - `pull_request` workflows run from a PR in the test repository;
  - `push`/`release` workflows run against a scratch registry and a fork, or with
    their dry-run where one exists, never against production registries or releases.

## Human steps and outward-facing actions
- `stakater/.github` requires one approving review on `main`: the owner (or a reviewer)
  approves each PR; the agent does not merge there.
- A **test caller repository** (e.g. `stakater/actions-callers-test`) for running the
  reusable workflows before merge: the owner creates it, or authorizes the agent to.
- Cutting `stakater/actions` v0.2.0.

## Owner decisions
1. **Where the composite actions live.** (a) Move them into `stakater/actions` (A.8,
   recommended: versioned, tested, pinned like everything else). (b) Keep them in
   `stakater/.github` and pin each self-reference to a SHA of an earlier merge, which
   needs a two-step change every time a composite changes.
2. **`reviewdog/action-languagetool`** (style check in doc QA). (a) Rebuild it from a
   pinned LanguageTool container and a pinned reviewdog binary. (b) Drop it (Vale already
   checks spelling and style). (c) Keep the third-party action until decided; the doc-QA
   PR then still has one third-party action. Recommendation: (b).

## Out of scope
Migrating other product repositories (M.3); the org policy switch (SA-9822).

## Done means
- No `uses:` outside `stakater/*` and `./` anywhere in `stakater/.github`, and no
  `@main`, `@master` or tag reference among them.
- Every unverified download in the inventory is replaced.
- Each migrated workflow has run green at least once from the test caller repository.
- Reloader's doc-QA job runs on the new tag.
