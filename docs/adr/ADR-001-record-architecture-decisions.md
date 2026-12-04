# ADR-001: Record architecture decisions

- **Status:** Proposed
- **Date:** 2026-12-04
- **References:** Michael Nygard, "Documenting Architecture Decisions" (2011); the same ADR in `stakater/hardened-images` (references §10, §11).

## Context
Every Stakater pipeline will depend on this repository. The reasons behind its rules
(why no caching, why a cooldown, why we rewrite instead of fork) must outlive the
people who made them and be reviewed before code.

## Decision
- Every significant decision gets an ADR in `docs/adr/`, numbered per repo
  (`ADR-NNN-short-title.md`), Markdown, about one page.
- Sections: Status, Date, **References** (the prior art followed), Context, Decision,
  Consequences; "Not doing" or "Open questions" when useful.
- ADRs are accepted by PR review before the implementing change merges.
- Never rewrite history. To change a decision, either **revise** it (copy the old
  version to `docs/adr/archive/<name>.vN.md`, bump the revision in the header) or
  **supersede** it (old status becomes `Superseded by ADR-NNN`).
- Unverified claims are marked ⚠️ until checked.

## Consequences
- \+ Reviewers and auditors can read why each rule exists.
- − Small overhead per decision.
