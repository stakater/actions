# download-artifact

Vendored copy of [`actions/download-artifact`](https://github.com/actions/download-artifact) at `v8.0.2` (exact commit in [`UPSTREAM`](UPSTREAM)).
Replaces `actions/download-artifact` in Stakater workflows (SA-9916). Inputs and outputs are exactly upstream's: see
[`action.yml`](action.yml) and the upstream README for that tag. Runtime: `node24`, as upstream
declares. Only `action.yml`, `dist/` and the licence are copied; nothing here is edited by hand.

## Usage

```yaml
- uses: stakater/actions/download-artifact@<full commit sha of a release> # vX.Y.Z
  with:
    name: my-artifact
    path: out/
```

## Breaking changes for callers

Coming from download-artifact **v4** (the pair of upload-artifact v4; no Stakater caller used it yet):

- **Download path for a single artifact by ID** (v5): `artifact-ids: <one id>` now extracts into
  `path/` directly, not `path/<artifact-name>/`. Downloads by `name`, or of several IDs, are
  unchanged.
- Runs on `node24`: self-hosted runners need Actions Runner **2.327.1** or newer (GitHub-hosted runners are fine). (v7; v6 was node20 by default.)
- **Digest mismatch fails the step** (v8): the download is hashed and compared with the digest GitHub
  recorded at upload; `digest-mismatch` defaults to `error` (was a warning). Set `warn` only with a
  reason.
- **Non-zip artifacts are not unzipped** (v8): the action checks `Content-Type` first, so files uploaded
  with `archive: false` arrive as-is; new `skip-decompress: true` keeps a zip as a zip.
- Bundle is ESM (v8); transparent to callers.

## Network calls (review of `dist/` at v8.0.2)

- GitHub Actions results service at `ACTIONS_RESULTS_URL` to list artifacts and get a download URL;
  `GITHUB_API_URL` when `github-token` / `run-id` / `repository` are used for cross-run downloads.
- **Azure Blob Storage** (`*.blob.core.windows.net`): the artifact bytes come from a short-lived signed
  URL returned by GitHub. Not a github.com host; egress allow-lists must permit it.

Review method: grep of every URL/hostname literal and endpoint env var in the bundled `dist/`, then
reading the call sites. Most URL literals are doc links in comments of bundled dependencies.
⚠️ The bundle is minified third-party code, so this is a review, not a proof.

## Updating

1. `hack/vendor.sh actions/download-artifact <new-tag> download-artifact`. It refuses a tag whose GitHub release was published less than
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
