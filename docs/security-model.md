# Security model: what the checks guarantee, and what they do not

Short answer to "does zizmor make the actions 100% safe?": **no tool does.** zizmor is
one layer among several; together they remove the common, known classes of GitHub
Actions vulnerabilities. What they do not cover is listed below, so nobody reads
"checked" as "proven safe".

## The layers

| Layer | Catches | Enforced by |
|---|---|---|
| **zizmor** (static analysis of GitHub Actions) | template injection (`${{ }}` in `run:`), dangerous triggers, unpinned `uses:`, credentials persisted by checkout, excessive token permissions, cache-poisoning patterns, known bad patterns | `make verify`: `zizmor --offline --min-severity medium .` on all **22 workflows and all 24 action files**. At v0.1.0: 0 high, 0 medium, 44 low (mostly the `self-repository` style hint) |
| Only our actions | any `uses:` that is not local in a workflow; any `uses:` at all inside an action (a composite's `./x` would run the caller's code) | `hack/check-uses.sh` (parses YAML) |
| Shell correctness | quoting, word splitting, unsafe patterns in every shell script and composite run block; `${{ }}` in composite scripts (SC2296) | shellcheck via `make verify` |
| Strict mode | every bash block starts with `set -euo pipefail` | `hack/check-strict-mode.sh` |
| Verified downloads | a swapped or tampered tool binary or release asset | pinned sha256 per version and architecture; keyless signature checked where upstream publishes one (trivy, yq, kubectl, goreleaser; cosign's own signature cannot be checked without a cosign we already trust, see `setup-cosign/README.md`); images pinned by digest (ADR-004) |
| Cooldown | a freshly compromised upstream release | every pinned version is at least 7 days old; Renovate waits 7 days (ADR-004) |
| No caching | cache poisoning | no action reads or writes the Actions cache (ADR-005) |
| Vendored code is upstream | a modified copy of an upstream action | CI re-vendors and fails on any byte difference; a moved upstream tag is refused (ADR-003) |
| Behaviour under attack | injection, redirected remotes, wrong signers, failed reads | negative tests in each action's workflow (`docs/testing.md`) |
| Human review | logic errors no tool finds | every PR reviewed at least twice before merge |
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
- **The runner itself** (GitHub-hosted image, Docker, git, curl) is trusted.
- **Callers' own workflows** are not checked by this repository: token permissions,
  secrets and triggers there are the caller's job (zizmor should run in each caller;
  SA-9820).

## Reporting

A vulnerability in an action, or a compromised upstream release we depend on:
`SECURITY.md`.
