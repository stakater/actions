# ADR-007: Testing and verification

- **Status:** Proposed
- **Date:** 2026-12-04
- **References:** zizmor (§5); the verify hook and test levels of `hardened-images` and `kube-ward` ADR-0012 (§10).

## Context
An action that silently skips a check is worse than no action: it claims safety. Tests
must show each check can fail, on both runner architectures we use.

## Decision
- `make verify` is the definition of done and CI runs exactly it: actionlint, zizmor at
  medium and above, shellcheck on every shell script (`*.sh` or a shell shebang) and on composite run blocks, the only-local-uses
  guard, the strict-mode check, and `hack/*_test.sh`. Each `hack/` check is parsed from
  YAML, not grepped, and fails closed on a file it cannot parse. The Claude Code hook runs it after every edit.
- Each action has `.github/workflows/test-<name>.yaml`, run on every PR that touches it,
  on `ubuntu-24.04` and `ubuntu-24.04-arm` where it matters. Tests assert real
  behaviour and include **negative cases** (bogus version, wrong checksum, bad input)
  that must fail **for the stated reason**.
- Tests never touch a real external service or secret: local listeners, local
  registries, local git remotes, fake `gh`/`curl` on `PATH`.
- Tools in CI are installed by pinned version and checksum (`hack/install-tools.sh`).

## Consequences
- \+ A green PR means every action the PR touched ran for real (on both architectures where
  it matters); action tests are path-filtered, so untouched actions did not run.
- − Behaviour against real Slack, GHCR and the GitHub API is not tested; first real use
  of an action that writes (e.g. `ghcr-cleanup`) starts with `dry-run`.
