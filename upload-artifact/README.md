# upload-artifact

Vendored copy of [`actions/upload-artifact`](https://github.com/actions/upload-artifact) at `v7.0.2` (exact commit in [`UPSTREAM`](UPSTREAM)).
Replaces `actions/upload-artifact` in Stakater workflows (SA-9916). Inputs and outputs are exactly upstream's: see
[`action.yml`](action.yml) and the upstream README for that tag. Runtime: `node24`, as upstream
declares. Only `action.yml`, `dist/` and the licence are copied; nothing here is edited by hand.

## Usage

```yaml
- uses: stakater/actions/upload-artifact@<full commit sha of a release> # vX.Y.Z
  with:
    name: my-artifact
    path: out/
```

## Breaking changes for callers

Coming from upload-artifact **v4** (what Stakater workflows used):

- Runs on `node24`: self-hosted runners need Actions Runner **2.327.1** or newer (GitHub-hosted runners are fine). (v6; v5 was node20 by default.)
- New **`archive`** input (v7, default `true`, so no change unless set): `archive: false` uploads a
  single file unzipped, ignores `name` (the artifact is named after the file), and fails if `path`
  matches more than one file.
- Bundle is ESM (v7); transparent to callers.
- Artifacts are still immutable per name (`overwrite` input unchanged since v4).

## Network calls (review of `dist/` at v7.0.2)

- GitHub Actions results service at `ACTIONS_RESULTS_URL` (runner-provided, GitHub-owned) to create
  and finalize the artifact; `GITHUB_API_URL` / `GITHUB_SERVER_URL` for links.
- **Azure Blob Storage** (`*.blob.core.windows.net`): the artifact bytes are uploaded to a short-lived
  signed URL that the results service returns. This is GitHub's artifact backend, but it is not a
  github.com host; egress allow-lists must permit it.
- `dist/merge/` (upstream's `upload-artifact/merge` sub-action) is copied because `dist/` is copied
  whole; it is not exposed here (no `merge/action.yml`).

Review method: grep of every URL/hostname literal and endpoint env var in the bundled `dist/`, then
reading the call sites. Most URL literals are doc links in comments of bundled dependencies.
⚠️ The bundle is minified third-party code, so this is a review, not a proof.

## Updating

1. `hack/vendor.sh actions/upload-artifact <new-tag> upload-artifact`. It refuses a tag whose GitHub release was published less than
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
