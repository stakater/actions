# stakater/actions — agent & contributor guide

## What this repo is

The **only GitHub Actions Stakater workflows may use** (ADR-002). Every third-party
action our workflows depended on is replaced here by one of three kinds (ADR-003):

1. an **installer** (`setup-<tool>`): downloads a pinned version of a tool from its
   official release and checks it against a checksum we pinned (ADR-004);
2. an **own replacement**: a small composite action in bash that does only what our
   callers use;
3. a **vendored** copy of an upstream action, taken at a release tag by
   `hack/vendor.sh`, proven byte-for-byte equal to upstream, and reviewed on every update.

**Why it exists.** A third-party action runs with the calling workflow's token and
secrets, and its tag can be moved or its release compromised at any time
(tj-actions/changed-files, CVE-2025-30066). Pinning to a commit SHA stops a moved tag,
but we would still run code nobody reviewed, which downloads tools nobody verified.
Owning the code makes every change to what runs in Stakater CI a reviewed PR here.

**What kind of repo it is.** A library of composite actions, not a service. Each
action is data plus bash: `<name>/action.yml`, its README, and a test workflow.

**Who works here.** Stakater engineers and agents, under the method below, with a
human approving each story. Callers: every Stakater repository with workflows, in both
organisations (stakater, stakater-ab).

## Where the current state lives

This file says how the repo works, not what state it is in. Do not put versions or
status here; they go stale.

| Question | Where to look |
|---|---|
| Which actions exist and what each replaces | `README.md`, "Actions" |
| Which stories are approved, in progress, done | `docs/roadmap.md` |
| What a tool is pinned to | installers: the `version` default in `<name>/action.yml`, checksums in `<name>/install.sh`; setup-go and setup-goreleaser: tables in `action.yml` env |
| What a vendored action is pinned to | `<name>/UPSTREAM` |
| What changed in each release | `CHANGELOG.md`; how to cut one: `docs/releasing.md` |
| What is still unverified | ⚠️ marks in `docs/` and the action READMEs |
| What only an admin can do, and its status | `docs/owner-steps.md` |
| How a repository migrates, what testing proves, the security model, org enforcement | `docs/migrating.md`, `docs/testing.md`, `docs/security-model.md`, `docs/enforcement.md` |

## Read first

1. `docs/vision.md`: who this is for and the value proposition.
2. `docs/method.md`: how we work (story → plan → red → green → verify → audit).
3. `docs/roadmap.md`: the stories and their lifecycle state.
4. `docs/adr/`: the decisions. ADR-001 is how we record them, ADR-002 the umbrella.
5. `docs/references.md`: the prior art each decision follows.

## Workflow (the short form of `docs/method.md`)

- **No story built without approval.** Stories live in `docs/roadmap.md` and move
  📝 Draft → 👍 Approved → 🔨 In progress → ✅ Done. An agent may write or re-scope a
  Draft; only a human approves one.
- **Plan before implementing.** Each approved story gets a planning doc in
  `docs/planning/`, copied from `docs/planning/TEMPLATE.md` and committed before the
  implementation. A cold session with no chat history must be able to execute it.
- **Red before green.** Write the failing test first (a test workflow case, or a
  `hack/*_test.sh`), then the change that makes it pass.
- **Challenge the story.** If it solves the wrong problem or a simpler path exists,
  say so before building. Killing a weak Draft is a success.
- **One story at a time**, end to end.

Routine work does not need a story: bumping a tool version with its checksum
(`/bump-tool`), re-vendoring an upstream release (`/revendor`). Adding an action, or
changing a rule, an ADR or the CI, needs a story.

## Skills and hooks

| What | When | Where |
|---|---|---|
| `/add-action` | A caller needs an action we do not have yet | `.claude/skills/add-action/SKILL.md` |
| `/bump-tool` | A new release of a tool an installer pins (Renovate PR, or a CVE in the tool) | `.claude/skills/bump-tool/SKILL.md` |
| `/revendor` | A new upstream release of a vendored action | `.claude/skills/revendor/SKILL.md` |
| Verify hook | Runs `make verify` after every edit to a checked file | `.claude/settings.json`, `hack/verify-hook.sh` |

If the hook reports a failure, fix it before doing anything else. Do not edit the hook
or a check to make a failure go away.

## This repository is public

Nothing internal goes into files, commit messages, branch and tag names, release notes,
issues, PR descriptions or PR comments here:
no names of private repositories, customers or internal projects, no internal tracker
keys, no details of private infrastructure. Describe them generically ("an internal
caller", "a private release repository"). Public Stakater repositories (Reloader,
`stakater/.github`, `hardened-images`) may be named. Check before every push;
`hack/check-public.sh` (in `make verify`) fails on anything that looks like an internal
tracker key.

## Invariants — stop and flag before breaking one

The ADR wins if this list and an ADR disagree.

1. **Only local `uses:`** in this repo's workflows, including tests, and **no `uses:` at
   all inside an action file** (ADR-002). `hack/check-uses.sh` fails the build otherwise.
