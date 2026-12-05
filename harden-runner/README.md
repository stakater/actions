# harden-runner

Vendored copy of [`step-security/harden-runner`](https://github.com/step-security/harden-runner) at `v2.23.0` (exact commit in [`UPSTREAM`](UPSTREAM)).
Replaces `step-security/harden-runner` in Stakater workflows (story E.1, SA-9916). Only `action.yml`,
`dist/` and the licence are copied; nothing here is edited by hand. Runtime: `node24` with `pre`,
`main` and `post` steps, as upstream declares.

**Why vendored, not rewritten** (ADR-003 revision 2): its `pre` step installs StepSecurity's agent
as a systemd service before any other step of the job, and its `post` step reads the agent's results
back, through GitHub's runtime (`GITHUB_STATE`, the job summary) and StepSecurity's API. A bash
rewrite would re-implement that glue and still run the same agent.

**Why v2.23.0:** the latest release at least 7 days old on 2026-12-05 (ADR-004). v2.24.0
(published 2026-12-02, and what stakater/hardened-images pins today) can be vendored with
`/revendor` from 2026-12-09.

## Usage

As the **first step** of a job, so the agent sees every later step:

```yaml
- uses: stakater/actions/harden-runner@<full commit sha of a release> # vX.Y.Z
  with:
    egress-policy: audit
```

Always set `egress-policy`: upstream's default is `block`, which is not supported here (below).

## Inputs

| Input | Supported | Notes |
|---|---|---|
| `egress-policy: audit` | yes | what every Stakater caller uses (stakater/hardened-images, 20 jobs, checked 2026-12-05). Records each job's outbound connections; blocks nothing |
| `token` | yes, leave the default | `github.token`, sent only as auth for downloading the agent from github.com (rate limits) |
| `egress-policy: block`, `allowed-endpoints`, `denied-endpoints` | **no** | `block` writes a sentinel entry (key `harden-runner-cacheKey`, a constant sample file) to the Actions cache to learn the cache host's name; ADR-005 forbids actions writing the cache. Enforcing egress needs its own decision (an ADR revising ADR-005, or a story) |
| `disable-sudo`, `disable-sudo-and-containers`, `disable-file-monitoring`, `disable-telemetry` | not tested | no caller uses them; `disable-telemetry` only works with `block` |
| `policy`, `use-policy-store`, `api-key`, `secure-registry`, `deploy-on-self-hosted-vm`, `customer`, `server-name` | **no** | StepSecurity's paid features, GHES and self-hosted VMs; no caller uses them |
| `check-run-id` | internal | upstream says do not set |

No outputs. The input list is upstream's, unchanged: see [`action.yml`](action.yml).

## What it downloads and where it connects

**The agent binary** (on Linux; the `pre` step, `dist/pre/index.js`). One of:

| Agent | Asset | sha256 (amd64 / arm64) |
|---|---|---|
| `step-security/agent` v0.18.1 (community tier) | `agent_0.18.1_linux_<arch>.tar.gz` | `9db01a8e…49e8d0` / `82e23111…f56935` |
| `step-security/agent-ebpf` v1.9.6 (enterprise tier) | `harden-runner_1.9.6_linux_<arch>.tar.gz` | `c794a3ee…766463` / `f9732189…0d0b5e` |

The version and the sha256 are **hardcoded in the vendored bundle**, and the bundle checks the sha256
before extracting and starting the agent (`sudo` copies a systemd unit and starts it). So the
download is pinned by version and sha256, and both change only through a re-vendor reviewed here.
On 2026-12-05 the six Linux checksums in the bundle (the two above and the `harden-runner-bravo`
pair) were cross-checked against GitHub's recorded asset digests and the upstream
`*_checksums.txt` files: all equal. Both agent releases were published 2026-11-03.

What this does **not** meet of ADR-004:

- **No signature check.** GitHub build attestations exist for the agent assets; harden-runner does
  not verify them, and we cannot add a check without editing vendored code (Jira SA-9971).
- **The checksum table is upstream's**, inside the bundle, not a table this repository owns and
  cross-checks per bump. A re-vendor must re-run the cross-check above (`hack/update-checksum.sh
  step-security/agent <tag> <asset>`).
- **Which agent runs is chosen at run time** by StepSecurity's API: the community agent, unless
  `agent.api.stepsecurity.io` says the repository owner has TLS inspection **or the call fails**, in
  which case the enterprise agent is downloaded. Both are pinned; the choice is not ours.

**Hosts the action itself calls:** `agent.api.stepsecurity.io` (job registration `/monitor`, the TLS
status, the job summary it writes into the run's summary), `github.com` release downloads for the
agent. The agent then sends the job's egress telemetry to StepSecurity
(`prod.app-api.stepsecurity.io`); in `audit` mode this cannot be turned off. ⚠️ What the agent sends
(domains, processes, file events) is StepSecurity's documented behaviour; the agent binary itself
was not reviewed. Review method for the action: grep of URL and hostname literals in `dist/` at
v2.23.0, then reading upstream's `src/` at the same commit.

If StepSecurity's API answers `/monitor` with 409 ("Harden-Runner unavailable"), the agent is not
installed and the job carries on unaudited (fail open, as upstream). If the API cannot be reached at
all, the agent is still installed (the enterprise one, per the rule above).

## Tests

`.github/workflows/test-harden-runner.yaml`, amd64 and arm64:

- the `pre` entry point is run as the runner would, because the runner does not run `pre` for a
  local `./` action (callers using `stakater/actions/harden-runner@<sha>` do get it); the agent
  service must be active, `agent.status` written, and an outbound request must still succeed in
  `audit` mode;
- `uses: ./harden-runner` with `egress-policy: audit` loads and its `main` and `post` steps pass;
- `egress-policy: bogus` must print "egress-policy must be either audit or block". **It does not
  fail the step**: upstream's `pre` always ends with `process.exit(0)`, so a mistyped policy logs an
  error annotation and the agent is installed anyway. Check the policy spelling by hand.
- confirmed in CI (2026-12-05): the runner warns "`pre` execution is not supported for local action";
  the community agent (v0.18.1) was chosen for `stakater` and its checksum passed on both arches.

⚠️ ADR-007 deviation: these tests reach StepSecurity's API and download the real agent. The action
is a client of that service; a fake would mean editing vendored code. `test-vendored.yaml`
(`hack/verify-vendored.sh`) proves on every PR that the files equal upstream at the recorded commit.

## Updating

`/revendor`: `hack/vendor.sh step-security/harden-runner <new-tag> harden-runner`, then review the
`dist/` diff, in particular `CHECKSUMS` and the agent URLs in `dist/pre/index.js`, re-run the
checksum cross-check above, update the tables here, and re-check for new hosts.
