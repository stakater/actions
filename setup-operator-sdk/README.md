# setup-operator-sdk

Installs a pinned **operator-sdk** ([operator-framework/operator-sdk](https://github.com/operator-framework/operator-sdk))
on `linux/amd64` and `linux/arm64` runners and puts it on `PATH`. The release's `checksums.txt` is PGP-verified against
operator-sdk's pinned release key, then the binary against a sha256 hardcoded in [`install.sh`](install.sh).

Replaces: [`redhat-actions/openshift-tools-installer`](https://github.com/redhat-actions/openshift-tools-installer) with `operator-sdk:`. This only installs operator-sdk; run it yourself.

## Inputs

| Name | Default | Description |
|------|---------|-------------|
| `version` | `v1.42.3` | operator-sdk version (leading `v` optional). Must be in the checksum table. |

## Outputs

| Name | Description |
|------|-------------|
| `version` | Installed version, with leading `v`. |
| `path` | Directory holding `operator-sdk` (already on `PATH`). |

## Usage

```yaml
      - uses: stakater/actions/setup-operator-sdk@<full commit sha of a release> # vX.Y.Z
        with:
          version: ${{ inputs.OPERATOR_SDK_VERSION }}
      - run: operator-sdk bundle validate ./bundle
```

## Pinned versions

Versions in the table: `v1.42.3`, `v1.41.0`, `v1.26.0` (the last two are the `OPERATOR_SDK_VERSION` defaults in
`stakater/.github`). An unknown version, or an arch other than amd64/arm64, fails with
`add its checksum to setup-operator-sdk/install.sh`.

Download: `https://github.com/operator-framework/operator-sdk/releases/download/<v>/operator-sdk_linux_{amd64,arm64}` (a bare binary).

Checksums come from the release asset `checksums.txt` (signature-checked, below), cross-checked (2026-12-05) against the
digest GitHub recorded at upload (`hack/update-checksum.sh`) for `v1.42.3` and `v1.41.0`; `v1.26.0` predates those
digests, so its only source is the signed `checksums.txt`.

### Signature

Checked on every run. operator-sdk signs `checksums.txt` with PGP (`checksums.txt.asc`), using a signing subkey of the key
its [install docs](https://sdk.operatorframework.io/docs/installation/) name, `052996E2A20B5C7E`
("Operator SDK (release) <cncf-operator-sdk@cncf.io>", primary fingerprint `3B2F1481D146238080B346BB052996E2A20B5C7E`).
[`keys.asc`](keys.asc) is that public key, fetched from `keyserver.ubuntu.com` on 2026-12-05. `install.sh` runs `gpgv`
with only that key, requires the valid signature's primary-key fingerprint to equal the pinned one, then requires the
signed file to list exactly the pinned sha256 for the binary, and only then downloads the binary and checks it. No
keyserver is contacted at run time. ⚠️ The key expires in 2028-11; a release signed after that needs the refreshed key.

## Adding a version

Renovate bumps the `default:` (marker `# renovate: datasource=github-releases ...` above it). The test workflow then fails
until someone adds both amd64 and arm64 checksums to the `case` table in `install.sh`, from the signed `checksums.txt`,
cross-checked with `hack/update-checksum.sh`. Keep every version in the table at a release that is at least 7 days old.
