# checkout

Vendored copy of [`actions/checkout`](https://github.com/actions/checkout) at `v7.0.1` (exact commit in [`UPSTREAM`](UPSTREAM)).
Replaces `actions/checkout` in Stakater workflows (SA-9916). Inputs and outputs are exactly upstream's: see
[`action.yml`](action.yml) and the upstream README for that tag. Runtime: `node24`, as upstream
declares. Only `action.yml`, `dist/` and the licence are copied; nothing here is edited by hand.

## Usage

```yaml
- uses: stakater/actions/checkout@<full commit sha of a release> # vX.Y.Z
  with:
    persist-credentials: false
```

## Breaking changes for callers

Coming from checkout **v5** (what Stakater workflows used; also v4 in one place):

- **Credentials move out of `.git/config`** (v6): with `persist-credentials: true` (the default) the
  token is written to `$RUNNER_TEMP/git-credentials-<uuid>.config` and pulled in with
  `includeIf.gitdir:<repo>/.git.path`. Scripts that grep `.git/config` for `extraheader` to find or
  strip the token no longer see it there; `git config --get-regexp extraheader` run inside the repo
  still does. Docker container steps see it under `/github/runner_temp`.
- **`allow-unsafe-pr-checkout`** (v7.0.0, backported to v6.1.0; marked BREAKING upstream): under `pull_request_target` or
  `workflow_run`, checking out a fork PR's code now fails unless `allow-unsafe-pr-checkout: true`.
  See https://gh.io/securely-using-pull_request_target before setting it.
- Runs on `node24`: self-hosted runners need Actions Runner **2.327.1** or newer (GitHub-hosted runners are fine). (v5 already required this.)
- Bundle is ESM (v7); transparent to callers.

### Why v7.0.1 and not v6.1.0

v7.0.1 contains upstream fix #2530 ("escape values passed to --unset", in its `git config --unset`
calls); v6.1.0 does not. Its inputs, their defaults, its outputs
and its runtime are identical to v6.1.0's (checked by diffing the two `action.yml` files), so callers
coming from v5 see the same changes either way. Both were released on 2026-07-20.

## Network calls (review of `dist/` at v7.0.1)

- git over HTTPS to `GITHUB_SERVER_URL` (github.com or your GHES host); over SSH to the same host when
  `ssh-key` is set (`ssh-known-hosts` / `ssh-strict` control host keys).
- REST API (`GITHUB_API_URL`) for the default branch and, when git is missing or older than 2.18,
  the repository archive: `GET /repos/{o}/{r}/tarball|zipball/{ref}`, which redirects to
  **`codeload.github.com`**.
- `submodules: true|recursive`: git fetches every URL in the repository's `.gitmodules`, which can be
  **any host**.
- `lfs: true`: `git lfs fetch` from the repository's LFS endpoint (GitHub's LFS storage by default, or
  whatever `.lfsconfig` names: **any host**).
- No other hosts from the action's own code.

Review method: grep of every URL/hostname literal and endpoint env var in the bundled `dist/`, then
reading the call sites. Most URL literals are doc links in comments of bundled dependencies.
⚠️ The bundle is minified third-party code, so this is a review, not a proof.

## Updating

1. `hack/vendor.sh actions/checkout <new-tag> checkout`. It refuses a tag whose GitHub release was published less than
   7 days ago, or that has no release, unless `--allow-young "<reason>"` (only with the owner's
   approval, for a security fix; the reason is written to `UPSTREAM`, and CI skips the age check only
   for an `UPSTREAM` that carries it). It refuses a tag that moved since it was vendored here unless
   `--retag "<reason>"` (also written to `UPSTREAM`) after reviewing why it moved.
   ⚠️ Residual trust: the release date comes from GitHub's API, not the tagger, but an old release's
   tag can be force-moved to new code, and the moved-tag check only catches that for a tag already
   in `UPSTREAM`. On a first vendor of a tag, the diff review below is the only control.
2. **Reviewers must read the `dist/` diff**, not just `UPSTREAM`: that diff is the code that runs
   with the workflow's token. Re-check the network calls above.
3. CI (`test-vendored.yaml`, every PR and weekly) runs `hack/verify-vendored.sh`: it re-vendors every
   `UPSTREAM`, fails on any difference (ignored files included) or a moved tag, and re-checks the
   cooldown, so `dist/` must be byte-for-byte upstream.
