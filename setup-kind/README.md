# setup-kind

Installs a pinned **kind** on `linux/amd64` and `linux/arm64` runners, verified against a sha256
hardcoded in [`install.sh`](install.sh), and puts it on `PATH`.

Replaces: `curl` of `kind-linux-amd64` without verification (no third-party action was used).

## Inputs

| Name | Default | Description |
|------|---------|-------------|
| `version` | `v0.33.0` | kind version (leading `v` optional). Must be in the checksum table. |

## Outputs

| Name | Description |
|------|-------------|
| `version` | Installed version, with leading `v`. |
| `path` | Directory holding `kind` (already on `PATH`). |

## Usage

```yaml
      - uses: stakater/actions/setup-kind@<full commit sha of a release> # vX.Y.Z
        with:
          version: v0.33.0
      - run: kind create cluster --wait 120s
```

## Pinned versions

Versions in the table: `v0.33.0`, `v0.23.0`. An unknown version, or an arch other than amd64/arm64, fails with
`add its checksum to setup-kind/install.sh`.

Download: `https://github.com/kubernetes-sigs/kind/releases/download/<v>/kind-linux-<arch>`

Checksums come from the upstream's published file, not from hashing a download: the release asset `kind-linux-<arch>.sha256sum`.

Signature: none checked. kind publishes no signature for its binaries, only `kind-linux-<arch>.sha256sum`.

## Adding a version

Renovate bumps the `default:` (marker `# renovate: datasource=github-releases ...` above it). The
test workflow then fails until someone adds both amd64 and arm64 checksums for the new version to
the `case` table in `install.sh`, taken from the upstream checksum file described above. Keep the default at a
release that is at least 7 days old; the same cooldown applies to every version in the table, not only the default.
