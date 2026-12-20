# A.9 — verified installers for the tools a component monorepo still fetches unverified

Story: `docs/roadmap.md` A.9 (👍 Approved by the owner on 2026-12-18, 🔨 In progress with
this PR). Driver: an inventory of a Stakater component monorepo's workflows (Crossplane
packages and functions, Helm charts, images) found five tools still installed outside
`stakater/actions`: the Crossplane CLI through `curl … install.sh | sh` (one job pins
`XP_VERSION=v2.1.4`, the rest take "current"), golangci-lint through
`golangci/golangci-lint-action` (passing `version: v2.10.1`), the KCL CLI by running it from
a container image pulled by tag (its `kcl.mod` declares `edition = "0.11.2"`), and
actionlint and zizmor for a workflow lint gate. `setup-kcl` was added to the story on
2026-12-18 while the PR was open, at the owner's request.

## Why (one paragraph)

`curl | sh` of an upstream install script runs unreviewed code and downloads whatever the
upstream's bucket serves for "current" today; the caller already met one consequence
(`crossplane render` and `crossplane beta validate` changed behaviour under it, so it had to
pin v2.1.4 by hand). `golangci/golangci-lint-action` is a third-party action that runs with
the job's token and caches (ADR-002, ADR-005). actionlint and zizmor, the tools that would
*check* those workflows, are not available from this repository either, so a caller cannot
run the same lint gate this repository runs on itself. A container image pulled by tag is
the same problem for the KCL CLI: whatever the registry serves for that tag runs, unverified.
Five installers close that gap.

## Governing constraints

- ADR-002: the four are composites of bash and `curl`; no `uses:` inside them.
- ADR-003: installers (kind 2). Callers run the tool themselves; nothing of
  `golangci-lint-action`'s run/cache/annotation logic is reproduced.
- ADR-004: a sha256 per version and architecture, taken from the upstream's published
  checksums and cross-checked (section "How each checksum was cross-checked"); an unknown
  version fails with "add its checksum to `<name>/install.sh`"; a wrong checksum fails with
  "sha256 mismatch"; every table entry is at least 7 days old (checked against the release
  dates below).
- ADR-005: no cache input, nothing written to the Actions cache. `golangci-lint-action`'s
  caching is deliberately not replaced; `golangci-lint` keeps its own on-disk cache for the
  duration of the job only.
- ADR-007: tests on `ubuntu-24.04` and `ubuntu-24.04-arm`, negative cases that assert the
  reason; no external service beyond the upstream download itself.
- CLAUDE.md invariant 5: inputs reach `install.sh` through `env:`; every run block starts
  with `set -euo pipefail`.

## Prior art

`docs/references.md` §7 (upstream checksum publication) and §6 (cooldown). The installer
pattern of A.6 (`setup-kind`: a bare binary; `setup-vale`: a tarball with the binary at a
path inside). Where an upstream publishes a GitHub artifact attestation (SLSA provenance
signed by its release workflow) this story uses it as the cross-check at table-writing
time, not at run time; see "Out of scope".

## Design

Five `setup-<tool>` composites, each `action.yml` calling `<name>/install.sh` with
`VERSION` in `env:`, a `version` input with a Renovate marker above its default, a `case`
table of sha256 per version and architecture, outputs `version` (with leading `v`) and
`path`, the binary installed into `$RUNNER_TEMP/<tool>-<v>/bin` and that directory appended
to `GITHUB_PATH`.

| Action | Upstream, download | Versions in the table (release date) | Default |
|---|---|---|---|
| `setup-crossplane` | `crossplane/cli`. From v2.3.0: `https://cli.crossplane.io/stable/<v>/bin/linux_<arch>/crossplane`. Before v2.3.0 the CLI lived in `crossplane/crossplane` and is `https://releases.crossplane.io/stable/<v>/bin/linux_<arch>/crank`; the script picks the host and binary name by version exactly as the upstream `install.sh` does, and always installs it as `crossplane`. | v2.5.1 (2026-12-10), v2.1.4 (2026-02-03) | v2.5.1 |
| `setup-golangci-lint` | `golangci/golangci-lint`, `golangci-lint-<v>-linux-<arch>.tar.gz`, binary at `golangci-lint-<v>-linux-<arch>/golangci-lint` | v2.16.0 (2026-12-09), v2.10.1 (2026-02-17) | v2.16.0 |
| `setup-kcl` | `kcl-lang/cli`, `kcl-v<v>-linux-<arch>.tar.gz`, binary `kcl` at the root | v0.13.3 (2026-10-28), v0.11.2 (2025-05-20) | v0.13.3 |
| `setup-actionlint` | `rhysd/actionlint`, `actionlint_<v>_linux_<arch>.tar.gz`, binary `actionlint` at the root | v1.7.12 (2026-03-30; also the version `ci.yaml` pins for `hack/install-tools.sh`; no newer release) | v1.7.12 |
| `setup-zizmor` | `zizmorcore/zizmor`, `zizmor-{x86_64,aarch64}-unknown-linux-gnu.tar.gz`, binary `zizmor` at the root | v1.33.1 (2026-11-22; also the version `ci.yaml` pins; no newer release) | v1.33.1 |

