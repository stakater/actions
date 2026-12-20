# setup-scorecard

Installs a pinned **OpenSSF Scorecard CLI** ([ossf/scorecard](https://github.com/ossf/scorecard)) on `linux/amd64`
and `linux/arm64` runners, verified against a sha256 hardcoded in [`install.sh`](install.sh) and against the
release's signed SLSA provenance, and puts `scorecard` on `PATH`.

Replaces: [`ossf/scorecard-action`](https://github.com/ossf/scorecard-action) for callers that run Scorecard on a
schedule and send the result to code scanning. This only installs the CLI; run `scorecard` yourself and upload the
SARIF with [`upload-sarif`](../upload-sarif). What is lost compared with the action is in "Not supported".

## Inputs

| Name | Default | Description |
|------|---------|-------------|
| `version` | `v5.7.0` | Scorecard version (leading `v` optional). Must be in the checksum table. |

## Outputs

| Name | Description |
|------|-------------|
| `version` | Installed version, with leading `v`. |
| `path` | Directory holding `scorecard` (already on `PATH`). |

## Usage

```yaml
permissions:
  contents: read
  security-events: write   # for upload-sarif
steps:
  - uses: stakater/actions/setup-scorecard@<full commit sha of a release> # vX.Y.Z
  - name: Run Scorecard
    env:
      GITHUB_AUTH_TOKEN: ${{ github.token }}
      ENABLE_SARIF: "1"           # the CLI refuses --format sarif without it
      REPO: ${{ github.repository }}
    run: |
      set -euo pipefail
      scorecard --repo="github.com/$REPO" --format sarif --show-details > results.sarif
  - uses: stakater/actions/upload-sarif@<full commit sha of a release> # vX.Y.Z
    with:
      sarif_file: results.sarif
```

`scorecard` reads the repository through the GitHub API, so it needs a token (`GITHUB_AUTH_TOKEN`, or `GITHUB_TOKEN`,
`GH_TOKEN`); the job's `github.token` with `contents: read` is enough for the checks a read-only token can answer
(the Branch-Protection check reports less without admin rights, as it does under the action's default token too).
Because no step of the job is `ossf/scorecard-action`, the Scorecard API's job restrictions do not apply and
`upload-sarif` may run in the same job.

## Pinned versions

Versions in the table: `v5.7.0` (the current release, 2026-11-19) and `v5.6.0` (2026-10-12). An unknown version, or
an arch other than amd64/arm64, fails with `add its checksum to setup-scorecard/install.sh`.

Download: `https://github.com/ossf/scorecard/releases/download/<v>/scorecard_<v without v>_linux_{amd64,arm64}.tar.gz`;
the binary is `scorecard` at the root of the tarball (static).

### Checksums and provenance check

Checksums come from the upstream's published file, not from hashing a download: the release asset
`scorecard_checksums.txt` (one file per release, without the version in its name). Each value in the table was
cross-checked (2026-12-18) against three further sources: the digest GitHub recorded for the asset at upload
(`hack/update-checksum.sh ossf/scorecard <tag> <asset>`), the subjects of the release's signed SLSA provenance
(below), and a download hashed on a machine outside GitHub (`shasum -a 256`). All four agree for every entry.

On every run the action first checks the tarball against the pinned sha256, then its authenticity: it installs cosign
through [`setup-cosign`](../setup-cosign)'s script (pinned sha256) into a temp dir (not on `PATH`), at the version in
`COSIGN_VERSION` in `action.yml` (Renovate marker; the test requires it to equal setup-cosign's default), downloads the
release asset `multiple.intoto.jsonl` (a sigstore bundle holding SLSA v0.2 provenance signed keylessly) and runs
`cosign verify-blob-attestation` on the tarball with it. Scorecard produces that provenance with the SLSA generic
generator, so the certificate's identity is the generator's reusable workflow
(`https://github.com/slsa-framework/slsa-github-generator/.github/workflows/generator_generic_slsa3.yml@refs/tags/v<N>`,
matched by an anchored regular expression that allows any generator tag), issuer
`https://token.actions.githubusercontent.com`; the certificate's source-repository and source-ref claims must be
`ossf/scorecard` and `refs/tags/<v>`, which binds the provenance to this release of this repository; and cosign
requires the tarball's digest to be a subject of the signed statement. This needs network access to the Sigstore
public-good TUF root.

Scorecard publishes no `.sig`/`.pem` beside its checksums file and no GitHub artifact attestation (the attestations
API returns 404 for the tarball digests), so the provenance bundle is the only signature there is to check.

## Not supported

`ossf/scorecard-action`'s inputs (`results_file`, `results_format`, `publish_results`, `repo_token`, `file_mode`)
and what the action does around the CLI: **publishing results to the Scorecard API** (so no public score, no
[badge](https://securityscorecards.dev)), its `policy.yml` that sets SARIF severity levels (`--policy-file`, copy one
into your repository if you want it), and the extra checks the action enables through environment variables. Not
exercised by this repository's test: a real scan (it needs the GitHub API, ADR-007); the test proves install, version
and the failure cases only.

## Adding a version

Renovate bumps the `default:` (marker `# renovate: datasource=github-releases ...` above it). The test workflow then
fails until someone adds both amd64 and arm64 checksums for the new version to the `case` table in `install.sh`:
take each from the release's `scorecard_checksums.txt`, confirm it with `hack/update-checksum.sh` and with
`cosign verify-blob-attestation` against that release's `multiple.intoto.jsonl` (the command in `install.sh`). Keep
every version in the table at a release that is at least 7 days old, not only the default. If a release's
provenance is signed by a different workflow than the SLSA generic generator, the identity in `install.sh` must
change in the same PR and the README say why.
