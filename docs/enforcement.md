# Enforcing "only `stakater/actions`" across the organisations

ADR-002 says Stakater workflows may use only `stakater/actions`, reusable workflows from
`stakater/.github`, and local `./` actions. ⚠️ Once ADR-008/009 are accepted and the
repositories have moved to the standard pipelines, reusable workflows come only from
this repository and `stakater/.github` leaves the list; not before, or the repositories
that still call it break. A rule in a document is not enforcement.
GitHub enforces it at the organisation level; this page says how, and in what order.

## The controls

| Control | What it does | Who sets it |
|---|---|---|
| **Allowed actions policy** (organisation → Settings → Actions → General → Policies) | the runner refuses to start a job that uses an action or reusable workflow not on the list | an org admin, in **both** `stakater` and `stakater-ab` |
| **Require actions pinned to a full-length commit SHA** (same page) | an *action* referenced by tag or branch is refused. **Reusable workflows can still be referenced by tag** (GitHub's documentation), so pinning those stays each repository's job (zizmor `unpinned-uses`) | org admin |
| **Default `GITHUB_TOKEN` read-only** (same page, "Workflow permissions") | jobs get write access only where they declare it | org admin (SA-9822) |
| zizmor in each repository | template injection, dangerous triggers and permissions in the caller's own workflows | each repository's CI (SA-9820) |

## The policy to set

⚠️ We have no org-admin access, so the exact patterns below are from GitHub's
documentation, not tried. Check them in the UI, and test on one repository first.

- **stakater-ab** (where `stakater/*` is another organisation): "Allow select actions and
  reusable workflows", do **not** tick "actions created by GitHub" or "verified
  creators", and allow:

  ```
  stakater/actions/*@*,
  stakater/.github/.github/workflows/*@*
  ```

- **stakater**: GitHub always allows an organisation's own actions and reusable
  workflows under "Allow OWNER, and select non-OWNER…". So in `stakater` the policy
  cannot exclude, for example, `stakater/.github`'s own composite actions (which still
  use third-party actions today). Allow no non-`stakater` actions (untick "actions
  created by GitHub" and "verified creators", list no patterns), and **migrate those
  composites first** (M.2: into this repository, or rewritten without third-party
  actions). Do not try to `!`-block them: they live under `.github/actions/…` next to
  the reusable workflows every repository calls, GitHub's documentation does not say
  how `*` treats `/`, and a too-wide pattern would block those workflows and break
  every caller. The order below already puts the switch after M.2.
- In both: tick "Require actions to be pinned to a full-length commit SHA".

Local actions (`uses: ./...`) are always allowed; they are code in the repository
itself.

## The order (flipping it first would break most pipelines)

1. **Baseline**: list every `uses:` in every non-archived repository of both orgs
   (SA-9817). Today most of them are third-party.
2. **Migrate** to the standard pipelines (ADR-008, stories ST.1–ST.4), pilot first: one
   change there reaches most repositories. Then product repositories (M.1 Reloader
   first, then M.3), following `docs/migrating.md`.
3. **Audit mode**: before the switch, run the baseline again; any repository still
   using a third-party action gets an issue with an owner and a date, or is archived.
4. **Flip** the policy in `stakater-ab`, then `stakater`, on a quiet day; watch the
   failed-run list for a week.
5. **Keep it**: the policy blocks new third-party actions at run time. A repository
   that needs a new action adds it here first (`/add-action`).

## How to verify it is on

- An org admin: `gh api orgs/<org>/actions/permissions` shows
  `"allowed_actions": "selected"`, and `gh api orgs/<org>/actions/permissions/selected-actions`
  shows only the patterns above, with `github_owned_allowed: false` and
  `verified_allowed: false`.
- Anyone: a test workflow in a scratch repository with
  `uses: actions/checkout@<sha>` fails to start with "not allowed".

## Status (2026-12-05)

Not enforced. The policies cannot be read without org-admin rights (`gh api` returned
403); the migration (M.1–M.3) has not started; SA-9822 tracks the switch.
