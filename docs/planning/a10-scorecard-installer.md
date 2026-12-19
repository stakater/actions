# A.10 — a verified installer for the OpenSSF Scorecard CLI

Story: `docs/roadmap.md` A.10 (👍 Approved by the owner on 2026-12-18, 🔨 In progress with
this PR). Driver: a component monorepo (Crossplane packages and functions, Helm charts,
images) is moving its pipelines to `stakater/actions` and wants a compliance job that runs
OpenSSF Scorecard on a schedule and sends the result to code scanning. The owner's
direction for that work: "the goal is to improve the pipeline security, hardening, speed and
compliance". The A.8 plan (`a8-hardened-images-gaps.md`, "OpenSSF Scorecard") left three
options to the owner; this story is its option 3, `setup-scorecard`, which A.8 named as "its
own story".

## Why (one paragraph)

Scorecard is the one compliance check Stakater repositories could not run without a
third-party action: `ossf/scorecard-action` runs with the job's token, and with
`publish_results: true` its API accepts only five named upstream actions in the job, so the
job stays a documented exception to ADR-002 (A.8, options 1 and 2). A caller that wants the
checks and the SARIF in code scanning, but not the public score, can run the CLI itself; it
then needs the CLI installed by pinned checksum, like every other tool here. Scorecard also
publishes signed SLSA provenance for its release assets, so the installer can verify a
signature at run time (ADR-004), which only trivy, yq, kubectl and goreleaser do today.

## Governing constraints

- ADR-002: a composite of bash, `curl` and the cosign this repository installs; no `uses:`
  inside it.
- ADR-003: an installer (kind 2). The caller runs `scorecard` and `upload-sarif` itself;
  nothing of `scorecard-action`'s publishing or policy logic is reproduced.
- ADR-004: a sha256 per version and architecture from the upstream's published
  `scorecard_checksums.txt`, cross-checked (section "How each checksum was cross-checked");
  the upstream's keyless signature (SLSA provenance, a sigstore bundle) verified at run time
  with a cosign installed by pinned checksum (`setup-cosign/install.sh`); an unknown version
  fails with "add its checksum to `setup-scorecard/install.sh`"; a wrong checksum fails with
  "sha256 mismatch"; both table entries are older than 7 days (release dates below).
- ADR-005: no cache input, nothing written to the Actions cache.
- ADR-007: tests on `ubuntu-24.04` and `ubuntu-24.04-arm`, negative cases that assert the
  reason; no external service beyond the upstream download and the Sigstore TUF root, which
  `setup-trivy` and `setup-yq` already depend on.
- CLAUDE.md invariant 5: `VERSION` and `COSIGN_VERSION` reach `install.sh` through `env:`;
  every run block starts with `set -euo pipefail`.

## Prior art

`docs/references.md` §7 (upstream checksum and sigstore publication) and §6 (cooldown).
The installer pattern of `setup-trivy` and `setup-yq` (A.6): cosign from `setup-cosign`'s
script into a temp dir, `COSIGN_VERSION` pinned in `action.yml` and required by the test to
equal `setup-cosign`'s default, the signer identity pinned. Scorecard differs in what is
signed: not the checksums file but an in-toto statement whose subjects are the assets, so
the check is `cosign verify-blob-attestation` on the tarball, and the identity is the SLSA
generic generator's reusable workflow with the certificate's source-repository and
source-ref claims pinned to `ossf/scorecard` and `refs/tags/<v>` (the same claims
`slsa-verifier` checks).

## Design

One composite, `setup-scorecard/action.yml`, calling `setup-scorecard/install.sh` with
`VERSION` and `COSIGN_VERSION` in `env:`, a `version` input with a Renovate marker above
its default, a `case` table of sha256 per version and architecture, outputs `version`
(with leading `v`) and `path`, the binary installed into `$RUNNER_TEMP/scorecard-<v>/bin`
and that directory appended to `GITHUB_PATH`.

| Upstream, download | Versions in the table (release date) | Default |
|---|---|---|
| `ossf/scorecard`, `scorecard_<v without v>_linux_<arch>.tar.gz`, binary `scorecard` at the root | v5.7.0 (2026-11-19), v5.6.0 (2026-10-12) | v5.7.0 (29 days old on 2026-12-18) |

`install.sh`, in order: resolve arch and the pinned sha; download the tarball; `sha256sum -c`
against the pin ("sha256 mismatch for `scorecard_<v>_linux_<arch>.tar.gz`"); install cosign
through `../setup-cosign/install.sh`; download `multiple.intoto.jsonl`;
`cosign verify-blob-attestation <tarball> --bundle multiple.intoto.jsonl --type slsaprovenance
--certificate-identity-regexp '^https://github\.com/slsa-framework/slsa-github-generator/\.github/workflows/generator_generic_slsa3\.yml@refs/tags/v[0-9.]+$'
--certificate-oidc-issuer https://token.actions.githubusercontent.com
--certificate-github-workflow-repository ossf/scorecard --certificate-github-workflow-ref refs/tags/<v>`
("provenance check failed"); extract `scorecard`; install. The generator tag is matched by
an anchored regular expression because it is the upstream's choice per release (v2.1.0 for
both table entries) and the two pinned claims, not the generator tag, bind the provenance to
the release.

