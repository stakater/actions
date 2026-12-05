# Owner steps: what only an admin can do

Settings that agents and contributors cannot change: repository and organisation
administration. Each step says what it means, why it matters, how to do it, and how to
check it is done. ⚠️ Menu names are from GitHub's documentation; the UI changes
occasionally.

Status legend: ✅ done · 🔲 to do now · ⏳ later (when the story that needs it starts).

## 1. Immutable releases and the release-tag ruleset ✅

- **Means:** a published release and its tag can never be edited, moved or deleted.
- **Why:** callers pin a release's commit SHA; if the tag could move, "pinned" would mean
  nothing (ADR-006).
- **Check:** `gh api repos/stakater/actions/immutable-releases` → `"enabled": true`;
  Settings → Rules → Rulesets shows an active tag ruleset on `refs/tags/v*.*.*` blocking
  update, deletion and force-push, with no bypass.

## 2. `main` requires the checks and a review 🔲 (story S.1)

- **Means:** nothing merges into `main` unless the `verify` check passed and someone other
  than the author approved.
- **Why:** today a red `make verify` or an unreviewed change can still be merged; every
  safety layer in `docs/security-model.md` is "convention only" until this is on.
- **How:** Settings → Rules → Rulesets → New branch ruleset → target the default branch →
  enable "Require a pull request before merging" (1 approval, dismiss stale approvals,
  require review from code owners), "Require status checks to pass" (add `verify`), "Block
  force pushes"; leave the bypass list empty. Enforcement: Active.
- **Check:** open a PR with a deliberate `make verify` failure: the merge button stays
  disabled.
- ⚠️ The per-action test workflows run only when their action changes, so they cannot be
  required checks as they are; an always-running aggregator job is part of S.1.

## 3. The platform team and CODEOWNERS 🔲 (create now, add members when ready)

- **Means:** a small set of **named individuals** who review every change to this
  repository (and later, through rulesets, every change to `.github/` in every
  repository). They are reviewers, not rubber stamps.
- **Why:** ADR-009: the standard is only as strong as the people who approve changes to it.
- **How:** Organisation → Teams → New team (for example `actions-maintainers`), visibility
  "secret" or "visible"; add members when they are ready to review. Then an agent adds a
  `CODEOWNERS` file here (`* @stakater/actions-maintainers`) in a reviewed PR.
- **Until members are added:** the owner is the only reviewer; step 2 then means the owner
  approves every PR.
- **Check:** a PR here automatically requests review from the team.

## 4. Private vulnerability reporting 🔲

- **Means:** people can report a security problem privately instead of in a public issue.
- **Why:** `SECURITY.md` points to it.
- **How:** Settings → Code security → Private vulnerability reporting → Enable.
- **Check:** the repository's Security tab shows "Report a vulnerability".

## 5. The test caller repository 🔲 (in progress)

- **Means:** a separate repository that calls the standard workflows from a branch of this
  repository, so they run for real before merge.
- **Why:** reusable workflows cannot test themselves from inside this repository; spike
  ST.0 and every standard (ST.1+) are tested there.
- **How:** create the repository (empty, same visibility as this one); an agent then adds
  the caller workflows.
- **Check:** a workflow there shows a run of a standard workflow from a branch here.

## 6. Packages do not inherit write access from repositories ⏳ (before ST.1 publishes)

- **Means:** a repository's own `GITHUB_TOKEN` cannot push to its packages; only the
  standard's publish job, with its credential, can.
- **Why:** threat model P6: otherwise a workflow on any branch of a public repository could
  overwrite an image by requesting `packages: write`.
- **How:** Organisation → Settings → Packages → turn off inheriting access from the source
  repository for new packages; for each existing package, Package settings → Manage Actions
  access → set the repository to Read (or remove inheritance).
- **Check:** a workflow with `permissions: packages: write` on a branch fails to push.

## 7. Release identity and environments ⏳ (ST.1)

- **Means:** each publishing repository gets an environment (for example `release`) that
  only protected release tags (and, for kinds that publish on merge, the protected default
  branch) can use; it holds the publishing credentials and the identity that may bypass
  the `gh-pages` and tag rulesets (threat model P6, P8).
- **How:** defined in ST.1; the owner creates the credential, an agent the rest.

## 8. Organisation enforcement ⏳ (ST.5, after the repositories have moved)

- **Means:** ADR-009 controls 1 and 4 for every repository: allowed actions only from this
  repository, rulesets requiring the platform team's review of `.github/` and the
  `pipeline-policy` check.
- **Plan matters:**
  - **Enterprise Cloud:** enterprise-level policies can override organisation settings —
    set them at the level that wins; required workflows and organisation rulesets are
    available.
  - **Team:** organisation rulesets are available (⚠️ since GitHub's 2025-06 changelog;
    confirm in the UI); push rulesets do not apply to public repositories.
- **How and order:** `docs/enforcement.md`. Never before the repositories pass in report
  mode, or their pipelines break.
