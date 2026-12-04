# setup-kubectl

Installs a pinned **kubectl** on `linux/amd64` and `linux/arm64` runners, verified against a sha256
hardcoded in [`install.sh`](install.sh), and puts it on `PATH`.

Replaces: `curl` of kubectl from storage.googleapis.com / dl.k8s.io without verification (no third-party action was used).

## Inputs

| Name | Default | Description |
|------|---------|-------------|
| `version` | `v1.37.3` | kubectl version (leading `v` optional). Must be in the checksum table. |

## Outputs

| Name | Description |
|------|-------------|
| `version` | Installed version, with leading `v`. |
| `path` | Directory holding `kubectl` (already on `PATH`). |

## Usage

```yaml
      - uses: stakater/actions/setup-kubectl@<full commit sha of a release> # vX.Y.Z
        with:
          version: v1.37.3
      - run: kubectl version --client
```

## Pinned versions

Versions in the table: `v1.37.3`, `v1.30.0`. An unknown version, or an arch other than amd64/arm64, fails with
`add its checksum to setup-kubectl/install.sh`.

Download: `https://dl.k8s.io/release/<v>/bin/linux/<arch>/kubectl`

Checksums come from the upstream's published file, not from hashing a download: `https://dl.k8s.io/release/<v>/bin/linux/<arch>/kubectl.sha256`.

Signature: checked. After the sha256 matches, the action verifies `kubectl.sig` + `kubectl.cert` (from the same dl.k8s.io directory) with `cosign verify-blob`, requiring the identity `krel-staging@k8s-releng-prod.iam.gserviceaccount.com` and issuer `https://accounts.google.com`. Both versions in the table were checked against that identity by hand (`Verified OK`, 2026-12-04). cosign comes from [`setup-cosign`](../setup-cosign)'s script with its pinned sha256, installed to a temp dir (not on `PATH`); its version is the `COSIGN_VERSION` env in `action.yml`, which must equal setup-cosign's default (the test checks this). cosign v3 prints a deprecation warning for `--certificate`; kubectl publishes no bundle file to use instead.

## Adding a version

Renovate bumps the `default:` (marker `# renovate: datasource=github-releases ...` above it). The
test workflow then fails until someone adds both amd64 and arm64 checksums for the new version to
the `case` table in `install.sh`, taken from the upstream checksum file described above. Keep the default at a
release that is at least 7 days old; the same cooldown applies to every version in the table, not only the default.