The caller and what it uses: a scheduled workflow, `setup-scorecard`, then
`scorecard --repo=github.com/<owner>/<repo> --format sarif --show-details > results.sarif`
with `GITHUB_AUTH_TOKEN` = `github.token` and `ENABLE_SARIF=1` (the CLI refuses `--format
sarif` without that variable; `options/options.go`, `isSarifEnabled`), then `upload-sarif`
with `security-events: write`, in the same job (no `ossf/scorecard-action` step, so the
Scorecard API's job restrictions do not apply).

Not supported, stated in the README: publishing to the Scorecard API (no public score, no
badge), `scorecard-action`'s inputs and its `policy.yml`, the extra checks it enables by
environment variable. Linux only; no "latest".

Not changing: `upload-sarif` (its README's Scorecard section stays correct for callers that
keep the action), `setup-cosign`, `hack/`.

### How each checksum was cross-checked (2026-12-18)

Every sha256 in the table comes from the upstream's published `scorecard_checksums.txt`. For
each of the four entries three further sources agreed:

| Source | How | Result |
|---|---|---|
| GitHub's recorded asset digest | `hack/update-checksum.sh ossf/scorecard v5.7.0 scorecard_5.7.0_linux_amd64.tar.gz` (and the arm64 and v5.6.0 assets) | agrees, all four |
| The signed SLSA provenance | the subjects of `multiple.intoto.jsonl` (decoded from the bundle's DSSE payload) list each tarball with this digest; `cosign verify-blob-attestation` (cosign v3.1.6, itself checked against `cosign_checksums.txt`) with the identity flags above reports `Verified OK` for all four tarballs, and fails for a wrong identity ("no matching CertificateIdentity"), a wrong source repository ("expected GithubWorkflowRepository"), a wrong ref ("expected GithubWorkflowRef") and a tarball of another release ("provided artifact digests do not match digests in statement") | agrees, all four |
| A download hashed outside GitHub | `shasum -a 256` on a developer machine | agrees, all four |

Values: v5.7.0 amd64 `3b08ec0a…8235d3`, arm64 `4e1e472e…3581e2`; v5.6.0 amd64
`19bde071…2dd9a`, arm64 `3eacaceb…ec5951` (full values in `install.sh`).

`gh attestation verify` does not apply: the GitHub attestations API returns 404 for these
digests (Scorecard uses the SLSA generator, not `actions/attest`). No `.sig`/`.pem` is
published beside the checksums file.

## Checks (red first)

Action level, `.github/workflows/test-setup-scorecard.yaml`, `permissions: {}`, triggered on
`pull_request` for `setup-scorecard/**`, `setup-cosign/**` and itself plus
`workflow_dispatch`, plain-git bootstrap, matrix `ubuntu-24.04` × `ubuntu-24.04-arm`:

- `install`: v5.7.0, v5.6.0 and `5.7.0` (no leading `v`); asserts the `version` output, that
  `command -v scorecard` is `<path output>/scorecard`, and that `scorecard version` prints the
  requested version.
- `default-and-failures`: the default installs and prints its version; `COSIGN_VERSION` in
  `action.yml` equals `setup-cosign`'s default; then `install.sh` is run directly and must
  fail *with the stated reason*: `VERSION=v0.0.0-bogus` → `no checksum for scorecard
  v0.0.0-bogus linux/`; `RUNNER_ARCH=X86` → `supports linux/amd64 and linux/arm64 only, not
  Linux/X86`; a copy with every `sha=` zeroed → `sha256 mismatch for scorecard_`; a copy whose
  identity names another generator workflow → `failed to verify certificate identity: no
  matching CertificateIdentity`; a copy pinning another source repository → `expected
  GithubWorkflowRepository to be "other/repository"`; and, last, the cosign pin in
  `setup-cosign/install.sh` zeroed → `sha256 mismatch for cosign-linux-`.

Static: `make verify` (actionlint, zizmor, shellcheck on the script and run block,
only-local-uses, strict mode, check-public). No `hack/` script changes, so no unit test.

Manual verification, done by the author on 2026-12-18 and recorded in the PR: the cosign
command of `install.sh` run on macOS against the downloaded tarballs and bundles, positive
and negative (table above). The Linux binary cannot run there, so "prints the version" is
proven by the test workflows only.

## Human steps and outward-facing actions

Review and merge of the PR; the next release (`docs/releasing.md`), which is when the
caller can pin the action. Nothing in repository or organisation settings. The caller
decides whether losing the public Scorecard score and badge (option 3) is acceptable; if
not, option 2 of the A.8 plan stands.

## Out of scope

- Publishing results to the Scorecard API: that needs `ossf/scorecard-action` in the job
  (A.8, options 1 and 2) and is a decision of the caller.
- A reusable Scorecard workflow (ADR-008): one `setup-scorecard` + `run:` + `upload-sarif`
  job is a candidate step for a standard pipeline, after ST.2.
- Running a real scan in the test (needs the GitHub API with a token, ADR-007).
- `setup-cosign`'s own trust (its signature cannot be checked without a cosign we already
  trust, `setup-cosign/README.md`).

## Done means

Roadmap A.10 Done line: `setup-scorecard` merged with its test workflow green on amd64 and
arm64 (every negative case failed for its reason, read from the log), a table covering the
current release and the previous one, each checksum cross-checked as above and the
provenance verified at run time; `README.md` Actions index, `docs/migrating.md` row for
`ossf/scorecard-action`, `docs/security-model.md` signature list, `CHANGELOG.md`
`Unreleased` and the action README written; `make verify` green. Open ⚠️: none beyond the
"Not supported" list.
