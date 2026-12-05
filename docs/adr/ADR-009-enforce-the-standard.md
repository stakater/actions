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
2. **Secrets only reach the standard**: publishing credentials live in organisation or
   repository **environments** that only the standard release workflows use and that
   only run for protected tags; build targets get none (ADR-008 §2).
3. **Only thin callers** (`pipeline-policy`): a check, defined here, that fails if a
   repository's `.github/workflows/` contains anything but thin callers of its kind's
   standard (ADR-008 §4) pinned to a release of this repository, unless the repository is
   listed in `exceptions.yaml` here (owner, reason, expiry date; expired entries fail).
4. **Nobody changes workflows outside review, on any branch**: organisation rulesets
   require, on every repository, a pull request with a review by the platform team for
   any change under `.github/` (required-reviewers rule), restrict pushes to
   `.github/workflows/**` on all branches (push ruleset), protect release tags (tag
   ruleset), and require `pipeline-policy` to pass. ⚠️ Running `pipeline-policy` from this
   repository in every repository without their cooperation ("require workflows to pass")
   is an Enterprise Cloud feature, and works only for `pull_request` events and across
   repositories of matching visibility. On a plan without it, a required status check named
   `pipeline-policy` can be produced by any workflow in the pull request, so on that plan
   **the real control is the platform team's required review**; say so in every status
   report.
5. **Drift is found anyway**: a scheduled audit here scans every repository in both
   organisations (all branches with workflows, rulesets present, exceptions not expired)
   and opens an issue per violation, so a new repository or a disabled ruleset is visible
   within a day.
6. **The keyholders are known**: the rulesets' bypass list is empty; organisation owners
   are the only remaining keyholders, and their changes to policies and rulesets are
   recorded and reviewed (owner step).

**Order:** the pilot kind's standard first (`go-service`, Reloader), then kind by kind
(`go-operator` next, the largest group). For each kind, `pipeline-policy` runs in report
mode until its repositories pass, then enforces. Controls 1 and 4 switch on per
organisation after every non-exception repository passes; control 5 runs from the start.
Repositories that download build files from `stakater/.github` at build time migrate
before its CI content is removed.

## Consequences
- \+ One way, one audit point, and no way around it short of an organisation owner.
- \+ Exceptions are visible, owned and expire.
- − Publishing secrets move into environments; release workflows need those environments
  configured per repository (automatable).
- − Switching on too early breaks pipelines; the order above avoids it.

## Open questions (owner decisions)
1. **GitHub plan** for both organisations (decides control 4's strength), and whether both
   sit in one enterprise.
2. **Who is the platform team** (required reviewers; bypass list stays empty).
