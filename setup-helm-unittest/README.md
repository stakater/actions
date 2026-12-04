# setup-helm-unittest

Installs a pinned **the helm-unittest plugin** on `linux/amd64` and `linux/arm64` runners, verified against a sha256
hardcoded in [`install.sh`](install.sh), and puts it on `PATH`.

Replaces: [`d3adb5/helm-unittest-action`](https://github.com/d3adb5/helm-unittest-action). Needs `helm` already on `PATH` (use [`setup-helm`](../setup-helm)); then run `helm unittest` yourself.

## Inputs

| Name | Default | Description |
|------|---------|-------------|
| `version` | `v1.3.0` | the helm-unittest plugin version (leading `v` optional). Must be in the checksum table. |

## Outputs

| Name | Description |
|------|-------------|
| `version` | Installed version, with leading `v`. |
| `path` | Plugin directory it was unpacked into. |

## Usage

```yaml
      - uses: stakater/actions/setup-helm@<full commit sha of a release> # vX.Y.Z
        with:
          version: v3.20.2
      - uses: stakater/actions/setup-helm-unittest@<full commit sha of a release> # vX.Y.Z
      - run: helm unittest chart/reloader
```

## Pinned versions

Versions in the table: `v1.3.0`. An unknown version, or an arch other than amd64/arm64, fails with
`add its checksum to setup-helm-unittest/install.sh`.

Download: `https://github.com/helm-unittest/helm-unittest/releases/download/<v>/helm-unittest-linux-<arch>-<v without v>.tgz`

Checksums come from the upstream's published file, not from hashing a download: the release asset `helm-unittest-checksum.sha`.

The tarball (plugin.yaml + binary) is unpacked straight into `$(helm env HELM_PLUGINS)/unittest`
instead of `helm plugin install` (if `HELM_PLUGINS` lists several dirs, the first one is used, as helm does), because the plugin's install hook downloads the binary again
without a checksum. Works with helm v3 and v4 (v4 lists it as a `legacy` plugin). An existing
`unittest` plugin dir is replaced. Not supported: the old action's `charts`, `flags`,
`helm-version`, `unittest-version: latest` inputs; pass charts and flags to `helm unittest`.

⚠️ Signature not checked. helm-unittest publishes OpenPGP signatures (`<asset>.asc`, and `helm-unittest-checksum.sha.asc`) made with a maintainer's GPG key. Checking them would mean pinning and rotating that key here; we rely on the pinned sha256 instead.

## Adding a version

Renovate bumps the `default:` (marker `# renovate: datasource=github-releases ...` above it). The
test workflow then fails until someone adds both amd64 and arm64 checksums for the new version to
the `case` table in `install.sh`, taken from the upstream checksum file described above. Keep the default at a
release that is at least 7 days old; the same cooldown applies to every version in the table, not only the default.
