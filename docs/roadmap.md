# Roadmap

Stories are the unit of delivery. Each one must serve `docs/vision.md`.

## How we work

- **Story format:** *As a `<role>`, I want `<capability>`, so that `<value>`.* Each
  story has a **Done:** line a third party could check.
- **Lifecycle:** **📝 Draft** → **👍 Approved** (a human said build it) → **🔨 In
  progress** → **✅ Done** (Done line met, checks green, planning doc linked). Nothing
  moves from Draft to In progress without explicit approval.
- **One story at a time**, end to end. The full method: [method.md](method.md).

## Phase 0 — method, decisions and the first actions

**Story DX.1 — the method and the decisions are written down** 🔨 *(merged #1 (1dc7b72), #7 (26741d1); reviewed ⚠️ see note; approved by the owner 2026-12-04: "follow the same strategy as our other repos"; planning: [dx1-method](planning/dx1-method.md))*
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

## Phase 2 — one standard pipeline per kind (ADR-008, ADR-009)

Direction set by the owner on 2026-12-05: standardize first, then migrate every repository
to the standard, and enforce it with no bypass. Evidence:
[ci-survey-2026-12-05](evidence/ci-survey-2026-12-05.md).

**Story ST.0 — prove a standard workflow can use this repository's actions at its own commit** ✅ *(proven for branch, tag and SHA from both organisations, released in v0.4.0 = 804e402; spike for ADR-008 §5; approved by the owner 2026-12-05: "go … start ST.0"; planning: [st0-own-commit](planning/st0-own-commit.md))*
*As the author of the standard workflows, I want a called workflow to check out this
repository at its own commit and run its actions from there, so that workflows and
actions are always reviewed and released together.*
- **Done:** a test caller repository runs a reusable workflow from a branch here; the log
  shows the checked-out SHA equals the called workflow's commit, for a branch and for a
  release tag; the result (or the fallback) is written into ADR-008.

**ST.1 — the `go-service` standard, piloted on Reloader** was split by the owner on
2026-12-06 into ST.1a–c: the PR side needs no secrets and can ship first; the release side
must meet `docs/threat-model-publishing.md` and needs owner settings.

**Story ST.1a — the `go-service` PR workflow, Reloader v2 PRs on it** 🔨 *(approved by the owner 2026-12-06: "Split, start ST.1a"; planning: [st1a-go-service-pr](planning/st1a-go-service-pr.md))*
*As the Reloader team, I want my pull requests checked by the one Go-service standard,
so that our PR CI is reviewed here, verified, and the same as every other Go service.*
- **Done:** `.github/workflows/go-service-pr.yaml` here runs the kind's build contract
  (`verify lint test docker-build helm-lint helm-test test-e2e`) with a read-only token
  and no secrets; a fixture service in `stakater/actions-e2e` passes on it and fails for
  the stated reason on each negative case; `docs/pipelines.md` documents the contract;
  Reloader `v2` replaces `pull_request.yaml` and `pull_request-helm.yaml` with one thin
  caller and its PRs pass on it.

**Story ST.1b — the `go-service` release workflow, images only, on test repositories** 🔨 *(approved by the owner 2026-12-07: "start ST.1b"; scoped to a thin slice the same day: "Thin slice first"; planning: [st1b-go-service-release](planning/st1b-go-service-release.md))*
*As the owner, I want the release side (build → verify → publish, signing, SBOM,
vulnerability gate, tag created by a person through the workflow) proven end to end for
images on a test repository, so that no real artifact is published before the threat
model is met, and charts and binaries extend a tested design.*
- **Done:** `go-service-release.yaml` here builds without credentials, verifies (SBOM,
  vulnerability gate) without credentials, publishes to GHCR by digest, signs and attests,
  then tags and releases as the release app; `github-app-token` added; on
  `stakater/actions-e2e` the positive run and seven negative cases fail or pass for the
  stated reason; threat-model statuses updated.

**Story ST.1d — the `go-service` release adds charts (OCI and gh-pages)** 📝 Draft
- **Done:** the release publishes the chart(s) `make helm-package` writes, to OCI on GHCR
  and to a gh-pages repository, signed, proven on `stakater/actions-e2e`.

**Story ST.1e — the `go-service` release adds binaries, Docker Hub, floating tags, downstream dispatch and notifications** 📝 Draft
- **Done:** each added with its threat-model requirement (P11 for the dispatch token and
  webhook) and a negative test, proven on `stakater/actions-e2e`.

**Story ST.1c — Reloader releases through the standard** 📝 Draft *(after ST.1b, ST.1d, ST.1e and the owner steps ST.1b lists)*
- **Done:** Reloader `v2` holds thin callers only (or owned, expiring exceptions) and has
  released through them, to its current destinations unchanged; the frozen `v1` line
  follows in a second step.

**Story ST.2 — `pipeline-policy` check, in report mode** 📝 Draft
*As the owner, I want a check that fails any repository whose workflows are not thin
callers of its kind, with owned, expiring exceptions, so that the standard is
enforceable (ADR-009 control 3).*
- **Done:** the check and `exceptions.yaml` here with tests (it fails on each kind of
  violation it claims to catch); run in report mode on the pilot.

**Story ST.3 — the `go-operator` standard** 📝 Draft
*As a team owning an operator, I want one standard including the OLM bundle, catalog and
the optional certification, so that the largest group of repositories shares one
pipeline.*
- **Done:** the standard here with tests; one operator repository migrated as the pilot.

**Story ST.4 — the remaining kinds** 📝 Draft *(`docs`, `helm-chart`, `go-cli`, `node-app`, `container-image`, `terraform-*`; one story each when picked up)*
- **Done:** each kind's standard here with tests and one repository migrated per kind.

M.1 (Reloader) is delivered through ST.1 for `v2`, then the frozen line; the Reloader
Enterprise release repository stays an exception until a kind fits it. M.3 is delivered
through ST.3 and ST.4. A.7's actions are building blocks of ST.1 (`setup-oras`), ST.3
(operator installers) and ST.4 (`setup-vale`, `pr-comment`).

**Story ST.5 — enforcement switched on** 📝 Draft *(owner steps for ADR-009 controls 1, 2, 4, 6)*
- **Done:** ADR-009 controls in place in both organisations, in the order it gives; the
  scheduled audit reports no violation outside `exceptions.yaml`.

## Phase 1 — releases and callers

**Story A.7 — verified installers for the operator and docs tool chain, and `pr-comment`** 🔨 *(approved by the owner 2026-12-05 with M.1/M.2: "go for M.1, migrate Reloader to stakater actions but we start with adding to stakater/.github first"; re-confirmed by the owner after the M.2 reframe on 2026-12-05 ("yes A.7 still stands"); PRs #12, #13; planning: [a7-operator-installers](planning/a7-operator-installers.md))*
*As the maintainer of the shared pipelines, I want verified installers for preflight,
operator-sdk, opm, oras and vale, and an own replacement for mshick/add-pr-comment, so
that the operator and docs pipelines need no third-party action.*
- **Done:** the six actions merged with tests (negative cases asserting the reason), their
  tables covering every tool version callers pass today.

**Story A.8 — the actions stakater/hardened-images still needs** 🔨 *(requested by the owner 2026-12-05, relayed by the hardened-images session; approved by the owner 2026-12-05, asked by the hardened-images session: "Yes: approve, merge, cut v0.3.0"; planning: [a8-hardened-images-gaps](planning/a8-hardened-images-gaps.md))*
*As the maintainer of stakater/hardened-images, I want build provenance, the GitHub Pages
deploy and the SARIF upload from `stakater/actions`, so that its workflows use no
third-party action except where a third party's own rules forbid it (OpenSSF Scorecard).*
- **Done:** `attest` (vendored `actions/attest`, which `actions/attest-build-provenance`
  v4 wraps) and `deploy-pages` (vendored `actions/deploy-pages`) pass `test-vendored`;
  `upload-sarif` (own) passes its tests against a fake `gh`, negative cases asserting the
  reason; `docs/migrating.md` shows how to replace `actions/upload-pages-artifact` with a
  `run:` step and `upload-artifact`; the Scorecard job's limits and options are written
  down in the plan.

**Story A.9 — verified installers for the tools a component monorepo still fetches unverified** ✅ *(merged #34 (7ab1329), released in v0.6.0; approved by the owner 2026-12-18: "installers for the tools a component-monorepo caller still fetches unverified or through third-party actions (crossplane CLI via curl|sh, golangci/golangci-lint-action, and actionlint/zizmor for its workflow lint gate)"; planning: [a9-component-monorepo-installers](planning/a9-component-monorepo-installers.md))*
*As the maintainer of a component monorepo (Crossplane packages and functions, KCL modules,
Helm charts, images), I want the Crossplane CLI, golangci-lint, the KCL CLI, actionlint and
zizmor installed by pinned checksum from `stakater/actions`, so that its pipelines fetch no
tool through `curl | sh`, a container image pulled by tag, or a third-party action.*
- **Done:** `setup-crossplane`, `setup-golangci-lint`, `setup-kcl`, `setup-actionlint` and
  `setup-zizmor` merged with tests on amd64 and arm64, negative cases asserting the reason
  (unknown version, unsupported arch, wrong checksum); each table covers the version the
  caller pins today (crossplane v2.1.4, golangci-lint v2.10.1, kcl v0.11.2, actionlint
  v1.7.12, zizmor v1.33.1) and the current release; every checksum cross-checked as the
  planning doc records; `README.md`, `docs/migrating.md` and `CHANGELOG.md` updated.

**Story A.10 — a verified installer for the OpenSSF Scorecard CLI** ✅ *(merged #36 (c2ded5c), released in v0.7.0; approved by the owner 2026-12-18: "the goal is to improve the pipeline security, hardening, speed and compliance"; option 3 of the A.8 plan's Scorecard decision; planning: [a10-scorecard-installer](planning/a10-scorecard-installer.md))*
*As the maintainer of a component monorepo, I want the OpenSSF Scorecard CLI installed by
pinned checksum and verified provenance from `stakater/actions`, so that its compliance job
can run Scorecard on a schedule and send the result to code scanning through `upload-sarif`
without `ossf/scorecard-action` or any other third-party action.*
- **Done:** `setup-scorecard` merged with tests on amd64 and arm64, negative cases asserting
  the reason (unknown version, unsupported arch, wrong checksum, wrong signer identity, wrong
  source repository, corrupted cosign pin); the table covers the current release (v5.7.0) and
  the previous one (v5.6.0), each checksum cross-checked with GitHub's recorded digest, the
  signed SLSA provenance and a local hash as the planning doc records; the provenance is
  verified at run time with cosign; `README.md`, `docs/migrating.md`,
  `docs/security-model.md` and `CHANGELOG.md` updated. Not in scope: publishing to the
  Scorecard API (no public score or badge), which only `ossf/scorecard-action` can do.

**Story A.11 — `check-dockerfile`: a repository gate for Dockerfiles** ✅ *(merged #38 (d597716), released in v0.8.0; approved by the owner 2026-12-19: "remember we should put common stuff in the stakater/actions repository", for the repository gates of a component monorepo; planning: [a11-check-dockerfile](planning/a11-check-dockerfile.md))*
*As the maintainer of a repository that builds container images, I want one action that
fails a pull request whose Dockerfiles pull a base image by tag instead of digest, from a
registry we have not approved, by `latest`, run as root, or pipe a download into a shell,
with a baseline that can only shrink, so that every repository enforces the same rules
without a per-repository script or a third-party linter.*
- **Done:** `check-dockerfile` merged with tests on amd64 and arm64: the good fixture
  passes, each rule (`from-digest`, `from-registry`, `no-latest`, `user`,
  `no-pipe-to-shell`) fails on its own fixture with its reason read from the log, the
  baseline marks a listed file's findings `KNOWN`, a listed file without findings `FIXED`
  (fails), an entry without a reason fails; the `findings` output counts the new findings;
  `README.md`, `docs/migrating.md`, `CHANGELOG.md` and the action README written. Not in
  scope: hadolint's rule set beyond these five.
**Story A.12 — `check-helm-secrets`: no literal values in a chart's Secret templates** ✅ *(merged #39 (e982dd0), released in v0.8.0; approved by the owner 2026-12-19: "remember we should put common stuff in the stakater/actions repository", for the repository gates of a chart monorepo; planning: [a12-check-helm-secrets](planning/a12-check-helm-secrets.md))*
*As the maintainer of a repository of Helm charts, I want one action that fails a pull
request whose Secret templates carry a literal value under `data:` or `stringData:` (a value
with no template expression), with a baseline that can only shrink, so that no credential,
key or page is written into a chart template and shipped in every package and cluster.*
- **Done:** `check-helm-secrets` merged with tests on amd64 and arm64: templated and empty
  values and a ConfigMap with literals pass; inline and block-scalar literals, a `kind:`
  after the block, a template-wrapped block, a multi-document file and a `.tpl` fail with
  the key and line, the value never printed whole; the baseline marks a listed file's
  findings `KNOWN`, a listed file without findings `FIXED` (fails), an entry without a
  reason fails; the `findings` output counts the new findings; `README.md`,
  `docs/migrating.md`, `CHANGELOG.md` and the action README written. Not in scope:
  credentials that arrive through `values.yaml`, rendering the chart.

**Story A.13 — `ai-review`: an advisory AI review on a pull request** 📝 Draft *(⚠️ not approved yet: story, plan and implementation are in one PR at the requester's instruction, and the owner approves or rejects the story by reviewing it; planning: [a13-ai-review](planning/a13-ai-review.md); first caller: `stakater/Forecastle` #608)*
*As a maintainer of a Stakater repository, I want one action that has a language model review a
pull request's diff and post its findings as comments, so that I start from a first pass and no
repository runs a third-party review action with its own token and API key.*
- **Done:** `ai-review` merged with tests on amd64 and arm64: the reviewer image runs by digest, gets the
  token and key through the environment and never on a command line, and cannot see the
  workspace; a missing key, an unsupported event and a malformed input fail with the reason;
  `README.md`, `CHANGELOG.md` and the action README written, including what leaves the runner;
  `stakater/Forecastle` calls it by release SHA and one fork pull request there has been
  reviewed. Not in scope: blocking a merge on the result, code outside the diff.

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

**Story M.1 — Reloader and Reloader Enterprise use only `stakater/actions`** 📝 Draft
*As the Reloader team, I want our workflows to call only these actions, so that the
first product meets ADR-002.*
- **Done:** no third-party `uses:` in stakater/Reloader (master, v2) and
  the private Reloader Enterprise release repository; their pipelines are green; the inline build cache
  is gone; goreleaser is pinned instead of `latest`.

**Story M.2 — `stakater/.github` reusable workflows use only `stakater/actions`** ⛔ to be superseded once ADR-008 is accepted *(2026-12-05: repositories move to the standard pipelines instead of `stakater/.github` being migrated as it is)*
- **Done:** no third-party `uses:` in stakater/.github; the JavaScript-style Slack
  payloads in `publish_operator_image_and_bundle.yaml` are rewritten as JSON; the
  BuildKit v0.10.6 pin is dropped.

**Story M.3 — the remaining repositories, product repositories first** 📝 Draft

**Story E.1 — per-job egress audit from `stakater/actions` (vendored harden-runner)** 🔨 *(re-scoped and approved by the owner 2026-12-05, decision relayed by the hardened-images session: "vendor step-security/harden-runner into stakater/actions as `harden-runner` … so repos like stakater/hardened-images can keep a per-job egress audit while using only stakater/actions"; planning: [e1-harden-runner](planning/e1-harden-runner.md))*
*As the owner of a repository that audits each job's network egress (stakater/hardened-images),
I want harden-runner from `stakater/actions`, so that the audit stays while the workflows use
only our actions (ADR-002).* The earlier Draft ("needs an ADR first: harden-runner is
third-party and conflicts with ADR-002") is answered by ADR-003 revision 2: vendored, not
rewritten. Enforcing egress (`block`) is not part of this story (see the action's README).
- **Done:** `harden-runner/` vendored by `hack/vendor.sh` from `step-security/harden-runner`
  at a release at least 7 days old, with `UPSTREAM`; `hack/vendor.sh` accepts the
  `step-security` owner (unit test) and still refuses others; ADR-003 revision 2 records
  why; `test-harden-runner.yaml` shows on amd64 and arm64 that the agent starts in `audit`
  mode and that a bogus `egress-policy` is reported (upstream does not fail the step); the README states the
  agent download's pin and what it does not verify; `docs/migrating.md`, `README.md` and
  `CHANGELOG.md` updated.

**Story Q.1 — the outer audit runs on a schedule** 📝 Draft
*As the owner, I want a scheduled check that every pinned tool and vendored action has
no known advisory and is not overdue for an update, and that callers pin a current
release, so that "verified" stays true after merge.*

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
- **ghcr-cleanup:** never run against real GHCR. Its first real use (Reloader Enterprise
  unpublish) starts with `dry-run: true`, with `owner`/`package` set explicitly.
- **harden-runner:** the agent it downloads is pinned by sha256 in upstream's
  code but not signature-verified, and StepSecurity's API picks which pinned agent runs;
  `block` writes the Actions cache (ADR-005). Decide: accept and record, own the agent
  install, or ask upstream. Vendor v2.24.0 with `/revendor` from 2026-12-09.
- **vendor.sh:** the `vendored:` date in UPSTREAM is not verified (metadata only).
- **setup-golangci-lint, setup-actionlint, setup-zizmor (A.9):** each upstream publishes a GitHub
  artifact attestation (SLSA provenance, sigstore, signed by its release workflow) for its
  release assets; it is used as the cross-check when a checksum enters the table but not
  verified at run time. Doing so needs a token (`gh attestation verify`) or cosign plus the
  attestations API; decide whether installers may take a `token` input, then verify it in
  `install.sh`. `setup-crossplane` and `setup-kcl` have nothing to verify: the Crossplane CLI
  is unsigned and its `.sha256` comes from the same bucket as the binary; the KCL CLI releases
  with GoReleaser without signing or attesting.
- **ci.yaml** installs actionlint and zizmor through `hack/install-tools.sh` with its own pins;
  once A.9 is released, decide whether `ci.yaml` should use `setup-actionlint` and
  `setup-zizmor` at the workflow's own commit (ADR-008 §5) and drop the duplicate pins.
- **Renovate:** the config has not been run through `renovate-config-validator` or seen
  opening a PR.

## Human steps (not stories; owner actions)

- Accept (or revise) ADR-001 to ADR-007 and approve the vision.
- CODEOWNERS team for this repository, and branch protection that requires an
  approving and a code-owner review (today it requires neither).
- Private vulnerability reporting on (SECURITY.md links to it).
- Turn on immutable releases and add a `v*` tag ruleset (block update and delete)
  before the first release (`docs/releasing.md`).
- Org-level allow-list "only `stakater/*` actions" in both organisations,
  after M.1–M.3.
