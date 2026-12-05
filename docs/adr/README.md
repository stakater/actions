# Architecture Decision Records

Each ADR records one decision: context, decision, consequences, and the reference it
follows (`docs/references.md`). How they are written and changed: ADR-001.

| ADR | Decision | Status |
|---|---|---|
| [001](ADR-001-record-architecture-decisions.md) | How decisions are recorded, revised and superseded | Proposed |
| [002](ADR-002-only-stakater-actions.md) | Stakater workflows use only `stakater/actions` (and reusable workflows from `stakater/.github`) | Proposed |
| [003](ADR-003-three-kinds-of-action.md) | Three kinds of action: own replacement, installer, vendored — and when to use which (rev 2: `step-security` allow-listed for harden-runner) | Proposed |
| [004](ADR-004-verified-downloads.md) | Every download verified against a pinned checksum (and signature where published); images by digest; 7-day cooldown | Proposed |
| [005](ADR-005-no-caching.md) | No action caches | Proposed |
| [006](ADR-006-versioning-and-release.md) | Whole-repo semver releases; callers pin the commit SHA; tags never move | Proposed |
| [007](ADR-007-testing.md) | Testing: `make verify` = CI; each action tested on amd64 and arm64 with negative cases; no real external services | Proposed |
| [008](ADR-008-one-pipeline-per-kind.md) | One standard pipeline per kind: thin callers only, build separated from publish (secrets only in the standard), destinations declared not changed | Proposed |
| [009](ADR-009-enforce-the-standard.md) | The standard is enforced: allow-list, secrets in environments, pipeline-policy, rulesets on all branches and tags, scheduled audit; owned exceptions | Proposed |

All are **Proposed** until the owner accepts them by reviewing the PR that adds them.
