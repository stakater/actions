# setup-vale

Installs a pinned **Vale** ([vale-cli/vale](https://github.com/vale-cli/vale)) on `linux/amd64` and `linux/arm64` runners,
verified against a sha256 hardcoded in [`install.sh`](install.sh), and puts it on `PATH`.

Replaces: the unverified `wget` of the Vale tarball in callers (`stakater/.github` `pull_request_doc_qa.yaml`). Run `vale` yourself.

## Inputs

| Name | Default | Description |
|------|---------|-------------|
| `version` | `v3.28.1` | Vale version (leading `v` optional). Must be in the checksum table. |

## Outputs

| Name | Description |
|------|-------------|
| `version` | Installed version, with leading `v`. |
| `path` | Directory holding `vale` (already on `PATH`). |

## Usage

```yaml
      - uses: stakater/actions/setup-vale@<full commit sha of a release> # vX.Y.Z
        with:
          version: v3.25.1
      - run: |
          set -euo pipefail
          vale sync
          vale "$DOC_SRC"
```

## Pinned versions

Versions in the table: `v3.28.1`, `v3.25.1` (the `VALE_VERSION` in `pull_request_doc_qa.yaml` today). An unknown
version, or an arch other than amd64/arm64, fails with `add its checksum to setup-vale/install.sh`.

Download: `https://github.com/vale-cli/vale/releases/download/<v>/vale_<v without v>_Linux_{64-bit,arm64}.tar.gz`

Checksums come from the release asset `vale_<v>_checksums.txt`, not from hashing a download, cross-checked (2026-12-05)
against the digest GitHub recorded at upload (`hack/update-checksum.sh`).

### Signature

None published by the Vale maintainers: the checksums file is unsigned. (The releases carry GitHub's own immutable-release
attestation, which says the asset belongs to the release; it is not checked, because the pinned sha256 already fixes the
bytes.) Only the pinned sha256 is checked.

Not supported: `vale sync` downloads style packages from the URLs in the caller's `.vale.ini`; those are not verified by this action.

## Adding a version

Renovate bumps the `default:` (marker `# renovate: datasource=github-releases ...` above it). The test workflow then fails
until someone adds both amd64 and arm64 checksums to the `case` table in `install.sh`, from the checksums file, cross-checked
with `hack/update-checksum.sh`. Keep every version in the table at a release that is at least 7 days old.
