# A.8 — the actions stakater/hardened-images still needs

Story: `docs/roadmap.md` A.8 (requested by the owner 2026-12-05, relayed by the
hardened-images session; approved by the owner 2026-12-05: "Yes: approve, merge, cut v0.3.0"). Driver: the
hardened-images migration pull request (stakater/hardened-images#261) moved every
replaceable action to `stakater/actions` v0.1.0 and left six third-party uses marked as
gaps: `actions/attest-build-provenance` (2), `actions/upload-pages-artifact`,
`actions/deploy-pages`, `github/codeql-action/upload-sarif` and `ossf/scorecard-action`.

## Why (one paragraph)

hardened-images must use only `stakater/actions` (ADR-002), and it is the first public
caller to try. Four of its six remaining third-party uses can be replaced today; one
(`upload-pages-artifact`) needs no action at all; one (Scorecard) cannot be replaced
without losing what it is for. Writing that down per gap stops each caller from
rediscovering it.

## Governing constraints

- ADR-002: callers reference `stakater/actions/<name>@<sha>`; this repo's tests use only
  `./<name>`; no `uses:` inside an action file. That rules out an own composite
  `upload-pages-artifact`, which would have to call `upload-artifact`.
- ADR-003: own replacement first, vendor only what needs GitHub's runtime API. Vendored
  code only from `hack/vendor.sh`, node actions only, owners allow-listed (`actions` is;
  `github` is not, and this story does not need it, see `upload-sarif` below).
- ADR-004: every vendored tag has a GitHub release at least 7 days old.
- ADR-005: none of these actions caches.
- ADR-007: tests on every PR touching the action; negative cases fail for a stated
  reason; no real external service. See "Checks" for what that leaves untested.
- CLAUDE.md "This repository is public": no internal names or tracker keys.

## Prior art

References §2 (running upstream code from a repository we control) for the two vendored
actions, as in A.2. The own-replacement pattern of A.5/A.7 (`pr-comment`: logic in a
script, a fake `gh` in `testdata/`) for `upload-sarif`. A.7's precedent for "inline shell
instead of an action" (`setup-uv`, `download-run-artifact` were dropped that way).

## What hardened-images uses (read 2026-12-05, `main` and `chore/stakater-actions`)

| Upstream | Where | Inputs used | Outputs used |
|---|---|---|---|
| `actions/attest-build-provenance` v4.2.2 | `build-certify.yaml` (2 steps) | `subject-name`, `subject-digest`, `push-to-registry: true` | none |
| `actions/upload-pages-artifact` v5.0.0 | `site.yaml`, build job | `path: _site/` | none |
| `actions/deploy-pages` v5.0.1 | `site.yaml`, deploy job | none | `page_url` |
| `github/codeql-action/upload-sarif` v4.39.5 | `scorecard.yaml`, the Scorecard job | `sarif_file` | none |
| `ossf/scorecard-action` v2.6.0 | `scorecard.yaml` | `results_file`, `results_format: sarif`, `publish_results: true` | none |

`github/codeql-action` `init` and `analyze` are not used by hardened-images, so they are
not part of this story.

## Design

### `attest` (vendored `actions/attest` v4.2.2) — PR 1

`actions/attest-build-provenance` v4 is a **composite** wrapper whose one step is
`uses: actions/attest@<sha>` with every input passed through and
`NODE_OPTIONS=--max-http-header-size=32768` in the step's env. `vendor.sh` refuses
composite actions and nested `uses` (ADR-003), and should. `actions/attest` is the node
action underneath; with no predicate or SBOM input it generates the same SLSA build
provenance. So vendor `actions/attest` v4.2.2 (release 2026-08-04) as `attest/`.
Callers change the action name only and add the env line the wrapper set. The wrapper at
v4.2.2 pins `actions/attest` v4.2.1; v4.2.2 differs by dependency bumps
(`@sigstore/oci` 0.7.1 to 0.7.2, brace-expansion, ip-address).

`vendor.sh` refuses it today: its `action.yml` says `main: ./dist/index.js`, and the
check wants a path starting with `dist/`. The path is under `dist/`; the check is too
literal. Fix: strip leading `./` before the check (red first in `hack/vendor_test.sh`:
`./dist/index.js` is accepted, `./dist/../evil.js` and `./index.js` are still refused).

### `deploy-pages` (vendored `actions/deploy-pages` v5.0.1) and the Pages artifact — PR 2

`deploy-pages` is a node action (release 2026-09-01): vendor it as `deploy-pages/`.

`actions/upload-pages-artifact` is a composite: `tar` of the directory (dereferencing
links, excluding `.git`, `.github` and, by default, dot files) into
`$RUNNER_TEMP/artifact.tar`, then `actions/upload-artifact` with name `github-pages`,
`retention-days: 1`, `if-no-files-found: error`. It cannot be vendored (composite) and
an own composite cannot call `upload-artifact` (ADR-002). No new action: the same two
steps go in the caller, written out in `docs/migrating.md`.

### `upload-sarif` (own) — PR 3

`codeql-action/upload-sarif` does one API call for a single file: gzip and base64 the
SARIF and `POST /repos/{owner}/{repo}/code-scanning/sarifs` with `commit_sha` and `ref`,
then poll `GET .../code-scanning/sarifs/{id}` until processing completes (upstream waits
by default). That is a short bash script with `gh api`, so an own replacement (ADR-003
kind 1), and the `github` owner does not need to be allow-listed.

- Inputs: `sarif_file` (required, upstream's name so callers change nothing else),
  `token` (default `github.token`; needs `security-events: write`).
- Commit and ref: `GITHUB_SHA` and `GITHUB_REF`, as upstream uses by default.
- Fails on: a missing or non-JSON file, an API error on upload, processing status
  `failed` (with the API's errors). Still `pending` after about 2 minutes: a warning,
  and the step succeeds, as upstream does.
- Not supported: a directory of SARIF files, `category`, `ref`/`sha` overrides,
  `checkout_path`, `wait-for-processing: false`, outputs.

### OpenSSF Scorecard — no action, a decision for the owner

With `publish_results: true`, the Scorecard API rejects results unless every step of the
job running `ossf/scorecard-action` is one of `actions/checkout`,
`actions/upload-artifact`, `github/codeql-action/upload-sarif`, `ossf/scorecard-action`,
`step-security/harden-runner` (ossf/scorecard-action v2.6.0 README, "Workflow
Restrictions"). The list names upstream repositories, so `stakater/actions` copies in
that job get the results rejected (by default only a warning; the publish fails). No
action here can change that. Other jobs of the workflow are not restricted (the same
README puts a `run:` step in a second job), and only the Scorecard job may hold
`id-token: write`.

Options for the owner:

1. **Keep the Scorecard job as a documented exception** (today's state): five upstream
   actions, allowed by name in that one file. Nothing to build.
2. **Shrink the exception** (recommended): the Scorecard job keeps only
   `ossf/scorecard-action` and `actions/upload-artifact` (plus `actions/checkout` and
   `step-security/harden-runner` if kept), and a second job downloads the SARIF with
   `stakater/actions/download-artifact` and uploads it with `stakater/actions/upload-sarif`.
   The third-party job then no longer needs `security-events: write`, and
   `github/codeql-action` leaves the repository. ⚠️ Whether the Scorecard job still needs
   `actions/checkout` (the action reads the repository through the API by default,
   `file_mode: archive`) is not verified; verify on a branch run before dropping it.
3. **Run Scorecard without publishing**: an installer `setup-scorecard` (needs its own
   story) and a `run:` step, SARIF uploaded with `upload-sarif`. No third-party action at
   all, but no public Scorecard result and no badge.

## Checks (red first)

- Unit, `hack/vendor_test.sh` (PR 1): a fixture with `main: ./dist/index.js` is vendored
  (fails before the fix with `runs.main is "./dist/index.js", want a file under dist/`);
  `./dist/../evil.js` and `./index.js` are still refused.
- `test-vendored.yaml` (every PR): `hack/verify-vendored.sh` re-vendors `attest` and
  `deploy-pages` and fails on any byte difference or a release younger than 7 days.
- `test-vendored.yaml`, `attest` job (amd64, arm64): with no `id-token: write`, the
  action fails before anything is signed or published. ⚠️ The success path is not tested
  here: it would write a permanent entry to the public Sigstore transparency log and
  an attestation on this repository. First real use: hardened-images `build-certify`.
- `test-vendored.yaml`, `pages` job: the `run:` recipe from `docs/migrating.md` plus
  `./upload-artifact` produces a `github-pages` artifact holding one `artifact.tar` with
  the expected files (dot files excluded); then `./deploy-pages` with no `id-token` and
  no `pages: write` fails before deploying. ⚠️ A real deploy is not tested: this
  repository has no Pages site, and creating one is an owner setting. First real use:
  hardened-images `site.yaml`.
- `test-upload-sarif.yaml` (amd64): `upload-sarif/testdata/test.sh` runs the script
  against a fake `gh`: the posted body has `commit_sha`, `ref` and a `sarif` that
  decodes back to the file; processing `failed`, a missing file, a non-JSON file and an
  API error each fail with their reason; `pending` to the end warns and succeeds. Then
  the action itself runs once through `uses: ./upload-sarif` with the fake on `PATH`.

## Human steps and outward-facing actions

- The owner approves the story (on its PR) and reviews each implementation PR; merging
  and cutting a release are the owner's.
- Scorecard: the owner picks option 1, 2 or 3 above; hardened-images then changes
  `scorecard.yaml` in its own repository.
- Migrating hardened-images to the new actions is that repository's change, after a
  release.

## Out of scope

- `github/codeql-action` `init`/`analyze` (no caller uses them here; CodeQL analysis
  would be a vendored or installer decision of its own, and `github` is not an
  allow-listed vendor owner).
- An own `upload-pages-artifact` action (not possible without `uses:`, ADR-002).
- `setup-scorecard` (only if the owner picks option 3; its own story).
- `attest` SBOM and custom-predicate modes are present (vendored code is whole) but not
  tested here; hardened-images uses cosign for those.

## Done means

The roadmap Done line; `make verify` green; `test-vendored` and `test-upload-sarif` green
on their PRs; README index, `docs/migrating.md` rows, `docs/testing.md` counts and
`CHANGELOG.md` updated in each PR.
