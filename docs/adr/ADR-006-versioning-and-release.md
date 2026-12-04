# ADR-006: Whole-repo semver releases; callers pin the commit SHA

- **Status:** Proposed
- **Date:** 2026-12-04
- **References:** Semantic Versioning 2.0.0, Keep a Changelog 1.1.0 (§12); GitHub's guidance to pin by full SHA (§1).

## Context
Per-action version tags in one repository get confusing fast, and callers need one
thing to pin.

## Decision
- The whole repository is released together as `vX.Y.Z`, through a GitHub release on
  a commit of `main`. `CHANGELOG.md` gets the release section in the same change.
- Removing or changing a caller-used input or output is a **major** bump; a new action
  or input is minor; a fix or a pinned-version bump is patch. **While in 0.x** (SemVer
  initial development), a breaking change bumps the minor version and is listed with
  what callers must do; 1.0.0 is cut once Reloader and `stakater/.github` use only these
  actions. The routine is `docs/releasing.md`.
- Callers pin the **full commit SHA** of a release with the tag in a comment; their
  Renovate keeps it current.
- A release tag is **never moved or deleted**.

## Consequences
- \+ One pin per caller; a security fix reaches everyone with one release.
- − A breaking change in one action forces a major for all; keep breaking changes rare.