2. **Every download is verified** against a checksum pinned in this repo, cross-checked
   with the upstream's published checksums, plus the upstream's signature where it
   publishes one. Container images are pinned by digest. An unknown version fails;
   it never falls back to "latest" (ADR-004).
3. **Seven-day cooldown.** A default version is at least 7 days old (ADR-004).
4. **No caching.** No action offers a cache input or writes to the Actions cache
   (ADR-005).
5. **No `${{ }}` inside `run:`.** Inputs and contexts reach scripts through `env:`;
   every run block starts with `set -euo pipefail`.
6. **Secrets only through inputs**, masked, never echoed or put on a command line.
7. **Vendored code is exactly upstream.** Produced only by `hack/vendor.sh`; CI proves
   it; nothing in it is edited by hand (ADR-003).
8. **Release tags are never moved or deleted.** Callers pin their SHAs (ADR-006).
9. **Claims match evidence.** "Verified", "tested on arm64" and similar only where a
   check produced that result.

## Boundaries

- **Merging to `main` changes what every Stakater pipeline can run** once a release is
  cut. Branch protection requires a reviewed PR. Never push to `main`.
- **Cutting a release is outward-facing** (callers' Renovate picks it up). Only with
  explicit authorization.
- **Repository and organisation settings are human steps**: branch protection,
  CODEOWNERS teams, private vulnerability reporting, the org-level actions allow-list. Say what is needed; do not attempt them.
- **Secrets by reference only.** Tests never use a real secret or a real external
  service; they use local fakes (ADR-007).
- **Do not weaken a check to get a green run.** A failing gate is information.

## Testing — what "red → green" means here

| Level | What | Where |
|---|---|---|
| Static | actionlint (with shellcheck on workflow run blocks), zizmor at medium+, shellcheck on every shell script (`*.sh`, or any file with a bash/sh shebang) and on every composite run block, the only-local-`uses:` guard, the strict-mode check | `make verify`, CI job `verify` |
| Unit | each `hack/` script is shown to accept good input and reject bad input | `hack/*_test.sh`, run by `make test` |
| Action | each action runs for real on `ubuntu-24.04` and `ubuntu-24.04-arm`: the right version installed, outputs set, and the negative cases (bogus version, wrong checksum, bad input) fail for the stated reason | `.github/workflows/test-<name>.yaml`, on every PR touching the action |

Rules:

- **Run `make verify` before calling a change done**, and report its real output. It
  uses tools from `PATH`; CI installs pinned, checksum-verified ones
  (`hack/install-tools.sh`).
- **A negative case must fail for the stated reason.** Read the log, not only the
  check's colour (a network error is not a checksum failure).
- **No real external service in tests**: Slack, GHCR, the GitHub API are replaced by a
  local listener, a local registry, or a fake `gh`/`curl` first on `PATH`.
- A check that cannot run must fail, never skip silently.
- For anything the checks do not cover, say plainly what was checked by hand and what
  was not.

## Conventions

- **ADRs never rewrite history (ADR-001).** Revise with the old version archived in
  `docs/adr/archive/`, or supersede. ADRs are accepted by PR review.
- **Mark unverified facts with ⚠️** and say what would verify them.
- **Commits:** one logical change; the message says what and why and cites the story or
  ADR. Feature branch, never `main`.
- **Docs move with the change.** A change that leaves `README.md`, an action's README,
  `CHANGELOG.md` or this file stale is unfinished.
- **Every user-visible change gets a line under `Unreleased` in `CHANGELOG.md`.**
- **Action READMEs** list inputs, outputs, the third-party action replaced, and what is
  deliberately not supported.

## Layout

```
<name>/action.yml                 composite action (or vendored upstream action.yml + dist/)
<name>/*.sh                       the action's logic where present (install.sh, <name>.sh, setup.sh)
<name>/README.md                  inputs, outputs, what it replaces, not supported, trust model
<name>/UPSTREAM                   vendored only (written by hack/vendor.sh): repo, tag, commit, vendored
                                  date; plus allow-young: / retag: <reason> when an override was used
<name>/testdata/                  fixtures for its test workflow
.github/workflows/ci.yaml         installs pinned tools, runs make verify
.github/workflows/test-<name>.yaml  the action's tests (amd64 + arm64, negative cases)
hack/install-tools.sh             pinned, checksum-verified actionlint, zizmor, shellcheck for CI
hack/check-uses.sh                the only-local-uses guard (parses YAML)
hack/check-strict-mode.sh         every bash run block starts with set -euo pipefail
hack/shellcheck-actions.sh        shellcheck on composite run blocks (actionlint does not see them)
hack/update-checksum.sh           prints the sha256 GitHub recorded for a release asset
hack/vendor.sh                    vendors an upstream action at a tag (7-day release cooldown,
                                  reproducible; needs git, ruby, and an authenticated gh)
hack/verify-vendored.sh           CI gate: every node action vendored, byte-equal to upstream, cooldown
hack/verify-hook.sh               the Claude Code verify hook
hack/*_test.sh                    tests for the hack scripts
Makefile                          make verify
renovate.json                     version bumps (markers in action.yml), 7-day minimum release age
.claude/                          the hook and the skills above
docs/                             vision, method, roadmap, planning docs, ADRs, references
```
