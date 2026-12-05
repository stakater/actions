# Security model: what the checks guarantee, and what they do not

Short answer to "does zizmor make the actions 100% safe?": **no tool does.** zizmor is
one layer among several; together they remove the common, known classes of GitHub
Actions vulnerabilities. What they do not cover is listed below, so nobody reads
"checked" as "proven safe".

## The layers

⚠️ The CI checks (`make verify` and the test workflows) are not a merge gate yet: `main`
requires no status check and no review, so a failing run does not block a merge.
`make verify` runs on every PR; each action's test workflow runs only on PRs that touch
that action (and before every release, `docs/releasing.md`). Immutable releases and the
tag ruleset, by contrast, are enforced by GitHub.

| Layer | Catches | Enforced by |
|---|---|---|
| **zizmor** (static analysis of GitHub Actions) | template injection (`${{ }}` in `run:`), dangerous triggers, unpinned `uses:`, credentials persisted by checkout, excessive token permissions, cache-poisoning patterns, known bad patterns | `make verify`: `zizmor --offline --min-severity medium .` on all **22 workflows and all 24 action files**. At v0.1.0 (zizmor 1.33.1): 0 high, 0 medium, 44 low, all of them the `self-repository` style hint; 21 more `self-repository` findings are silenced inline; the stricter `--persona auditor` adds 41 low/informational (concurrency limits, anonymous definitions, one undocumented permission) |
| Only our actions | any `uses:` that is not local in a workflow; any `uses:` at all inside an action (a composite's `./x` would run the caller's code) | `hack/check-uses.sh` (parses YAML) |
| Shell correctness | quoting, word splitting, unsafe patterns in every shell script and composite run block; `${{ }}` in composite scripts (SC2296) | shellcheck via `make verify` |
| Strict mode | every bash block starts with `set -euo pipefail` | `hack/check-strict-mode.sh` |
| Verified downloads | a swapped or tampered tool binary or release asset | pinned sha256 per version and architecture; keyless signature checked where upstream publishes one (trivy, yq, kubectl, goreleaser; cosign's own signature cannot be checked without a cosign we already trust, see `setup-cosign/README.md`); images pinned by digest (ADR-004) |
| Cooldown | a freshly compromised upstream release | ⚠️ convention: every pinned version was at least 7 days old when pinned (checked in review); Renovate's `minimumReleaseAge: 7 days` for future bumps (that config is not yet validated). The vendoring script and CI do enforce it for vendored actions |
| No caching | cache poisoning | ⚠️ convention (ADR-005) and review: no action offers a cache input; no automated check |
| Vendored code is upstream | a modified copy of an upstream action | CI re-vendors and fails on any byte difference; a moved upstream tag is refused (ADR-003) |
| Behaviour under attack | injection, redirected remotes, wrong signers, failed reads | negative tests in each action's workflow (`docs/testing.md`) |
| Human review | logic errors no tool finds | ⚠️ convention only: branch protection requires no review (see `docs/testing.md` for the record so far) |
| Immutable releases | a release or tag rewritten after publication | GitHub immutable releases + `v*.*.*` tag ruleset |

## What is not covered

- **zizmor runs offline.** Its online audits (impostor commits, known-vulnerable action
  versions) do not run. Mitigated by: we use no third-party actions, and vendored code
  is checked byte for byte.
- **zizmor and shellcheck do not understand intent.** A script that is well-formed but
  does the wrong thing (deletes the wrong package) passes them. That is what the
  negative tests and reviews are for, and they found several such bugs before merge.
- **The vendored JavaScript bundles (`dist/`, about 16 MB) are not analysed** beyond
  the network-endpoint review in each README. We trust upstream (GitHub's own actions)
  at a reviewed tag, plus the cooldown.
- **Pinned tools can have CVEs.** Nothing yet re-scans the pinned versions of trivy,
  helm, cosign and the rest against advisories; that is story Q.1. Until then a
  vulnerable pinned tool is caught only when someone bumps it.
- **Merging and releasing are not gated.** One account with write access can merge to
  `main` and, with the release routine, tag a release. Requiring the `verify` check and
  a review on `main` closes this (owner step).
- **sha256 only, no signature,** for helm, helm-unittest and kind (upstream publishes
  GPG signatures or none), for cosign itself, and for the Go toolchain (`setup-go`
  checks the sha256 go.dev publishes, plus a pinned table).
- **A bad release reaches every caller who bumps to it**, with their token and secrets.
  Callers should review Renovate's bump PRs; immutable releases stop a release from changing
  after the fact.
- **The runner itself** (GitHub-hosted image, Docker, git, curl) is trusted.
- **Callers' own workflows** are not checked by this repository: token permissions,
  secrets and triggers there are the caller's job (zizmor should run in each caller;
  SA-9820).

## Closing the gaps

Stories in `docs/roadmap.md` that close a layer or a gap: S.1 (merge gates), S.2
(cooldown check), S.3 (no-cache check), S.4 (helm signatures), S.5 (callers verify a
release), Q.1 (scheduled CVE re-scan, online zizmor, Scorecard), E.1 (egress control).

Gaps accepted for now, with no story: the vendored `dist/` bundles are not analysed
(upstream is GitHub's own actions at a reviewed tag); cosign's own signature and the Go
toolchain stay sha256-only; the GitHub-hosted runner is trusted; callers' own workflows
are their responsibility (Jira SA-9820); a bad release reaches callers who bump (they
review the bump; immutable releases stop later changes).

## Reporting

A vulnerability in an action, or a compromised upstream release we depend on:
`SECURITY.md`.
