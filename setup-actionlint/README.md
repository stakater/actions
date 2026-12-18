# setup-actionlint

Installs a pinned **actionlint** ([rhysd/actionlint](https://github.com/rhysd/actionlint)) on `linux/amd64` and
`linux/arm64` runners, verified against a sha256 hardcoded in [`install.sh`](install.sh), and puts it on `PATH`.

Replaces: an unverified `curl` of the actionlint tarball (or `bash <(curl …/download-actionlint.bash)`) in callers that
lint their workflows (no third-party action was used). Run `actionlint` yourself.

## Inputs

| Name | Default | Description |
|------|---------|-------------|
| `version` | `v1.7.12` | actionlint version (leading `v` optional). Must be in the checksum table. |

## Outputs

| Name | Description |
|------|-------------|
| `version` | Installed version, with leading `v`. |
| `path` | Directory holding `actionlint` (already on `PATH`). |

## Usage

```yaml
      - uses: stakater/actions/setup-actionlint@<full commit sha of a release> # vX.Y.Z
      - run: actionlint -color
```

actionlint runs `shellcheck` on `run:` blocks when it finds one on `PATH` (GitHub's `ubuntu-24.04` image has one
preinstalled; its version is the image's, not pinned here) and `pyflakes` for Python steps when present.

## Pinned versions

Versions in the table: `v1.7.12` (the current release, and the version this repository's own CI pins in `ci.yaml`).
An unknown version, or an arch other than amd64/arm64, fails with `add its checksum to setup-actionlint/install.sh`.

Download: `https://github.com/rhysd/actionlint/releases/download/<v>/actionlint_<v without v>_linux_<arch>.tar.gz`;
the binary is `actionlint` at the root of the tarball.

Checksums come from the release asset `actionlint_<v without v>_checksums.txt`, not from hashing a download,
cross-checked (2026-12-18) against the digest GitHub recorded at upload (`hack/update-checksum.sh`), against the
upstream's GitHub artifact attestation (`gh attestation verify <tarball> --repo rhysd/actionlint`: SLSA provenance signed
by `rhysd/actionlint/.github/workflows/release.yaml@refs/tags/<v>`), and the amd64 value equals `ACTIONLINT_SHA256` in
this repository's `.github/workflows/ci.yaml`.

### Signature

actionlint publishes no cosign signature of its checksums file. It does publish a GitHub artifact attestation for each
release asset; this action uses it as the cross-check when a version enters the table and ⚠️ does not verify it at run
time (that would need an authenticated `gh attestation verify`; see the roadmap follow-ups). Only the pinned sha256 is
checked.

Not supported: `shellcheck` and `pyflakes` are not installed by this action; a caller that needs a pinned shellcheck
installs it itself.

## Adding a version

Renovate bumps the `default:` (marker `# renovate: datasource=github-releases ...` above it). The test workflow then
fails until someone adds both amd64 and arm64 checksums to the `case` table in `install.sh`, from the checksums file,
cross-checked with `hack/update-checksum.sh` (and `gh attestation verify`). Keep every version in the table at a release
that is at least 7 days old. `ci.yaml` pins actionlint separately for this repository's own `make verify`; bump both.
