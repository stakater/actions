# setup-preflight

Installs a pinned Red Hat **preflight** ([openshift-preflight](https://github.com/redhat-openshift-ecosystem/openshift-preflight))
on `linux/amd64` and `linux/arm64` runners, verified against a sha256 hardcoded in [`install.sh`](install.sh), and puts it on `PATH`.

Replaces: [`redhat-actions/openshift-tools-installer`](https://github.com/redhat-actions/openshift-tools-installer) with `preflight:`. This only installs preflight; run `preflight check …` yourself.

## Inputs

| Name | Default | Description |
|------|---------|-------------|
| `version` | `1.23.0` | preflight version, with or without a leading `v` (`v1.19.0` works). Must be in the checksum table. |

## Outputs

| Name | Description |
|------|-------------|
| `version` | Installed version in upstream's tag form, **without** a leading `v` (e.g. `1.19.0`). |
| `path` | Directory holding `preflight` (already on `PATH`). |

## Usage

```yaml
      - uses: stakater/actions/setup-preflight@<full commit sha of a release> # vX.Y.Z
        with:
          version: ${{ inputs.PREFLIGHT_VERSION }}
      - run: preflight check container "$IMAGE" --docker-config ~/.docker/config.json
```

## Pinned versions

Versions in the table: `1.23.0`, `1.21.0`, `1.19.1`, `1.19.0`, `1.11.1`. `1.21.0`, `1.19.1` and `1.19.0` are what
Stakater operator repositories pass as `PREFLIGHT_VERSION` today; `1.11.1` is that input's default in
`stakater/.github`'s `publish_operator_image_and_bundle.yaml`. An unknown version, or an arch other than amd64/arm64, fails with
`add its checksum to setup-preflight/install.sh`.

Download: `https://github.com/redhat-openshift-ecosystem/openshift-preflight/releases/download/<v>/preflight-linux-{amd64,arm64}` (a bare binary).

Checksums: preflight publishes **no checksums file**. Each pinned sha256 is the hash of the binary inside the container
image the release asset is extracted from, checked by hand (2026-12-05) to equal the digest GitHub recorded when the
asset was uploaded (`hack/update-checksum.sh`); `1.11.1` predates those digests, so for it the signed image is the only
source (its release assets hash to the same values). The image check: `quay.io/opdev/preflight:<v>` was verified with `cosign verify` against the identity
`https://github.com/redhat-openshift-ecosystem/openshift-preflight/.github/workflows/build-multiarch.yml@refs/tags/<v>`
(issuer `https://token.actions.githubusercontent.com`), and `/usr/local/bin/preflight` from its `linux/amd64` and
`linux/arm64` manifests hashed to the same value for every version in the table.

### Signature

Not checked at install time: upstream signs the container image, not the release binaries. The image signature backs the
pinned sha256 only through the manual cross-check above.

## Adding a version

Renovate bumps the `default:` (marker `# renovate: datasource=github-releases ...` above it). The test workflow then fails
until someone adds both amd64 and arm64 checksums to the `case` table in `install.sh`, from `hack/update-checksum.sh`,
cross-checked against the signed image as described above. Keep every version in the table at a release that is at least
7 days old.
