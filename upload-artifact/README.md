# upload-artifact

Vendored copy of [`actions/upload-artifact`](https://github.com/actions/upload-artifact) at `v7.0.2` (exact commit in [`UPSTREAM`](UPSTREAM)).
Replaces `actions/upload-artifact` in Stakater workflows (SA-9916). Inputs and outputs are exactly upstream's: see
[`action.yml`](action.yml) and the upstream README for that tag. Runtime: `node24`, as upstream declares.

Only `action.yml`, `dist/` and the licence are copied; nothing here is edited by hand.

## Usage

```yaml
- uses: stakater/actions/upload-artifact@<commit-sha> # main
  with:
    name: my-artifact
    path: out/
```

## Network calls (review of `dist/` at v7.0.2)

- GitHub Actions results service at `ACTIONS_RESULTS_URL` (runner-provided, GitHub-owned) to create/finalize the artifact.
- **Azure Blob Storage** (`*.blob.core.windows.net`): the artifact bytes are uploaded to a short-lived
  signed URL that the results service returns. This is GitHub's own artifact backend, but it is not a
  github.com host; egress allow-lists must permit it.
- `dist/merge/` (upstream's `upload-artifact/merge` sub-action) is copied because `dist/` is copied
  whole; it is not exposed here (no `merge/action.yml`).

Review method: grep of every URL/hostname literal and endpoint env var in the bundled `dist/`, then
reading the call sites. Most URL literals are doc links in comments of bundled dependencies. The
bundle is minified third-party code, so this is a review, not a proof.

## Updating

1. `hack/vendor.sh actions/upload-artifact <new-tag> upload-artifact` (refuses tags younger than 7 days; `--allow-young` only for
   an emergency security fix).
2. **Reviewers must read the `dist/` diff**, not just `UPSTREAM`: that diff is the code that runs
   with the workflow's token. Re-check the network calls above.
3. CI (`test-vendored.yaml`) re-runs `hack/vendor.sh` for every `UPSTREAM` and fails on any
   diff, so `dist/` must be byte-for-byte upstream.
