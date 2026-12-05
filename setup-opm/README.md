# setup-opm

Installs a pinned **opm** ([operator-framework/operator-registry](https://github.com/operator-framework/operator-registry))
on `linux/amd64` and `linux/arm64` runners, verified against a sha256 hardcoded in [`install.sh`](install.sh), and puts it on `PATH`.

Replaces: [`redhat-actions/openshift-tools-installer`](https://github.com/redhat-actions/openshift-tools-installer) with `opm:`. This only installs opm; run it yourself.

## Inputs

| Name | Default | Description |
|------|---------|-------------|
| `version` | `v1.74.0` | opm version (leading `v` optional). Must be in the checksum table. |

## Outputs

| Name | Description |
|------|-------------|
| `version` | Installed version, with leading `v`. |
| `path` | Directory holding `opm` (already on `PATH`). |

## Usage

```yaml
      - uses: stakater/actions/setup-opm@<full commit sha of a release> # vX.Y.Z
        with:
          version: ${{ inputs.OPM_VERSION }}
      - run: opm index add --bundles "$BUNDLE" --tag "$INDEX"
```

## Pinned versions

Versions in the table: `v1.74.0`, `v1.50.0` (the `OPM_VERSION` default in `stakater/.github`). An unknown version, or an
arch other than amd64/arm64, fails with `add its checksum to setup-opm/install.sh`. The `v2.0.0-alpha-*` releases are
not included.

Download: `https://github.com/operator-framework/operator-registry/releases/download/<v>/linux-{amd64,arm64}-opm` (a bare binary).

Checksums come from the release asset `checksums.txt`, not from hashing a download, cross-checked (2026-12-05): for
`v1.74.0` against the digest GitHub recorded at upload (`hack/update-checksum.sh`); for `v1.50.0`, which predates those
digests, against `/bin/opm` inside `quay.io/operator-framework/opm:v1.50.0` (`linux/amd64` and `linux/arm64`), which
upstream's goreleaser builds from the same binary.

### Signature

None published: `checksums.txt` is not signed and the opm image has no cosign signature. Only the pinned sha256 is checked.

## Adding a version

Renovate bumps the `default:` (marker `# renovate: datasource=github-releases ...` above it). The test workflow then fails
until someone adds both amd64 and arm64 checksums to the `case` table in `install.sh`, from `checksums.txt`, cross-checked
with `hack/update-checksum.sh`. Keep every version in the table at a release that is at least 7 days old.
