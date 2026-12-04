# github-script

Vendored copy of [`actions/github-script`](https://github.com/actions/github-script) at `v9.0.0` (exact commit in [`UPSTREAM`](UPSTREAM)).
Replaces `actions/github-script` in Stakater workflows (SA-9916). Inputs and outputs are exactly upstream's: see
[`action.yml`](action.yml) and the upstream README for that tag. Runtime: `node24`, as upstream
declares. Only `action.yml`, `dist/` and the licence are copied; nothing here is edited by hand.

## Usage

```yaml
- uses: stakater/actions/github-script@<full commit sha of a release> # vX.Y.Z
  with:
    script: |
      return context.repo.repo
```

## Breaking changes for callers

Coming from github-script **v7** (what Stakater workflows used):

- Runs on `node24`: self-hosted runners need Actions Runner **2.327.1** or newer (GitHub-hosted runners are fine). (v8.)
- **`require('@actions/github')` fails** (v9): `@actions/github` v9 is ESM-only. Use the injected
  `getOctokit` for a second client.
- **`const getOctokit = ...` / `let getOctokit = ...` is a SyntaxError** (v9): `getOctokit` is now a
  parameter of the script function. Use it directly, or `var`.
- The user agent gains `ACTIONS_ORCHESTRATION_ID` (v9); harmless.
- Existing Stakater scripts only use `github.rest.*` and `context`, so they are unaffected.

## Network calls (review of `dist/` at v9.0.0)

- Only GitHub: `GITHUB_API_URL` (REST and GraphQL through Octokit), `GITHUB_SERVER_URL` for links.
- The caller's `script` runs with full Node.js and can reach anything; that is the caller's
  responsibility.

Review method: grep of every URL/hostname literal and endpoint env var in the bundled `dist/`, then
reading the call sites. Most URL literals are doc links in comments of bundled dependencies.
⚠️ The bundle is minified third-party code, so this is a review, not a proof.

## Updating

1. `hack/vendor.sh actions/github-script <new-tag> github-script`. It refuses a tag whose GitHub release was published less than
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
