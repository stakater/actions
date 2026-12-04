# download-artifact

Vendored copy of [`actions/download-artifact`](https://github.com/actions/download-artifact) at `v8.0.2` (exact commit in [`UPSTREAM`](UPSTREAM)).
Replaces `actions/download-artifact` in Stakater workflows (SA-9916). Inputs and outputs are exactly upstream's: see
[`action.yml`](action.yml) and the upstream README for that tag. Runtime: `node24`, as upstream declares.

Only `action.yml`, `dist/` and the licence are copied; nothing here is edited by hand.

## Usage

```yaml
- uses: stakater/actions/download-artifact@<commit-sha> # main
  with:
    name: my-artifact
    path: out/
```

## Network calls (review of `dist/` at v8.0.2)

- GitHub Actions results service at `ACTIONS_RESULTS_URL` to list artifacts and get a download URL;
  `GITHUB_API_URL` when `github-token`/`run-id` are used for cross-run downloads.
- **Azure Blob Storage** (`*.blob.core.windows.net`): the artifact bytes come from a short-lived signed
  URL returned by GitHub. Not a github.com host; egress allow-lists must permit it.
- The download is checked against the artifact digest GitHub reports.

Review method: grep of every URL/hostname literal and endpoint env var in the bundled `dist/`, then
reading the call sites. Most URL literals are doc links in comments of bundled dependencies. The
bundle is minified third-party code, so this is a review, not a proof.

## Updating

1. `hack/vendor.sh actions/download-artifact <new-tag> download-artifact` (refuses tags younger than 7 days; `--allow-young` only for
   an emergency security fix).
2. **Reviewers must read the `dist/` diff**, not just `UPSTREAM`: that diff is the code that runs
   with the workflow's token. Re-check the network calls above.
3. CI (`test-vendored.yaml`) re-runs `hack/vendor.sh` for every `UPSTREAM` and fails on any
   diff, so `dist/` must be byte-for-byte upstream.
