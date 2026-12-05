# ADR-003: Three kinds of action, and when to use which

- **Status:** Proposed
- **Date:** 2026-12-04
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
   rewrite (checkout, artifacts, github-script). Rules:
   - produced only by `hack/vendor.sh <owner/repo> <tag> <dir>`: tag resolved to its
     commit, copies `action.yml`, `dist/`, `LICENSE*`, writes `UPSTREAM`;
   - **node actions only** (`runs.using: node<N>`, code under `dist/`); composite and docker
     actions, and any `uses` key, are refused: a nested `uses:` would resolve against the
     caller's workspace or pull a third-party action;
   - upstream owners are allow-listed (`actions` today); widening the list is a change to this ADR;
   - the tag must have a **GitHub release** at least 7 days old (ADR-004);
   - overrides are explicit and recorded: `--allow-young "<reason>"` and `--retag "<reason>"`
     (the tag moved upstream since it was vendored) write their reason into `UPSTREAM`;
   - CI re-runs it (`hack/verify-vendored.sh`) and fails on any difference, so the code is
     exactly upstream; any node action without an `UPSTREAM` fails the same check;
   - nothing in it is edited by hand; an update is a re-vendor whose diff is reviewed.

## Consequences
- \+ Most of the code we own is short bash a reviewer can read in one sitting.
- − Vendored `dist/` bundles are large (about 16 MB at first) and minified; review of
  an update relies on the upstream diff plus a scan for new network endpoints.
