# ADR-003: Three kinds of action, and when to use which

- **Status:** Proposed
- **Date:** 2026-12-04
- **Revision:** 2 (2026-12-05: `step-security` allow-listed for `harden-runner`, story E.1; v1 in `archive/ADR-003-three-kinds-of-action.v1.md`)
- **References:** `github/actions-sync` (§2) for running upstream code from our own repo; GitHub composite actions documentation.

## Context
"Own every action" can mean forking 22 repositories (expensive, mostly unread) or
rewriting complex ones (risky). Most actions we used are thin wrappers around a CLI
call; a few carry real logic or need GitHub's runtime APIs.

## Decision
Choose the first that fits:
1. **Own replacement** — composite, bash plus tools on the runner (`gh`, `curl`, `jq`,
   `git`, `docker`). Implements only the inputs and outputs callers use; the README
   lists what is not supported.
2. **Installer** (`setup-<tool>`) — downloads a pinned tool version (ADR-004) and puts
   it on `PATH`; callers run the tool themselves. Replaces "do-everything" tool actions
   (e.g. trivy-action becomes `setup-trivy` + a `run:` line).
3. **Vendored** — only when the logic needs GitHub's runtime API or would be large to
   rewrite (checkout, artifacts, github-script, harden-runner). Rules:
   - produced only by `hack/vendor.sh <owner/repo> <tag> <dir>`: tag resolved to its
     commit, copies `action.yml`, `dist/`, `LICENSE*`, writes `UPSTREAM`;
   - **node actions only** (`runs.using: node<N>`, code under `dist/`); composite and docker
     actions, and any `uses` key, are refused: a nested `uses:` would resolve against the
     caller's workspace or pull a third-party action;
   - upstream owners are allow-listed: `actions`, and `step-security` for `harden-runner`
     only (revision 2); widening the list is a change to this ADR;
   - the tag must have a **GitHub release** at least 7 days old (ADR-004);
   - overrides are explicit and recorded: `--allow-young "<reason>"` and `--retag "<reason>"`
     (the tag moved upstream since it was vendored) write their reason into `UPSTREAM`;
   - CI re-runs it (`hack/verify-vendored.sh`) and fails on any difference, so the code is
     exactly upstream; any node action without an `UPSTREAM` fails the same check;
   - nothing in it is edited by hand; an update is a re-vendor whose diff is reviewed.

## Why `step-security/harden-runner` is vendored (revision 2)
Callers (stakater/hardened-images, 20 jobs) keep a per-job egress audit with
`egress-policy: audit`, and must use only `stakater/actions` (ADR-002). harden-runner
cannot be rewritten as bash or an installer at reasonable cost: its `pre` step installs
StepSecurity's agent (a systemd service on Linux) before any other step, its `post` step
reads the agent's results back, and both use GitHub's runtime (`GITHUB_STATE`, the job
summary, the Actions cache service in `block` mode) and StepSecurity's API. Its
behaviour, unlike `actions/*`, also depends on a third-party service, so the
action's README states what leaves the runner and what is not supported, including the
`block` mode's write to the Actions cache, which ADR-005 forbids.

## Consequences
- \+ Most of the code we own is short bash a reviewer can read in one sitting.
- − Vendored `dist/` bundles are large (about 16 MB at first, about 28 MB with
  harden-runner) and minified; review of an update relies on the upstream diff plus a
  scan for new network endpoints.
- − (revision 2) `harden-runner` downloads StepSecurity's agent binary at run time. The
  version and sha256 are hardcoded in upstream's vendored code, so they change only
  with a reviewed re-vendor, but the checksum table is upstream's, not ours, and no
  signature is checked (ADR-004's bar is met for the pin, not for the signature).
