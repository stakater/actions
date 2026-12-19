# Migrating a repository to `stakater/actions`

For a Stakater repository whose workflows still use third-party actions. ADR-002 says
they may use only `stakater/actions` (and reusable workflows from `stakater/.github`).

## Pin

```yaml
- uses: stakater/actions/<name>@09de04add73747101087ba9f7e566860d064b91a # v0.1.0
```

Always the full commit SHA of a release, with the tag in a comment; Renovate's
`github-actions` manager keeps both current. Release notes: `CHANGELOG.md`.

## What replaces what

| Third-party action | `stakater/actions` | What changes for the caller |
|---|---|---|
| `actions/checkout` | `checkout` (vendored v7.0.1) | read "Breaking changes for callers" in its README if you used v4/v5 |
| `actions/upload-artifact` / `download-artifact` | `upload-artifact` (v7.0.2) / `download-artifact` (v8.0.2) | same; download now fails on a digest mismatch by default |
| `actions/attest-build-provenance` | `attest` (vendored `actions/attest` v4.2.2, which the wrapper calls) | rename the action only; add `env: NODE_OPTIONS: --max-http-header-size=32768` on the step, as the wrapper did |
| `actions/deploy-pages` | `deploy-pages` (vendored v5.0.1) | none |
| `actions/upload-pages-artifact` | no action: a `run:` step, then `upload-artifact` (below) | it is a composite of exactly these two steps; see "GitHub Pages artifact" |
| `actions/github-script` | `github-script` (v9.0.0) | `require('@actions/github')` no longer works; use the provided `github` |
| `actions/setup-go` | `setup-go` | drop `cache:`, `cache-dependency-path:`, `check-latest:`; no version ranges; `GOTOOLCHAIN=local` is set |
| `goreleaser/goreleaser-action` | `setup-goreleaser`, then `run: goreleaser …` | pin a version (no `latest`); `args:` becomes the `run:` line |
| `docker/login-action` | `docker-login` | password must be one line |
| `docker/setup-qemu-action` | `setup-qemu` | |
| `docker/setup-buildx-action` | `setup-buildx` | a BuildKit image passed by tag (e.g. `driver-opts: image=moby/buildkit:v0.10.6`) is **refused**; use a digest or the default |
| `docker/build-push-action` | `docker-build-push` | **remove `cache-from`/`cache-to`** (ADR-005); secrets as plain `id=value` lines |
| `azure/setup-helm` | `setup-helm` | |
| `d3adb5/helm-unittest-action` | `setup-helm-unittest`, then `run: helm unittest <charts>` | `charts`/`flags`/`helm-version` inputs move to the `run:` line; `setup-helm` must run first |
| `mikefarah/yq` | `setup-yq`, then `run: yq …` | |
| `sigstore/cosign-installer` | `setup-cosign` | `cosign-release` becomes `version`; only versions in the table (v3.1.6 today). Reloader Enterprise pins cosign v2.4.0, so migrating moves its signing step to cosign v3 ⚠️ untested there |
| `aquasecurity/trivy-action` | `setup-trivy`, then `run: trivy …` | scan flags move to the `run:` line |
| curl-installed `kind` / `kubectl` | `setup-kind` / `setup-kubectl` | |
| `redhat-actions/openshift-tools-installer` (`preflight`, `operator-sdk`, `opm`) | `setup-preflight` / `setup-operator-sdk` / `setup-opm` | one action per tool; only versions in each table. `stakater/.github` picks preflight's certification flag by version: `--certification-project-id` below 1.15.1, `--certification-component-id` from 1.15.1 on; keep that logic |
| `oras-project/setup-oras` | `setup-oras` | default moves from oras 1.3.1 to v1.4.0; pass `version: v1.3.1` to keep it |
| wget-installed `vale` | `setup-vale`, then `run: vale …` | |
| `curl … crossplane/crossplane/master/install.sh \| sh` | `setup-crossplane`, then `run: crossplane …` | pin a version (no `current`); `XP_VERSION=v2.1.4` becomes `version: v2.1.4`; the binary is `crossplane` for every version, including the `crank` releases before v2.3.0 |
| `golangci/golangci-lint-action` | `setup-golangci-lint`, then `run: golangci-lint run …` | `version` stays; `working-directory` and `args` move to the `run:` step; `only-new-issues`, problem matchers and the action's cache are dropped (ADR-005); `setup-go` must run first |
| `kcl` run from a container image pulled by tag | `setup-kcl`, then `run: kcl …` | pin the CLI version your `kcl.mod` `edition` names; `kcl mod` dependency downloads are the caller's, not verified here |
| curl-installed `actionlint` / `zizmor` | `setup-actionlint` / `setup-zizmor`, then `run: actionlint` / `run: zizmor …` | shellcheck is the runner image's, not pinned |
| `8398a7/action-slack` | `slack-notify` | the `SLACK_WEBHOOK_URL` / `GITHUB_TOKEN` env vars become the `webhook-url` / `github-token` inputs; `custom_payload` becomes `custom-payload` and must be strict JSON (it was evaluated as JavaScript) |
| `peter-evans/repository-dispatch` | `repository-dispatch` | |
| `peter-evans/create-pull-request` | `create-pull-request` | refuses base/default/protected branches; origin must be `https://github.com/<repo>` |
| `anothrNick/github-tag-action` | `semver-tag` | env vars become inputs (`GITHUB_TOKEN` → `token`, `DEFAULT_BUMP` → `default-bump`, `WITH_V` → `with-v`, `CUSTOM_TAG` → `custom-tag`); `RELEASE_BRANCHES` dropped; `custom-tag` is always created |
| `aleoyakas/check-semver-increased-action` | `check-semver-increased` | |
| `stefanprodan/helm-gh-pages` | `helm-gh-pages` | Helm must be installed first (`setup-helm`) |
| `mshick/add-pr-comment` | `pr-comment` | drop the `GITHUB_TOKEN` env (mshick never read it); leave `token` at its default `github.token`, which is what mshick used; where the PR number came from another step (coverage), pass it as `issue` |
| `step-security/harden-runner` | `harden-runner` (vendored v2.23.0) | `egress-policy: audit` only: always set it (upstream's default is `block`, not supported here because it writes the Actions cache, ADR-005); keep it the first step; v2.24.0 can be vendored from 2026-12-09 |
| `github/codeql-action/upload-sarif` | `upload-sarif` | one file only (`sarif_file`); not inside a Scorecard job that publishes results (see the action's README) |
| `ossf/scorecard-action` | `setup-scorecard`, then `run: scorecard --repo=github.com/<owner>/<repo> --format sarif --show-details > results.sarif`, then `upload-sarif` | set `GITHUB_AUTH_TOKEN: ${{ github.token }}` and `ENABLE_SARIF: "1"` on the `run:` step; `publish_results` has no equivalent (no public score or badge; keep the action in a documented exception if you need them, see `upload-sarif`'s README); `results_file`/`results_format` become the redirect and the flag; the action's `policy.yml` is not applied unless you pass `--policy-file`; `upload-sarif` may run in the same job |
| `hadolint/hadolint-action`, or a per-repository Dockerfile check | `check-dockerfile` | five rules only (FROM by digest, approved registries, no `latest`, non-root `USER`, no `curl \| sh`); list the files with known findings in a `baseline` file with a reason each, then shrink it; hadolint's other rules have no replacement yet |
| a per-repository script that greps chart templates for hard-coded Secret values | `check-helm-secrets` | no third-party equivalent; one rule (`literal-secret-data`: a `data:`/`stringData:` entry of a `Secret` with no `{{` in its value); list the templates with known findings in a `baseline` file with a reason each, then shrink it |
| `dataaxiom/ghcr-cleanup-action` | `ghcr-cleanup` | set `owner` and `package` explicitly; **first run with `dry-run: true`** |
| `SonarSource/sonarqube-scan-action` | — none yet | decide: drop it (it runs with `continue-on-error` today) or add an installer |

Every tool installer accepts only the versions in its checksum table and fails on any
other (add the version with `/bump-tool`); `setup-go` also accepts a bare minor that
resolves within go.dev's releases. Each action's README lists its inputs, outputs, and what it deliberately does not
support. If a caller needs an input that is missing, add it here (`/add-action` or a
change to the action), never fall back to the third-party action.

## GitHub Pages artifact

`actions/upload-pages-artifact` (v5) is a `tar` step and an `upload-artifact` step. A composite
action here cannot call `upload-artifact` (ADR-002), so callers write both steps; this is the
Linux form, tested in `test-vendored.yaml` (job `pages`):

```yaml
- name: Package for Pages
  env:
    SITE: _site/ # the directory upload-pages-artifact's `path` named
  run: |
    set -euo pipefail
    tar --dereference --hard-dereference --directory "$SITE" -cvf "$RUNNER_TEMP/artifact.tar" \
      --exclude=.git --exclude=.github --exclude='.[^/]*' .
- uses: stakater/actions/upload-artifact@<sha> # vX.Y.Z
  with:
    name: github-pages
    path: ${{ runner.temp }}/artifact.tar
    retention-days: 1
    if-no-files-found: error
```

Drop `--exclude='.[^/]*'` for upstream's `include-hidden-files: true`; a different
`name` must be passed to `deploy-pages` as `artifact_name`.

## How to migrate one repository safely

1. One PR per repository (and per release line: Reloader `master` and `v2` both).
2. Replace each `uses:` from the table; apply the "what changes" column.
3. Let the PR's CI exercise every workflow the PR touches. Workflows that only run on
   `push`, `release` or `workflow_dispatch` (image publishing, chart publishing,
   cleanup) do **not** run in the PR: run them once by hand on a test branch or tag
   before merging, or merge and watch the next real run closely.
4. Anything that deletes or publishes gets a first run with `dry-run: true`:
   `ghcr-cleanup`, `create-pull-request`, `semver-tag`, `repository-dispatch`.
   `helm-gh-pages` has no dry run: test it against a fork or a scratch branch.
5. The repository is only fully clean when the reusable workflows it calls in
   `stakater/.github` are clean too (story M.2).

## Status (2026-12-05)

| Repository | Third-party actions left | Blocked by |
|---|---|---|
| stakater/Reloader (`master`, `v2`) | 18 kinds, all with a replacement | M.1 not started; `stakater/.github` `pull_request_doc_qa` (M.2) |
| the private Reloader Enterprise release repository | 14 kinds; SonarSource has no replacement | M.1; `stakater/.github` `release_template`, `pull_request_doc_qa` (M.2) |
| stakater/.github | ⚠️ not counted yet (baseline survey pending) | M.2 |
