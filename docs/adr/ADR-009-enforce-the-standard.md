# ADR-009: The standard is enforced; there is no bypass

- **Status:** Proposed (direction set by the owner on 2026-12-05: "we don't allow anyone to
  bypass them! we have to strictly restrict it")
- **Date:** 2026-12-05
- **References:** GitHub organisation Actions policies; repository and organisation
  rulesets (branch, tag and push rulesets; "require workflows to pass"; required
  reviewers); environments; `docs/enforcement.md`; the survey
  `docs/evidence/ci-survey-2026-12-05.md`.

## Context
ADR-002 limits which actions may run; ADR-008 limits which pipelines may run. Neither is
real unless a repository cannot opt out. Today any repository can add a workflow on any
branch, run arbitrary steps with the organisation's secrets, or push a tag that runs a
release.

## Decision

Six controls, each closing what the previous one leaves open:

1. **Only our code runs** (org Actions policy, both organisations): allowed actions and
   reusable workflows are `stakater/actions/*` only; "actions created by GitHub" and
   "verified creators" off; actions pinned to a full SHA (this does not cover reusable
   workflows, so control 3 checks their pins). An organisation's own repositories are
   always allowed by GitHub, so in each organisation every other repository that hosts
   workflows or actions (today the `.github` repositories) has its CI content removed at
   the sunset date. Self-hosted runners at repository level are disabled.
2. **Secrets and write access only reach the standard's publish job**: publishing
   credentials live in a **repository environment** (environments are per repository)
   whose deployment policy allows only protected release tags (and the protected default
   branch for kinds that publish on merge), and only the standard's publish job names
   that environment. Write tokens on unprotected branches are neutralised as the threat
   model requires (P6: package access not inherited and read-only, `gh-pages` and release
   tags protected, immutable releases). Repository admins can change environments, so control 5
   audits them. ⚠️ Plan limits: deployment policies work in every public repository; in
   private repositories environment secrets and policies need Pro, Team or Enterprise, and
   required reviewers on environments need Enterprise.
3. **Only thin callers** (`pipeline-policy`): a check, defined here, that fails if a
   repository's `.github/workflows/` contains anything but thin callers of its kind's
   standard (ADR-008 §4) pinned to a release of this repository, unless the repository is
   listed in `exceptions.yaml` here (owner, reason, expiry date; expired entries fail).
4. **Nobody changes workflows outside review**: organisation rulesets require, on the
   default and release branches of every repository, a pull request with a review by the
   platform team for any change under `.github/` (required-reviewers rule), protect release
   tags (tag ruleset), and require `pipeline-policy` to pass. In private and internal
   repositories a push ruleset also restricts `.github/workflows/**` on every branch.
   **Push rulesets do not apply to public repositories**, so in a public repository a
   workflow on another branch can still run: there the real controls are control 2 (no
   credentials or write access outside the publish job's environment) and review.
   ⚠️ "Require workflows to pass" (running `pipeline-policy` from this repository in every
   repository without their cooperation) is an organisation ruleset rule; GitHub's
   2025-06 changelog makes organisation rulesets available on Team, Free plans have none;
   it supports `pull_request`, `pull_request_target` and `merge_group` events, across
   repositories of matching visibility. Unconfirmed for these organisations until the plan
   is known. Where it is unavailable, a required status check named `pipeline-policy` can
   be produced by any workflow in the pull request, so **the real control is the platform
   team's required review**; status reports say so.
5. **Drift is found anyway**: a scheduled audit here scans every repository in both
   organisations (all branches with workflows, rulesets and environments as required,
   package Actions access, exceptions not expired)
   and opens an issue per violation, so a new repository or a disabled ruleset is visible
   within a day.
6. **The keyholders are known**: the rulesets' only bypass actor is the release GitHub App
   the standard publishes with (threat model P6); organisation owners
   are the only remaining keyholders, and their changes to policies and rulesets are
   recorded and reviewed (owner step).

**Order:** the pilot kind's standard first (`go-service`, Reloader), then kind by kind
(`go-operator` next, the largest group). For each kind, `pipeline-policy` runs in report
mode until its repositories pass, then enforces. Controls 1 and 4 switch on per
organisation after every non-exception repository passes; control 5 runs from the start.
Repositories that download build files from `stakater/.github` at build time migrate
before its CI content is removed.

## Consequences
- \+ One way, one audit point, and no way around it short of an organisation owner, or a repository admin within the audit
  window (threat model P8), or a workflow on an unprotected branch of a public repository
  that runs without credentials or write access.
- \+ Exceptions are visible, owned and expire.
- − Publishing secrets move into environments; release workflows need those environments
  configured per repository (automatable).
- − Switching on too early breaks pipelines; the order above avoids it.

## Open questions (owner decisions)
1. **GitHub plan** for both organisations (decides control 4's strength), and whether both
   sit in one enterprise.
2. **Who is the platform team** (required reviewers; bypass actors limited to the standard's release identity (threat model P6)).
