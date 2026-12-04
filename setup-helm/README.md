# setup-helm

Installs a pinned **helm** on `linux/amd64` and `linux/arm64` runners, verified against a sha256
hardcoded in [`install.sh`](install.sh), and puts it on `PATH`.

Replaces: [`azure/setup-helm`](https://github.com/Azure/setup-helm).

## Inputs

| Name | Default | Description |
|------|---------|-------------|
| `version` | `v4.3.2` | helm version (leading `v` optional). Must be in the checksum table. |

## Outputs

| Name | Description |
|------|-------------|
| `version` | Installed version, with leading `v`. |
| `path` | Directory holding `helm` (already on `PATH`). |

## Usage

```yaml
      - uses: stakater/actions/setup-helm@<full commit sha of a release> # vX.Y.Z
        with:
          version: v3.20.2
      - run: helm lint chart/
```

## Pinned versions

Versions in the table: `v4.3.2`, `v3.22.1`, `v3.20.2`. An unknown version, or an arch other than amd64/arm64, fails with
`add its checksum to setup-helm/install.sh`.

Download: `https://get.helm.sh/helm-<v>-linux-<arch>.tar.gz`

Checksums come from the upstream's published file, not from hashing a download: `https://get.helm.sh/helm-<v>-linux-<arch>.tar.gz.sha256sum`.

Not supported (unused by our callers): `version: latest` (a floating version cannot be pinned to a
checksum), `downloadBaseURL`, non-Linux runners. Plugins: use
[`setup-helm-unittest`](../setup-helm-unittest) for helm-unittest.

⚠️ Signature not checked. helm publishes OpenPGP signatures (`helm-<v>-linux-<arch>.tar.gz.asc` on the GitHub release, signed by the maintainers' keys in helm's `KEYS` file). Checking them would mean pinning maintainers' GPG keys here and keeping them current as signers change; we rely on the pinned sha256 from `get.helm.sh` instead. Revisit if helm starts publishing keyless (cosign) signatures.

## Adding a version

Renovate bumps the `default:` (marker `# renovate: datasource=github-releases ...` above it). The
test workflow then fails until someone adds both amd64 and arm64 checksums for the new version to
the `case` table in `install.sh`, taken from the upstream checksum file described above. Keep the default at a
release that is at least 7 days old; the same cooldown applies to every version in the table, not only the default.
