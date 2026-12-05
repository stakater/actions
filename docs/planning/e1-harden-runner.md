# E.1 — per-job egress audit from `stakater/actions` (vendored harden-runner)

Story: `docs/roadmap.md` E.1 (👍 approved by the owner 2026-12-05, relayed by the
hardened-images session). Driver: stakater/hardened-images runs
`step-security/harden-runner` with `egress-policy: audit` in 20 jobs and must move to
`stakater/actions` only (ADR-002, epic SA-9816, story SA-9916).

## Why (one paragraph)

hardened-images keeps a per-job record of where each job connected (harden-runner in
audit mode). ADR-002 lets it use only `stakater/actions`, and E.1 was parked because
harden-runner is third-party. The owner decided to vendor it rather than drop the audit
or rewrite it: the agent is StepSecurity's binary and service, and the action is its
installer plus GitHub runtime glue (`pre` installs the agent before any other step,
`post` reads the results), so a bash rewrite would re-implement upstream's install and
results logic and still run the same agent.

## Governing constraints

- ADR-002: callers reference `stakater/actions/harden-runner@<sha>`; this repo's own
  workflows use only `./harden-runner`.
- ADR-003 (revised to revision 2 by this story): vendored only by `hack/vendor.sh`,
  byte-equal to upstream, node action with `pre`/`main`/`post` under `dist/`, no `uses`.
  `step-security` is added to the allow-listed owners, for harden-runner only.
- ADR-004: release at least 7 days old (v2.24.0, published 2026-12-02, is too young;
  v2.23.0, published 2026-11-18, is the latest that passes). The agent binary harden-runner
  downloads must be pinned by version and sha256; see "Agent download" below.
- ADR-005: no action writes the Actions cache. harden-runner writes one constant
  sentinel entry (`harden-runner-cacheKey`, a sample text file) in `block` mode only, to
  learn the cache host's name. Audit mode does not. So `block` is documented as not
  supported; nothing can strip it from vendored code.
- ADR-007: tests on amd64 and arm64 with negative cases; no real external service. This
  action cannot be tested without StepSecurity's API and agent download (it is a client of
  that service); recorded as a deviation in the README.
- Invariant 7: nothing under `harden-runner/` except `README.md` is written by hand.

## Prior art

References §2 (running actions from a repository you control), the same as the other
vendored actions. StepSecurity's own docs for the inputs.

## Design

- `hack/vendor.sh`: `ALLOWED_OWNERS="actions step-security"`.
- `hack/vendor.sh step-security/harden-runner v2.23.0 harden-runner` → `action.yml`,
  `dist/` (pre, main, post, about 12 MB), `LICENSE`, `UPSTREAM`.
- `harden-runner/README.md`: inputs callers use (`egress-policy: audit`), what else
  upstream offers and whether we support it, what leaves the runner, the agent download,
  the tests' limits.
- Callers today use only `egress-policy: audit` (hardened-images, 20 steps; checked
  2026-12-05 with GitHub code search over `stakater`).
- Not changing: no other action, no ADR other than ADR-003.

### Agent download

`dist/pre/index.js` downloads, on Linux, one of
`step-security/agent` v0.18.1 (`agent_0.18.1_linux_<arch>.tar.gz`, community tier) or
`step-security/agent-ebpf` v1.9.6 (`harden-runner_1.9.6_linux_<arch>.tar.gz`, enterprise
tier, chosen when StepSecurity's API says the owner has TLS inspection, or when that call
fails), and checks a sha256 hardcoded in the bundle before running it. Those six Linux
checksums were cross-checked 2026-12-05 against GitHub's recorded asset digests and the
upstream `*_checksums.txt`: all equal. Both releases were published 2026-11-03 (over 7
days). Not verified: no signature or attestation check (GitHub attestations exist for the
agent assets; harden-runner does not check them), and the checksum table is upstream's,
changed only by a re-vendor we review.

## Checks (red first)

- Unit, `hack/vendor_test.sh`: vendoring `step-security/<repo>` succeeds (fails before the
  allow-list change with "owner not allowed: step-security"); `evil/...` still refused.
- Action, `.github/workflows/test-harden-runner.yaml`, amd64 and arm64:
  - the `pre` entry point (`node harden-runner/dist/pre/index.js`, inputs as `INPUT_*`)
    installs the agent in audit mode: `agent` service active, `agent.status` written, and
    an outbound request still succeeds (audit does not block). The pre entry is run
    directly because the runner does not run `pre` for a local `./` action (confirmed in
    CI 2026-12-05: "`pre` execution is not supported for local action"), and callers will run it through `stakater/actions/...@sha`,
    where it does run.
  - `uses: ./harden-runner` with `egress-policy: audit` loads and its main and post steps
    succeed.
  - negative: `egress-policy: bogus` prints "egress-policy must be either audit or block".
    First CI run (2026-12-05) showed the step does not fail (upstream's pre ends with
    `process.exit(0)`), so the test pins "reason printed" and the README says so.
- `test-vendored.yaml` (`hack/verify-vendored.sh`) re-vendors it on every PR.

## Human steps and outward-facing actions

Merging (owner review) and cutting a release (owner). Migrating hardened-images to
`stakater/actions/harden-runner` is that repository's change, after a release.

## Out of scope

- `egress-policy: block`, `allowed-endpoints`, `disable-sudo*`, policy store, secure
  registry: no caller uses them; `block` also writes the Actions cache (ADR-005).
- Verifying the agent's signature or attestation: needs either an upstream change or our
  own installer for the agent; filed as Jira SA-9971 (roadmap follow-ups).
- v2.24.0 (what hardened-images pins today): vendor it with `/revendor` on or after
  2026-12-09.

## Done means

The roadmap Done line; `make verify` green; `test-harden-runner` and `test-vendored`
green on the PR; README index, `docs/migrating.md`, `docs/security-model.md` and
`CHANGELOG.md` updated.
