# ADR-002: Stakater workflows use only `stakater/actions`

- **Status:** Proposed (decision by the owner, 2026-12-04, SA-9916)
- **Date:** 2026-12-04
- **References:** GitHub security-hardening guide (§1); `github/actions-sync` (§2); tj-actions compromise (§3); OpenSSF Scorecard (§4).

## Context
A third-party action runs with the caller's token and secrets. Pinning it by SHA
(SA-9818) stops a moved tag but still runs code nobody at Stakater reviewed, and many
actions download further binaries at run time without verifying them. Reloader and
Reloader Enterprise alone used 22 third-party action repositories.

## Decision
- A workflow in any Stakater repository (organisations `stakater` and `stakater-ab`)
  may use only:
  - actions from `stakater/actions`, referenced as
    `stakater/actions/<name>@<full commit sha> # vX.Y.Z`;
  - reusable workflows from `stakater/.github`, pinned the same way (⚠️ to be replaced
    by the standard workflows in this repository once ADR-008 and ADR-009 are accepted;
    ADR-002 is then revised);
  - local actions of the same repository (`./...`).
- Nothing else, including GitHub-owned `actions/*` and `docker/*`: those are vendored
  or replaced here (ADR-003), so one rule covers everything.
- This repository itself uses only local `uses:` in workflows, and **no `uses:` at all
  inside an action file**: in a composite action, `./x` resolves against the caller's
  workspace, so it would run code the caller controls (`hack/check-uses.sh`).
- The org-level allow-list enforces it (SA-9822, a human step).

## Consequences
- \+ One review point for everything CI runs; one org rule.
- \+ Upstream updates arrive as reviewed PRs here, not silently.
- − We own the maintenance: tool bumps, upstream syncs, our own bugs. Mitigated by
  keeping each action to what callers use (ADR-003) and by Renovate.
- − Callers must migrate (SA-9915 for Reloader first).

## Open questions
- Is the GitHub-hosted runner image itself in scope? No: it is the platform, like the
  kernel. Tools it ships may be used, but installers here are preferred when a version
  matters.
