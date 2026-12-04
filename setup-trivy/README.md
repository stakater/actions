# setup-trivy

Installs a pinned **trivy** on `linux/amd64` and `linux/arm64` runners, verified against a sha256
hardcoded in [`install.sh`](install.sh), and puts it on `PATH`.

Replaces: [`aquasecurity/trivy-action`](https://github.com/aquasecurity/trivy-action) and [`aquasecurity/setup-trivy`](https://github.com/aquasecurity/setup-trivy). This only installs trivy; run the scan yourself.

## Inputs

| Name | Default | Description |
|------|---------|-------------|
| `version` | `v0.76.2` | trivy version (leading `v` optional). Must be in the checksum table. |

## Outputs

| Name | Description |
|------|-------------|
| `version` | Installed version, with leading `v`. |
| `path` | Directory holding `trivy` (already on `PATH`). |

## Usage

```yaml
      - uses: stakater/actions/setup-trivy@<full commit sha of a release> # vX.Y.Z
        with:
          version: v0.76.2
      - run: trivy image --exit-code 1 --severity CRITICAL,HIGH --ignore-unfixed "$IMAGE"
```

## Pinned versions

Versions in the table: `v0.76.2`. An unknown version, or an arch other than amd64/arm64, fails with
`add its checksum to setup-trivy/install.sh`.

Download: `https://github.com/aquasecurity/trivy/releases/download/<v>/trivy_<v without v>_Linux-{64bit,ARM64}.tar.gz`

Checksums come from the upstream's published file, not from hashing a download: the release asset `trivy_<v>_checksums.txt`.

### Signature check

On every run the action first checks the authenticity of `trivy_<v>_checksums.txt`: it installs
cosign through [`setup-cosign`](../setup-cosign)'s script (pinned sha256) into a temp dir (not on
`PATH`), at the version in `COSIGN_VERSION` in `action.yml` (Renovate marker; the test requires it to
equal setup-cosign's default), and runs `cosign verify-blob` with the release asset
`trivy_<v>_checksums.txt.sigstore.json`, requiring the certificate identity
`https://github.com/aquasecurity/trivy/.github/workflows/reusable-release.yaml@refs/tags/<v>` and
issuer `https://token.actions.githubusercontent.com`. It then requires the signed file to list exactly
the pinned sha256 for the tarball, and only then downloads the tarball and checks it against that sha256. This needs network access to the Sigstore public-good TUF root.

Not supported: the action-level scan inputs of `trivy-action` (`scan-type`, `format`, `sarif`
output, etc.) and its DB caching. Pass the same flags to `trivy` directly; set
`TRIVY_DB_REPOSITORY` etc. as env if needed.

## Adding a version

Renovate bumps the `default:` (marker `# renovate: datasource=github-releases ...` above it). The
test workflow then fails until someone adds both amd64 and arm64 checksums for the new version to
the `case` table in `install.sh`, taken from the upstream checksum file described above. Keep the default at a
release that is at least 7 days old; the same cooldown applies to every version in the table, not only the default.
