# github-script

Vendored copy of [`actions/github-script`](https://github.com/actions/github-script) at `v9.0.0` (exact commit in [`UPSTREAM`](UPSTREAM)).
Replaces `actions/github-script` in Stakater workflows (SA-9916). Inputs and outputs are exactly upstream's: see
[`action.yml`](action.yml) and the upstream README for that tag. Runtime: `node24`, as upstream declares.

Only `action.yml`, `dist/` and the licence are copied; nothing here is edited by hand.

## Usage

```yaml
- uses: stakater/actions/github-script@<commit-sha> # main
  with:
    script: |
      return context.repo.repo
```

## Network calls (review of `dist/` at v9.0.0)

Only GitHub: `GITHUB_SERVER_URL` / `GITHUB_API_URL` (github.com, api.github.com or your GHES host). (REST + GraphQL via Octokit). The user-supplied `script` runs with full Node.js and can call anything;
that is the caller's responsibility.

v9 breaking change vs v7/v8 (what Stakater callers used): `require('@actions/github')` no longer works in
scripts; use the injected `getOctokit`. Scripts that only use `github.rest.*` and `context` are unaffected.

Review method: grep of every URL/hostname literal and endpoint env var in the bundled `dist/`, then
reading the call sites. Most URL literals are doc links in comments of bundled dependencies. The
bundle is minified third-party code, so this is a review, not a proof.

## Updating

1. `hack/vendor.sh actions/github-script <new-tag> github-script` (refuses tags younger than 7 days; `--allow-young` only for
   an emergency security fix).
2. **Reviewers must read the `dist/` diff**, not just `UPSTREAM`: that diff is the code that runs
   with the workflow's token. Re-check the network calls above.
3. CI (`test-vendored.yaml`) re-runs `hack/vendor.sh` for every `UPSTREAM` and fails on any
   diff, so `dist/` must be byte-for-byte upstream.