Callers and what they use:

- Crossplane CLI: `crossplane xpkg build/push`, `crossplane render`, `crossplane beta
  validate`. The caller's pinned job needs exactly v2.1.4 (the v2 CLI from `crossplane/cli`
  removed `beta validate` and renders functions through Docker). The installer supports both
  URL schemes so that job and the "current" jobs migrate without changing their commands.
- golangci-lint: `golangci/golangci-lint-action` with `version` and `working-directory`.
  The replacement is `setup-golangci-lint` plus `run: golangci-lint run` in that directory
  (`working-directory:` on the step). Not supported: `args`, `only-new-issues`,
  `problem-matchers`, `install-mode: goinstall`, the action's caching and its GitHub
  annotations. Go must be on `PATH` for `golangci-lint run` (`setup-go`); the installer itself
  does not need Go.
- KCL CLI: `kcl fmt`, `kcl test`, `kcl mod`, `kcl run` on the caller's modules, today from a
  container image. Replacement: `setup-kcl` plus the same `run:` lines. Not supported: the
  image's other bundled tools; `kcl mod` dependency downloads are the caller's.
- actionlint, zizmor: `actionlint` and `zizmor --min-severity medium .`, the same gate this
  repository's `make verify` runs. Not supported: `-pyflakes`, `-shellcheck` tools are the
  runner's or the caller's to install (shellcheck is preinstalled on `ubuntu-24.04`).

Not changing: `hack/install-tools.sh` and `ci.yaml` keep installing this repository's own
lint tools by their own pins (this repository cannot `uses:` its own actions in `ci.yaml`
before they exist on `main`; switching `ci.yaml` to `setup-actionlint`/`setup-zizmor` is a
follow-up once released). No `setup-shellcheck` (preinstalled on GitHub's Ubuntu runners;
add one if a caller needs a pinned version). Linux only; no "latest"; no signature check at
run time (see "Out of scope").

### How each checksum was cross-checked (2026-12-18)

Every sha256 in the tables comes from an upstream-published source, never from hashing a
download alone. For each entry two independent sources agreed, and in addition the asset
was downloaded on a machine outside GitHub and hashed with `shasum -a 256` (both
architectures, every version):

| Tool | Source 1 (what the table cites) | Source 2 | Local hash |
|---|---|---|---|
| crossplane v2.5.1 | `cli.crossplane.io/stable/v2.5.1/bin/linux_<arch>/crossplane.sha256` | none independent of the bucket: the GitHub release has no assets and the upstream publishes no signature or attestation, so `hack/update-checksum.sh` cannot apply. The `.sha256` file and the binary come from the same bucket; the pin fixes the bytes reviewed today, nothing more. | agrees (amd64 `00e56a7a…`, arm64 `928f079f…`) |
| crossplane v2.1.4 | `releases.crossplane.io/stable/v2.1.4/bin/linux_<arch>/crank.sha256` | same limitation | agrees (amd64 `6bd5e1bf…`, arm64 `c8823593…`) |
| golangci-lint v2.16.0, v2.10.1 | release asset `golangci-lint-<v>-checksums.txt` | GitHub's recorded asset digest (`hack/update-checksum.sh golangci/golangci-lint <tag> <asset>`), and `gh attestation verify <tarball> --repo golangci/golangci-lint`: SLSA provenance signed by `…/golangci-lint/.github/workflows/release.yml@refs/tags/<v>` lists the tarball with this digest | agrees |
| kcl v0.13.3, v0.11.2 | release asset `cli_<v>_checksums.txt` | GitHub's recorded asset digest for v0.13.3 (`hack/update-checksum.sh kcl-lang/cli v0.13.3 <asset>`); v0.11.2 predates GitHub recording digests, so its second source is the local hash only. No signature or attestation: kcl-lang/cli releases with GoReleaser without signing (checked) | agrees (both versions, both arches) |
| actionlint v1.7.12 | release asset `actionlint_1.7.12_checksums.txt` | GitHub's recorded digest (`hack/update-checksum.sh`); `gh attestation verify`, signer `…/actionlint/.github/workflows/release.yaml@refs/tags/v1.7.12`; and the amd64 value equals `ACTIONLINT_SHA256` in `ci.yaml` | agrees |
| zizmor v1.33.1 | GitHub's recorded asset digest (`hack/update-checksum.sh zizmorcore/zizmor v1.33.1 <asset>`); zizmor publishes no checksums file and no per-asset `.sha256` (checked: both return 404) | `gh attestation verify <tarball> --repo zizmorcore/zizmor`: SLSA provenance signed by `…/zizmor/.github/workflows/release-binaries.yml@refs/tags/v1.33.1` lists both Linux tarballs with these digests; the amd64 value equals `ZIZMOR_SHA256` in `ci.yaml` | agrees |

