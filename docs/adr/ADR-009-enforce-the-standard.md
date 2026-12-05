# ADR-009: The standard is enforced; there is no bypass

- **Status:** Proposed (direction set by the owner on 2026-12-05: "we don't allow anyone to
  bypass them! we have to strictly restrict it")
- **Date:** 2026-12-05
- **References:** GitHub organisation Actions policies; repository and organisation
  rulesets ("require status checks", "require workflows to pass"); CODEOWNERS;
  `docs/enforcement.md`; the survey `docs/evidence/ci-survey-2026-12-05.md`.

## Context
ADR-002 limits which actions may run; ADR-008 limits which pipelines may run. Neither is
real unless a repository cannot opt out: today any repository can add a workflow, call
`stakater/.github` at `@main`, or run arbitrary steps.

## Decision

Four layers, each closing what the previous one leaves open:

1. **Only our code runs** (org Actions policy, both orgs): allowed actions and reusable
   workflows are `stakater/actions/*` only, pinned to a full SHA. In `stakater`, the
   org's own actions are always allowed by GitHub, so `stakater/.github`'s composite
   actions and CI workflows are **deleted** at the sunset date (ADR-008 question 4),
   not just deprecated.
2. **Only thin callers** (a `pipeline-policy` check): a workflow in this repository,
   run on every pull request of every repository, fails if the repository's
   `.github/workflows/` contains anything other than thin callers of its kind's
   standard workflows (ADR-008 §2), or a pin that is not a release of this repository,
   unless the repository is listed in `exceptions.yaml` here (owner, reason, expiry
   date; expired entries fail).
3. **The check cannot be skipped**: an organisation ruleset on every repository's
   default branch requires `pipeline-policy` to pass, and requires a pull request with a
   code-owner review for changes under `.github/`. ⚠️ GitHub's "require workflows to
   pass" (running a workflow from this repository in every repository, without the
   repository's cooperation) depends on the GitHub plan; without it, layer 3 is a
   required status check that each repository's thin caller must produce, plus layer 4.
4. **Drift is found anyway**: a scheduled audit here (story Q.1) scans every repository
   in both orgs and opens an issue for each violation, so a repository that slipped
   through (a new repository, a disabled ruleset) is visible within a day.

**Ownership:** a platform team (CODEOWNERS) owns this repository and, through the
ruleset, `.github/` in every repository. A team needing something new proposes it here.

**Order:** standard workflows for the pilot kind first (`go-service`, Reloader), then
migrate kind by kind (`go-operator` next, the largest group), switching layer 2 to
enforce per kind once its repositories pass in report mode; layers 1 and 3 switch on per
organisation after all non-exception repositories pass; layer 4 runs from the start in
report mode.

## Consequences
- \+ One way, one audit point, and no way around it short of an org admin.
- \+ Exceptions are visible, owned and expire, instead of hidden in repositories.
- − Org admins hold the keys; their changes to the policy and rulesets must themselves be
  reviewed (owner step).
- − Switching on too early breaks pipelines; the order above avoids it.

## Open questions (owner decisions)
1. **GitHub plan** for `stakater` and `stakater-ab` (decides layer 3).
2. **Who is the platform team** (CODEOWNERS, ruleset bypass list — ideally empty).
