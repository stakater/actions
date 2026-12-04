# setup-cosign

Installs a pinned **cosign** on `linux/amd64` and `linux/arm64` runners, verified against a sha256
hardcoded in [`install.sh`](install.sh), and puts it on `PATH`.

Replaces: [`sigstore/cosign-installer`](https://github.com/sigstore/cosign-installer).

## Inputs

| Name | Default | Description |
|------|---------|-------------|
| `version` | `v3.1.6` | cosign version (leading `v` optional). Must be in the checksum table. |

## Outputs

| Name | Description |
|------|-------------|
| `version` | Installed version, with leading `v`. |
| `path` | Directory holding `cosign` (already on `PATH`). |

## Usage

```yaml
      - uses: stakater/actions/setup-cosign@<full commit sha of a release> # vX.Y.Z
        with:
          version: v3.1.6
      - run: cosign sign --yes "$IMAGE"
```

## Pinned versions

Versions in the table: `v3.1.6`. An unknown version, or an arch other than amd64/arm64, fails with
`add its checksum to setup-cosign/install.sh`.

Download: `https://github.com/sigstore/cosign/releases/download/<v>/cosign-linux-<arch>`

Checksums come from the upstream's published file, not from hashing a download: the release asset `cosign_checksums.txt`.

Not supported (unused by our callers): `install-dir`, `use-sudo`, building from source.

⚠️ Signature not checked. cosign publishes a keyless signature for each binary (`cosign-linux-<arch>.sigstore.json`) and for `cosign_checksums.txt`, but checking it needs a cosign we already trust. Using the binary just downloaded to verify itself proves nothing, so this action relies on the pinned sha256. The actions that use this cosign (setup-trivy, setup-yq, setup-kubectl) therefore trust it through the sha256 pin.

## Adding a version

Renovate bumps the `default:` (marker `# renovate: datasource=github-releases ...` above it). The
test workflow then fails until someone adds both amd64 and arm64 checksums for the new version to
the `case` table in `install.sh`, taken from the upstream checksum file described above. Keep the default at a
release that is at least 7 days old; the same cooldown applies to every version in the table, not only the default.
