# attest

Vendored copy of [`actions/attest`](https://github.com/actions/attest) at `v4.2.2` (exact commit in [`UPSTREAM`](UPSTREAM)).
Replaces **`actions/attest-build-provenance`** and `actions/attest` in Stakater workflows.
Inputs and outputs are exactly upstream's: see [`action.yml`](action.yml) and the upstream README
for that tag. Runtime: `node24`, as upstream declares. Only `action.yml`, `dist/` and the licence are
copied; nothing here is edited by hand.

## Why `actions/attest`, not `attest-build-provenance`

`actions/attest-build-provenance` v4 is a composite action with one step,
`uses: actions/attest@<sha>`, which passes every input through and sets
`NODE_OPTIONS=--max-http-header-size=32768`. A composite with a nested `uses:` is never vendored
(ADR-003). `actions/attest` with no `sbom-path` and no predicate input generates the same SLSA build
provenance, so it is the action vendored here.

## Usage (replacing `attest-build-provenance`)

```yaml
- uses: stakater/actions/attest@<full commit sha of a release> # vX.Y.Z
  env:
    NODE_OPTIONS: --max-http-header-size=32768 # what the attest-build-provenance wrapper set
  with:
    subject-name: ghcr.io/<owner>/<image>
    subject-digest: ${{ steps.push.outputs.digest }}
    push-to-registry: true
```

The job needs `id-token: write` and `attestations: write` (plus `packages: write` with
`push-to-registry`), as upstream documents.

## Breaking changes for callers

Coming from `actions/attest-build-provenance` **v4.2.2**: none in inputs or outputs. That wrapper
pinned `actions/attest` v4.2.1; v4.2.2 differs by dependency bumps (`@sigstore/oci` 0.7.1 to 0.7.2,
brace-expansion, ip-address). Set the `NODE_OPTIONS` env above to keep the wrapper's behaviour.

## Network calls (review of `dist/` at v4.2.2)

- The OIDC token endpoint at `ACTIONS_ID_TOKEN_REQUEST_URL` (runner-provided).
- Sigstore: for a public repository, the public-good instance (`fulcio.sigstore.dev` for the
  certificate, `rekor.sigstore.dev`, a **public, permanent transparency log**); for a private one,
  GitHub's instance (`fulcio.githubapp.com`, `timestamp.githubapp.com`).
- The GitHub API (`GITHUB_API_URL`) to store the attestation and, with `push-to-registry` and
  `create-storage-record` (default `true`), an artifact-metadata storage record.
- With `push-to-registry: true`, the registry named in `subject-name`, using the credentials in the
  runner's Docker config (log in first, e.g. `docker-login`).

Review method: grep of every URL literal in the bundled `dist/`, then reading the call sites. Most
URL literals are doc links in comments of bundled dependencies. `child_process` appears only in the
bundled `@actions/exec`. ⚠️ The bundle is minified third-party code, so this is a review, not a
proof.

## Tests

`test-vendored.yaml`: `hack/verify-vendored.sh` proves the files equal upstream and the release
passed the 7-day cooldown; the `attest` job runs the action on amd64 and arm64 without the
`id-token` permission and checks it fails with `missing "id-token" permission`.
⚠️ The success path is not run in this repository: it would write a permanent public Sigstore
entry and an attestation here. Its first real run is a caller's (stakater/hardened-images
`build-certify`); check `gh attestation verify` on that image.

## Updating

`/revendor`: `hack/vendor.sh actions/attest <new-tag> attest`, then review the `dist/` diff and the
network calls above. CI re-vendors on every PR and fails on any difference.
