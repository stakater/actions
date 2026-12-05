# deploy-pages

Vendored copy of [`actions/deploy-pages`](https://github.com/actions/deploy-pages) at `v5.0.1` (exact commit in [`UPSTREAM`](UPSTREAM)).
Replaces `actions/deploy-pages` in Stakater workflows. Inputs and outputs are exactly upstream's:
see [`action.yml`](action.yml) and the upstream README for that tag. Runtime: `node24`, as upstream
declares. Only `action.yml`, `dist/` and the licence are copied; nothing here is edited by hand.

`actions/upload-pages-artifact`, which produces the artifact this deploys, has **no** action here:
it is a composite of a `tar` step and `upload-artifact`, and a composite here cannot call another
action (ADR-002). `docs/migrating.md`, "GitHub Pages artifact", has the two steps.

## Usage

```yaml
deploy:
  permissions:
    pages: write
    id-token: write
  environment:
    name: github-pages
    url: ${{ steps.deploy.outputs.page_url }}
  steps:
    - id: deploy
      uses: stakater/actions/deploy-pages@<full commit sha of a release> # vX.Y.Z
```

## Breaking changes for callers

Coming from `actions/deploy-pages` v5.0.1: none (same version).

## Network calls (review of `dist/` at v5.0.1)

- The OIDC token endpoint at `ACTIONS_ID_TOKEN_REQUEST_URL` (runner-provided); the token goes to
  the Pages API, which checks it.
- The GitHub API (`GITHUB_API_URL`): Pages deployment create, status polling, cancel; the
  artifact is looked up by name through the Actions results service (`ACTIONS_RESULTS_URL`).
- `githubstatus.com` appears only in error messages; `*.blob.core.windows.net` only in
  comments of the bundled Azure SDK (the artifact client).

Review method: grep of every URL literal in the bundled `dist/index.js`, then reading the call
sites. No `child_process`. ⚠️ The bundle is minified third-party code, so this is a review, not a
proof.

## Tests

`test-vendored.yaml`: `hack/verify-vendored.sh` proves the files equal upstream and the release
passed the 7-day cooldown; the `pages` job (amd64, arm64) runs the Pages-artifact recipe from
`docs/migrating.md`, checks the archive, uploads it, then runs this action without `id-token: write`
and checks it fails with `Ensure GITHUB_TOKEN has permission "id-token: write".`
⚠️ A real deploy is not tested: this repository has no Pages site (enabling one is an owner
setting). The first real run is a caller's (stakater/hardened-images `site.yaml`).

## Updating

`/revendor`: `hack/vendor.sh actions/deploy-pages <new-tag> deploy-pages`, then review the `dist/`
diff and the network calls above. CI re-vendors on every PR and fails on any difference.