## Checks (red first)

Action level, one workflow per installer, `.github/workflows/test-setup-<tool>.yaml`,
`permissions: {}`, triggered on `pull_request` for `<name>/**` and itself plus
`workflow_dispatch`, plain-git bootstrap, matrix `ubuntu-24.04` × `ubuntu-24.04-arm`:

- `install`: every table version, and one without the leading `v`; asserts the `version`
  output, that `command -v <tool>` is `<path output>/<tool>`, and that the tool prints the
  requested version (`crossplane version --client`, `golangci-lint version`,
  `kcl version`, `actionlint -version`, `zizmor --version`).
- `default-and-failures`: the default installs and prints its version; then `install.sh` is
  run directly and must fail *with the stated reason*: `VERSION=v0.0.0-bogus` → `no checksum
  for <tool> v0.0.0-bogus linux/`; `RUNNER_ARCH=X86` → `supports linux/amd64 and linux/arm64
  only, not Linux/X86`; a copy with every `sha=` zeroed → `sha256 mismatch for <asset>`.
  `setup-crossplane` also runs the zeroed copy at v2.1.4 so the `crank` URL scheme's
  mismatch message is exercised.

Static: `make verify` (actionlint, zizmor, shellcheck on the five scripts and run blocks,
only-local-uses, strict mode, check-public). No `hack/` script changes, so no unit test.

Manual verification, done by the author on 2026-12-18 and recorded in the PR: each
`install.sh` run on macOS with a fake runner environment (`RUNNER_OS=Linux`,
`RUNNER_ARCH=X64`, temp `GITHUB_PATH`/`GITHUB_OUTPUT`, `sha256sum` shimmed to `shasum -a
256`) downloads from the stated URL and passes the checksum; the Linux binaries themselves
cannot run there, so "prints the version" is only proven by the test workflows.

## Human steps and outward-facing actions

Review and merge of the PR; the next release (`docs/releasing.md`), which is when the
caller can pin these. Nothing in repository or organisation settings.

## Out of scope

- Verifying the GitHub artifact attestations at run time. golangci-lint, actionlint and
  zizmor each attest their release assets (sigstore, signed by the release workflow). This
  story uses the attestation as the cross-check when a checksum enters the table; checking
  it in `install.sh` would need either an authenticated `gh attestation verify` (a token input
  no installer has today) or the unauthenticated attestations API (rate-limited per IP, so
  flaky on shared runners) plus cosign. Recorded in the roadmap follow-ups; the pinned sha256
  already fixes the bytes (same stance as `setup-vale`).
- A `setup-shellcheck`; switching this repository's `ci.yaml` to the new installers.
- Replacing what `golangci-lint-action` does beyond installing (annotations, only-new-issues,
  cache).
- The caller's migration itself (its own PR, after a release here).

## Done means

Roadmap A.9 Done line: the five actions merged with their test workflows green on amd64
and arm64 (every negative case failed for its reason, read from the log), tables covering
the caller's pinned versions and the current release, checksums cross-checked as above;
`README.md` Actions index, `docs/migrating.md` table, `CHANGELOG.md` `Unreleased` and the
five action READMEs written; `make verify` green. Open ⚠️: attestations not verified at
run time (follow-up above).
