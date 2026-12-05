# M.2 — `stakater/.github` uses only `stakater/actions` (with A.7, the actions it needs)

Story: `docs/roadmap.md` M.2 and A.7 (👍 Approved by the owner 2026-12-05: "go for M.1 …
but we start with adding to stakater/.github first"). M.1 (Reloader) follows M.2.

## Why (one paragraph)
`stakater/.github` holds the reusable workflows and composite actions most Stakater
repositories call (Reloader calls `pull_request_doc_qa`; reloader-enterprise also calls
`release_template`). Until they use only `stakater/actions`, no caller is clean, and the
org policy (`docs/enforcement.md`) cannot be switched on. It is also the one change that
reaches most repositories at once.

## Where we are (inventory of `stakater/.github` main, ccd16f3, 2026-12-05)
24 reusable workflows, 10 composite actions under `.github/actions/`. Third-party actions:

| Action | Uses | Replacement |
|---|---|---|
| actions/checkout, docker/login, docker/setup-qemu, docker/setup-buildx, docker/build-push, 8398a7/action-slack, anothrNick/github-tag-action, actions/setup-go, azure/setup-helm, actions/upload-artifact | 31, 14, 6, 6, 5, 10, 8, 8, 3, 2 | existing actions in v0.1.0 (`docs/migrating.md`) |
| mshick/add-pr-comment | 7 | **new `pr-comment`** (A.7) |
| actions/setup-python (to `pip install mike`) | 4 | **new `setup-uv`** installer (A.7); `uv tool install mike==<pinned>` |
| redhat-actions/openshift-tools-installer (installs `preflight` only) | 3 | **new `setup-preflight`** installer (A.7) |
| oras-project/setup-oras | 1 | **new `setup-oras`** installer (A.7) |
| dawidd6/action-download-artifact (artifact from an earlier run on a branch) | 1 | **new `download-run-artifact`** (A.7), `gh run list` + `gh run download` |
| vale (curl/wget, **no checksum**) in `pull_request_doc_qa` | 1 | **new `setup-vale`** installer (A.7) |
| gaurav-nelson/github-action-markdown-link-check, nested **inside** Wandalen/wretry.action | 1 | markdown-link-check container image pinned by digest, with a retry loop in bash |
| nosborn/github-action-markdown-cli | 1 | markdownlint-cli container image pinned by digest |
| reviewdog/action-languagetool | 1 | **owner decision** (below) |
| vladopajic/go-test-coverage | 1 | `go run github.com/vladopajic/go-test-coverage/v2@<pinned>` (Go checksum database verifies the module) |
| ad-m/github-push-action | 2 | inline `git push` with the token as an HTTP header (as `create-pull-request` does) |
| actions/create-release, softprops/action-gh-release | 2, 1 | inline `gh release create` |
| jwalton/gh-find-current-pr | 1 | inline `gh pr list --head` |
| MeilCli/regex-match | 1 | inline bash `[[ =~ ]]` |
| Wandalen/wretry.action | 1 | inline retry loop |

Callers' patterns that must change at the same time (from the A.4/A.5 reviews): the
JavaScript-style Slack payloads in `publish_operator_image_and_bundle.yaml`; BuildKit
`v0.10.6`/`v0.9.3` passed by tag; `cache-to: type=inline`; `DOCKER_SECRETS` format.

## Governing constraints
ADR-002 (only our actions), ADR-003 (rewrite in shell before adding an action; add an
action only when reused or non-trivial), ADR-004 (every download verified; container
images by digest), ADR-005 (no cache), ADR-007 (tests with negative cases).

## Design
1. **A.7 in `stakater/actions`**: `pr-comment`, `download-run-artifact`, `setup-uv`,
   `setup-preflight`, `setup-oras`, `setup-vale`, following `/add-action`; then release
   **v0.2.0** (`docs/releasing.md`).
2. **M.2 in `stakater/.github`**, in PRs by area so each can be reviewed and reverted
   alone:
   - **doc QA** (`pull_request_doc_qa`, `pull_request_versioned_doc`, `push_versioned_doc`,
     `pull_request_closed`, `branch_deleted`, `docs-*`) — first, because Reloader calls it;
   - **containers** (`push_container*`, `pull_request_container_build`);
   - **operators** (`operator_*`, `publish_operator_image_and_bundle`, the 10 composite
     actions under `.github/actions/`);
   - **release and the rest** (`release*`, `push.yaml`, `push_tekton`, `pull_request_tekton`,
     `rdlm_*`, `generate-api-reference`, `pull_request_coverage`).
   Each PR also adds `permissions: {}` defaults and moves `${{ }}` out of `run:` where it
   touches a file. Then `stakater/.github` cuts its next `v0.0.N` tag.
3. **M.1** (Reloader `master` and `v2`, then reloader-enterprise) after that tag.

Not changing: the reusable workflows' inputs and outputs, so callers need only a tag bump.

## Checks (red first)
- `stakater/actions`: each new action with its test workflow (amd64 + arm64 where it
  installs a binary) and negative cases asserting the reason; `make verify`.
- `stakater/.github`: it has no tests today. Each PR adds a guard step in its own CI
  (the `hack/check-uses.sh` logic) that fails on any `uses:` outside `stakater/*` in the
  files it migrated, runs actionlint and zizmor, and runs each migrated workflow at
  least once (via a caller test repository or `workflow_dispatch`) before merge.

## Human steps and outward-facing actions
- `stakater/.github` requires one approving review on `main`: the owner (or a reviewer)
  approves each PR; the agent does not merge there.
- Cutting `stakater/actions` v0.2.0 and the next `stakater/.github` tag.
- **Owner decision — `reviewdog/action-languagetool`** (style check in doc QA): (a) keep
  it, replaced by a pinned LanguageTool container plus a pinned reviewdog binary; (b)
  drop it (Vale already checks spelling and style); (c) keep the third-party action
  until decided. Recommendation: (b).

## Out of scope
Migrating other product repositories (M.3); the org policy switch (SA-9822).

## Done means
No `uses:` outside `stakater/*` and `./` anywhere in `stakater/.github`; each migrated
workflow has run green at least once; a `stakater/.github` tag is cut; Reloader's
doc-QA job runs on it.
