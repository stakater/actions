# Releasing

How a release of `stakater/actions` is cut (ADR-006). A release is outward-facing:
every caller's Renovate proposes it. Cut one only with the owner's explicit approval.

## When

- A fix or a pinned-tool bump that callers need (security fixes: as soon as the
  cooldown allows, ADR-004).
- New actions or inputs that a caller is waiting for.
- Not for docs-only changes.

## Which version

Whole repository, `vX.Y.Z` (Semantic Versioning):

| Change since the last release | Bump |
|---|---|
| A caller-used input or output removed or changed in meaning | major |
| A new action, or a new input or output | minor |
| A fix, or a pinned tool or vendored action updated with no interface change | patch |

Read the `Unreleased` section of `CHANGELOG.md`: it must already list every user-visible
change (each PR adds its line). If something is missing, fix the CHANGELOG first.

## Steps

1. **Release PR.** On a branch `release/vX.Y.Z` from `main`: in `CHANGELOG.md`, rename
   `## [Unreleased]` to `## [X.Y.Z] - YYYY-MM-DD`, and add a new empty
   `## [Unreleased]` above it. Open a PR titled `release: vX.Y.Z`. It is reviewed like
   any other PR; `make verify` and CI must be green.
2. **Merge** it. Note the merge commit's full SHA (`git rev-parse origin/main` right
   after the merge, or `gh pr view <n> --json mergeCommit`).
3. **Check that commit is green**: every check on it passed
   (`gh api repos/stakater/actions/commits/<sha>/check-runs`).
4. **Publish the release on exactly that commit**, with the CHANGELOG section as notes:

   ```sh
   gh release create vX.Y.Z --repo stakater/actions --target <full sha> \
     --title vX.Y.Z --notes-file <the section, saved to a file>
   ```

5. **Verify**: `git ls-remote --tags https://github.com/stakater/actions vX.Y.Z` prints
   `<full sha>`, and `gh release view vX.Y.Z --repo stakater/actions` shows the notes.
6. Record the release (tag and SHA) on the Jira story and in the roadmap if it closes one.

A release tag is **never moved or deleted**. A bad release is fixed by the next one.

## What callers do

```yaml
- uses: stakater/actions/<name>@<full sha of the release> # vX.Y.Z
```

Their own Renovate (the `github-actions` manager) keeps the SHA and the comment current.

## Owner settings that make tags immutable

⚠️ Not set yet; until they are, "never moved" is a rule, not a guarantee:

- a tag ruleset for `v*` that blocks updates and deletions (and restricts creation to
  the release managers);
- GitHub "immutable releases" for the repository.
