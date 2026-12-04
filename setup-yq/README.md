# setup-yq

Installs a pinned **yq** on `linux/amd64` and `linux/arm64` runners, verified against a sha256
hardcoded in [`install.sh`](install.sh), and puts it on `PATH`.

Replaces: [`mikefarah/yq`](https://github.com/mikefarah/yq) used as an action (`with: cmd: ...`).

## Inputs

| Name | Default | Description |
|------|---------|-------------|
| `version` | `v4.54.3` | yq version (leading `v` optional). Must be in the checksum table. |

## Outputs

| Name | Description |
|------|-------------|
| `version` | Installed version, with leading `v`. |
| `path` | Directory holding `yq` (already on `PATH`). |

## Usage

```yaml
      - uses: stakater/actions/setup-yq@<full commit sha of a release> # vX.Y.Z
        with:
          version: v4.54.3
      - id: chart
        run: echo "version=$(yq '.version' chart/Chart.yaml)" >> "$GITHUB_OUTPUT"
```

## Pinned versions

Versions in the table: `v4.54.3`. An unknown version, or an arch other than amd64/arm64, fails with
`add its checksum to setup-yq/install.sh`.

Download: `https://github.com/mikefarah/yq/releases/download/<v>/yq_linux_<arch>`

Checksums come from the upstream's published file, not from hashing a download: yq publishes no plain `sha256sum` file. Its `checksums` file has one row per asset and one column per hash algorithm; the column order is given by `checksums_hashes_order` (one algorithm per line). The SHA-256 column is the row field at index *(line number of `SHA-256` in `checksums_hashes_order`) + 1*, as upstream's own `extract-checksum.sh` does. To read it for a new version:

```bash
n=$(grep -nx SHA-256 checksums_hashes_order | cut -d: -f1)
awk -v c=$((n + 1)) '$1 ~ /^yq_linux_(amd64|arm64)$/ { print $1, $c }' checksums
```

The old action ran yq in a Docker container and exposed its stdout as `outputs.result`; call `yq`
in a `run:` step instead, as above.

Signature: checked. The action verifies the release's `checksums` file with `checksums.bundle` (`cosign verify-blob`, identity `https://github.com/mikefarah/yq/.github/workflows/release.yml@refs/tags/<v>`, issuer `https://token.actions.githubusercontent.com`), then requires the signed file's SHA-256 column to equal the pinned sha256, then checks the binary against it. `checksums_hashes_order` is not signed; a wrong column order can only make the match fail. cosign comes from [`setup-cosign`](../setup-cosign)'s script (pinned sha256, temp dir, not on `PATH`); its version is `COSIGN_VERSION` in `action.yml`, kept equal to setup-cosign's default (the test checks this).

## Adding a version

Renovate bumps the `default:` (marker `# renovate: datasource=github-releases ...` above it). The
test workflow then fails until someone adds both amd64 and arm64 checksums for the new version to
the `case` table in `install.sh`, taken from the upstream checksum file described above. Keep the default at a
release that is at least 7 days old; the same cooldown applies to every version in the table, not only the default.
