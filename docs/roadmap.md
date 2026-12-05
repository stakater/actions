# Roadmap

Stories are the unit of delivery. Each one must serve `docs/vision.md`.

## How we work

- **Story format:** *As a `<role>`, I want `<capability>`, so that `<value>`.* Each
  story has a **Done:** line a third party could check.
- **Lifecycle:** **📝 Draft** → **👍 Approved** (a human said build it) → **🔨 In
  progress** → **✅ Done** (Done line met, checks green, planning doc linked). Nothing
  moves from Draft to In progress without explicit approval.
- **One story at a time**, end to end. The full method: [method.md](method.md).
- Jira: epic SA-9816 (Hardened Actions), story SA-9916 (this repository).

## Phase 0 — method, decisions and the first actions

**Story DX.1 — the method and the decisions are written down** 🔨 *(merged #1 (1dc7b72), #7 (26741d1); reviewed ⚠️ see note; approved by the owner 2026-12-04: "follow the same strategy as kube-ward and other repos"; planning: [dx1-method](planning/dx1-method.md))*
*As a maintainer or a cold agent session, I want the method, vision, roadmap and ADRs
in the repo, so that nobody builds from unreviewed decisions or chat history.*
- **Done:** `CLAUDE.md`, `docs/method.md`, `docs/vision.md`, this roadmap,
  `docs/references.md`, `docs/planning/TEMPLATE.md` and ADR-001 to ADR-007 are on
  `main`; the owner has approved the vision and accepted or revised each ADR.
  Not Done yet: the vision is still 📝 Draft and ADR-001 to ADR-007 are still
  Proposed, although A.1–A.6 implement them. Accepting them is the owner's decision.

**Story DX.2 — `make verify` is the definition of done, locally and in CI** ✅ *(merged #1 (1dc7b72), #7 (26741d1); reviewed ⚠️ see note; approved 2026-12-04 with DX.1; planning: [dx1-method](planning/dx1-method.md))*
*As a contributor, I want one command that runs every check, the same in CI, and runs
after every agent edit, so that "done but unverified" cannot happen.*
- **Done:** `make verify` runs actionlint, zizmor (medium+), shellcheck on scripts and
  composite run blocks, the only-local-uses guard, the strict-mode check and
  `hack/*_test.sh`; CI runs exactly `make verify`; the verify hook runs it after edits
  in this repository only; each `hack/` check (check-uses, check-strict-mode,
  shellcheck-actions, verify-hook) has a test showing it fails on bad input for the
  stated reason.

**Story A.1 — the repository checks itself** ✅ *(merged #1 (1dc7b72); reviewed ⚠️ see note; approved 2026-12-04: "go fill it"; PR #1; planning: [a1-foundation](planning/a1-foundation.md))*
*As the owner, I want CI that rejects any third-party `uses:` and any insecure workflow
pattern in this repo, so that the repo meets the rule it enforces on others.*
- **Done:** `ci.yaml` installs actionlint, zizmor and shellcheck by pinned checksum
  and runs `make verify` on every PR and push to `main`; the guard's self-test shows it
  rejects `actions/checkout@v5`; Renovate config with a 7-day minimum release age.

**Story A.2 — vendored GitHub actions** ✅ *(merged #2 (d9cde1c); reviewed ⚠️ see note; approved 2026-12-04; PR #2; planning: [a2-vendored](planning/a2-vendored.md))*
*As a workflow author, I want checkout, upload/download-artifact and github-script from
our repo, exactly equal to upstream, so that the actions needing GitHub's runtime API
are reviewed code we own.*
- **Done:** the four are vendored by `hack/vendor.sh` with `UPSTREAM` files; CI proves
  the vendored files equal upstream at the recorded commit; each has a working test.

**Story A.3 — Go toolchain** ✅ *(merged #3 (1ac7856); reviewed ⚠️ see note; approved 2026-12-04; PR #3; planning: [a3-go](planning/a3-go.md))*
*As a Go project, I want `setup-go` and `setup-goreleaser` that verify what they
download and never cache, so that the toolchain building our binaries is trusted.*
- **Done:** both pass their tests on amd64 and arm64, including a bogus version and a
  wrong checksum failing for that reason; `GOTOOLCHAIN=local` is set.

**Story A.4 — container builds** ✅ *(merged #4 (35acdcb); reviewed ⚠️ see note; approved 2026-12-04; PR #4; planning: [a4-docker](planning/a4-docker.md))*
*As a workflow that builds images, I want login, QEMU, buildx and build-push from our
repo with images pinned by digest and no cache inputs, so that our image builds run
only reviewed code.*
- **Done:** a multi-arch image is built and pushed to a local registry and the
  `digest` output matches the registry; shell metacharacters in build-args reach the
  build unchanged; login with a wrong password fails.

**Story A.5 — GitHub and notification glue** ✅ *(merged #5 (cf32d1f); reviewed ⚠️ see note; approved 2026-12-04; PR #5; planning: [a5-glue](planning/a5-glue.md))*
*As a workflow author, I want our own slack-notify, repository-dispatch,
create-pull-request, semver-tag, check-semver-increased, helm-gh-pages and
ghcr-cleanup, so that no third-party code handles our tokens and webhooks.*
- **Done:** each supports exactly what callers use (listed in its README) and passes
  its tests against local fakes; `ghcr-cleanup` has a `dry-run`.

**Story A.6 — tool installers** ✅ *(merged #6 (d055f3d); reviewed ⚠️ see note; approved 2026-12-04; PR #6; planning: [a6-installers](planning/a6-installers.md))*
*As a workflow author, I want trivy, cosign, yq, helm, helm-unittest, kind and kubectl
installed by pinned checksum (and signature where published), so that no unverified
binary runs in our CI.*
- **Done:** each installs on amd64 and arm64, reports the right version, and fails on
  an unknown version and on a wrong checksum.

## Phase 1 — releases and callers

**Story DX.3 — adoption questions answered in the repository** 🔨 *(asked by the owner 2026-12-05: "answer each question separately … documented in the actions repo")*
*As a team about to migrate, I want to know how to migrate, what the tests prove, what
the security checks do and do not cover, and how the rule is enforced, so that nobody
adopts these actions on assumptions.*
- **Done:** `docs/migrating.md`, `docs/testing.md`, `docs/security-model.md`,
  `docs/enforcement.md` on `main`, each reviewed against the code.


**Story R.1 — first release and the release routine** ✅ *(v0.1.0 = 09de04a, immutable release, all 21 test workflows green on it; approved by the owner 2026-12-04: "go"; planning: [r1-release](planning/r1-release.md))*
*As a caller, I want a tagged release `v0.1.0` and a written release routine, so that I
can pin a SHA that means something.*
- **Done:** `docs/releasing.md`; `CHANGELOG.md` section for v0.1.0; the GitHub release
  exists on a commit of `main` after A.1–A.6 merged.

**Story M.1 — Reloader and Reloader Enterprise use only `stakater/actions`** 👍 *(approved by the owner 2026-12-05, to follow M.2; Jira SA-9915; planning: [m2-dotgithub](planning/m2-dotgithub.md) §Design 3)*
*As the Reloader team, I want our workflows to call only these actions, so that the
first product meets ADR-002.*
- **Done:** no third-party `uses:` in stakater/Reloader (master, v2) and
  stakater-ab/reloader-enterprise; their pipelines are green; the inline build cache
  is gone; goreleaser is pinned instead of `latest`.

**Story A.7 — the actions `stakater/.github` needs** 👍 *(approved 2026-12-05 with M.2; planning: [m2-dotgithub](planning/m2-dotgithub.md))*
*As the maintainer of the shared workflows, I want `pr-comment`, `setup-preflight`,
`setup-operator-sdk`, `setup-opm`, `setup-oras` and `setup-vale`, so that M.2 needs no
third-party action.* (Scope corrected by the plan review: `setup-uv` and
`download-run-artifact` are replaced by inline shell, ADR-003.)
- **Done:** the six actions merged with tests (negative cases asserting the reason),
  their tables covering every tool version callers pass today.

**Story A.8 — the shared composite actions move into `stakater/actions`** 📝 Draft *(owner decision 1 in [m2-dotgithub](planning/m2-dotgithub.md))*
*As a caller of the operator workflows, I want the 10 composite actions now loaded from
`stakater/.github` at `@main` to be versioned, tested actions here, so that a pinned
caller never runs untested composite changes.*
- **Done:** the 10 actions here with tests; `stakater/.github` pins them by SHA; released
  as v0.2.0 together with A.7.

**Story M.2 — `stakater/.github` reusable workflows use only `stakater/actions`** 🔨 *(approved by the owner 2026-12-05: "we start with adding to stakater/.github first"; planning: [m2-dotgithub](planning/m2-dotgithub.md))*
- **Done:** no third-party `uses:` in stakater/.github; the JavaScript-style Slack
  payloads in `publish_operator_image_and_bundle.yaml` are rewritten as JSON; the
  BuildKit v0.10.6 pin is dropped.

**Story M.3 — the remaining repositories, product repositories first** 📝 Draft *(Jira SA-9826)*

**Story E.1 — egress control without a third-party action** 📝 Draft
*As the owner, I want to limit where CI jobs can connect, so that a compromised step
cannot send secrets out.* Needs an ADR first: SA-9821 planned StepSecurity
harden-runner, which is third-party and conflicts with ADR-002.

**Story S.1 — the CI checks become merge gates** 📝 Draft
*As the owner, I want `main` to require the `verify` check, the tests of the changed
actions, and one approving review, so that no layer in `docs/security-model.md` is
"convention only" because of a missing gate.*
- Agent: an always-running aggregator job that passes only when the path-filtered test
  workflows that ran passed (a required check that never runs leaves PRs stuck); a
  CODEOWNERS file once the owner names the team.
- Owner: branch protection requiring `verify`, the aggregator and one review (this is the
  CODEOWNERS / review bullet in "Human steps" below).

**Story S.2 — the 7-day cooldown is checked, not remembered** 📝 Draft
*`hack/check-cooldown.sh` reads every pinned version (installer tables, `action.yml`
env, `UPSTREAM`, container digests) and fails if its upstream release is younger than 7
days; runs on PRs and weekly. Turns the "Cooldown" layer from convention into a check.*

**Story S.3 — "no caching" is checked** 📝 Draft
*A static check in `make verify` fails on any cache input, `actions/cache`, the cache
API, or `cache-from`/`cache-to` in an action or script, with a test that it fails.*

**Story S.4 — signatures for helm and helm-unittest** 📝 Draft
*Verify their GPG signatures against maintainer keys pinned in the repository, so they
are no longer sha256-only.*

**Story S.5 — callers verify a release** 📝 Draft
*Immutable releases already carry a signed release attestation (`gh release verify
v0.1.0 -R stakater/actions` passes). `docs/releasing.md` and `docs/migrating.md` give
callers that command, and the release routine runs it as its last check.*

**Story Q.1 — the outer audit runs on a schedule** 📝 Draft
*As the owner, I want a scheduled check that every pinned tool and vendored action has
no known advisory (OSV/trivy against the pinned versions) and is not overdue for an
update, that zizmor's online audits pass, that the OpenSSF Scorecard CLI runs (publishing it
needs `ossf/scorecard-action`, a third-party action: an ADR exception first), and
that callers pin a current release, so that "verified" stays true after merge.*

## Follow-ups from the reviews (📝 Draft, none blocking)

⚠️ **About "reviewed":** each of #1–#7 was reviewed at least twice by independent
review agents in the authoring session (read-only reviewers, separate from the authors),
and blockers were fixed before merge. Those reviews are **not recorded as GitHub
reviews**. Written evidence is partial: review-fix commits or PR sections exist for #1,
#3, #4 and #5; none is recorded for #2, #6 and #7. Branch protection on `main` does not
require an approving or code-owner review (checked 2026-12-04). From now on, record each
review as a PR comment (done from #8 on).

What the reviewers left as non-blocking:

- **setup-goreleaser:** no regression test that the cosign certificate identity is
  enforced (only the signature content is tested); its test hardcodes the default
  version, so a Renovate bump must edit the test too; it carries its **own copy** of the
  cosign version and checksum table, and no test checks it equals setup-cosign's
  (trivy, yq and kubectl are checked).
- **setup-trivy, setup-yq:** the artifact sha mismatch *after* the signed-file check has
  no negative test (needs a fake download server). Re-add trivy v0.77.0 on or after
  2026-12-08 (`/bump-tool`).
- **setup-kubectl:** relies on cosign's deprecated `--certificate`/`--signature`; a
  cosign bump may break it (fails closed).
- **setup-helm-unittest:** README says "the first HELM_PLUGINS entry is used, as helm
  does"; helm itself does not split the list. Fix the wording.
- **docker-build-push:** the private-repository provenance path (`mode=min`) is untested
  (this repository is public).
- **create-pull-request:** when a URL is refused only for carrying credentials, the
  redacted message looks like a match; say "(credentials in URL)". The token-as-header
  path is untested against a real git server.
- **ghcr-cleanup:** never run against real GHCR. Its first real use (reloader-enterprise
  unpublish) starts with `dry-run: true`, with `owner`/`package` set explicitly.
- **vendor.sh:** the `vendored:` date in UPSTREAM is not verified (metadata only).
- **Renovate:** the config has not been run through `renovate-config-validator` or seen
  opening a PR.

## Human steps (not stories; owner actions)

- Accept (or revise) ADR-001 to ADR-007 and approve the vision.
- CODEOWNERS team for this repository, and branch protection that requires an
  approving and a code-owner review (today it requires neither).
- Private vulnerability reporting on (SECURITY.md links to it).
- Turn on immutable releases and add a `v*` tag ruleset (block update and delete)
  before the first release (`docs/releasing.md`).
- Org-level allow-list "only `stakater/*` actions" in both organisations (SA-9822),
  after M.1–M.3.
