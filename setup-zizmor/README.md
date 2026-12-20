# setup-zizmor

Installs a pinned **zizmor** ([zizmorcore/zizmor](https://github.com/zizmorcore/zizmor)) on `linux/amd64` and
`linux/arm64` runners, verified against a sha256 hardcoded in [`install.sh`](install.sh), and puts it on `PATH`.

Replaces: an unverified `curl` of the zizmor tarball, `pip install zizmor` or `cargo install zizmor` in callers that
lint their workflows (no third-party action was used; `zizmorcore/zizmor-action` exists but Stakater callers do not use
it). Run `zizmor` yourself.

## Inputs

| Name | Default | Description |
|------|---------|-------------|
| `version` | `v1.33.1` | zizmor version (leading `v` optional). Must be in the checksum table. |

## Outputs

| Name | Description |
|------|-------------|
| `version` | Installed version, with leading `v`. |
| `path` | Directory holding `zizmor` (already on `PATH`). |

## Usage

```yaml
      - uses: stakater/actions/setup-zizmor@<full commit sha of a release> # vX.Y.Z
      - run: zizmor --offline --min-severity medium .
```

`--offline` keeps zizmor from calling the GitHub API (it uses it, with a token, only to resolve `uses:` references for
some audits); without it, set `GH_TOKEN`.

## Pinned versions

Versions in the table: `v1.33.1` (the current release, and the version this repository's own CI pins in `ci.yaml`).
An unknown version, or an arch other than amd64/arm64, fails with `add its checksum to setup-zizmor/install.sh`.

Download: `https://github.com/zizmorcore/zizmor/releases/download/<v>/zizmor-{x86_64,aarch64}-unknown-linux-gnu.tar.gz`;
the binary is `zizmor` at the root of the tarball (dynamically linked against glibc).

### Checksums and signature

zizmor publishes **no checksums file and no per-asset `.sha256`** (both were checked for v1.33.1 and do not exist).
What it publishes is a GitHub artifact attestation per release: SLSA provenance, signed through sigstore by
`zizmorcore/zizmor/.github/workflows/release-binaries.yml@refs/tags/<v>`, whose subjects are the release tarballs with
their sha256. So the pin in the table is the digest GitHub recorded for the asset at upload
(`hack/update-checksum.sh zizmorcore/zizmor <tag> <asset>`), cross-checked (2026-12-18) against that attestation
(`gh attestation verify <tarball> --repo zizmorcore/zizmor` lists the same digest), against a download hashed outside
GitHub, and the amd64 value equals `ZIZMOR_SHA256` in this repository's `.github/workflows/ci.yaml`.

⚠️ The attestation is not verified at run time (that would need an authenticated `gh attestation verify`; see the
roadmap follow-ups). Only the pinned sha256 is checked.

Not supported: the PyPI and crates.io distributions, `zizmorcore/zizmor-action`'s inputs (`inputs`, `online-audits`,
`persona`, `advanced-security`); pass flags to `zizmor` directly.

## Adding a version

Renovate bumps the `default:` (marker `# renovate: datasource=github-releases ...` above it). The test workflow then
fails until someone adds both amd64 and arm64 checksums to the `case` table in `install.sh`: take each from
`hack/update-checksum.sh` and confirm it with `gh attestation verify` on the downloaded tarball. Keep every version in
the table at a release that is at least 7 days old. `ci.yaml` pins zizmor separately for this repository's own
`make verify`; bump both.
