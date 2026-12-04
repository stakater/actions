# setup-trivy

Installs a pinned **trivy** on `linux/amd64` and `linux/arm64` runners, verified against a sha256
hardcoded in [`action.yml`](action.yml), and puts it on `PATH`.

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
      - uses: stakater/actions/setup-trivy@<commit-sha> # main
        with:
          version: v0.76.2
      - run: trivy image --exit-code 1 --severity CRITICAL,HIGH --ignore-unfixed "$IMAGE"
```

## Pinned versions

Versions in the table: `v0.77.0`, `v0.76.2`. An unknown version, or an arch other than amd64/arm64, fails with
`add its checksum to setup-trivy/action.yml`.

Download: `https://github.com/aquasecurity/trivy/releases/download/<v>/trivy_<v without v>_Linux-{64bit,ARM64}.tar.gz`

Checksums come from the upstream's published file, not from hashing a download: the release asset `trivy_<v>_checksums.txt`.

### Signature check

On every run the action also checks the authenticity of `trivy_<v>_checksums.txt`: it downloads
cosign (pinned version and sha256, same pin as [`setup-cosign`](../setup-cosign), kept in sync by
hand) into a temp dir (not put on `PATH`) and runs `cosign verify-blob` with the release asset
`trivy_<v>_checksums.txt.sigstore.json`, requiring the certificate identity
`https://github.com/aquasecurity/trivy/.github/workflows/reusable-release.yaml@refs/tags/<v>` and
issuer `https://token.actions.githubusercontent.com`. It then requires the signed file to list exactly
the pinned sha256 for the tarball. This needs network access to the Sigstore public-good TUF root.

Not supported: the action-level scan inputs of `trivy-action` (`scan-type`, `format`, `sarif`
output, etc.) and its DB caching. Pass the same flags to `trivy` directly; set
`TRIVY_DB_REPOSITORY` etc. as env if needed.

## Adding a version

Renovate bumps the `default:` (marker `# renovate: datasource=github-releases ...` above it). The
test workflow then fails until someone adds both amd64 and arm64 checksums for the new version to
the `case` table, taken from the upstream checksum file described above. Keep the default at a
release that is at least 7 days old.
