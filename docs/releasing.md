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

| Change since the last release | From 1.0.0 on | While in 0.x |
|---|---|---|
| A caller-used input or output removed or changed in meaning | major | minor (`0.Y+1.0`) |
| A new action, or a new input or output | minor | minor |
| A fix, or a pinned tool or vendored action updated with no interface change | patch | patch |

While in 0.x, a breaking change is listed under `### Removed` or `### Changed` with
what callers must do. 1.0.0 is cut once Reloader and `stakater/.github` use only these
actions (M.1, M.2) and the interface has held through them.

Read the `Unreleased` section of `CHANGELOG.md`: it must already list every user-visible
change (each PR adds its line). If something is missing, fix the CHANGELOG first.

## Steps

0. **Immutable releases are on**, so the release can never be edited or retargeted:
   `gh api repos/stakater/actions/immutable-releases -q .enabled` must print `true`.
   If not, stop and ask the owner (it is a repository setting).
1. **Release PR.** On a branch `release/vX.Y.Z` from `main` (the first one was
   `release/r1-v0.1.0`), in `CHANGELOG.md`:
   - rename `## [Unreleased]` to `## [X.Y.Z] - YYYY-MM-DD` and add a new empty
     `## [Unreleased]` above it (re-date it if the merge slips to another day);
   - update the link references at the bottom:
     `[Unreleased]: https://github.com/stakater/actions/compare/vX.Y.Z...HEAD` and
     `[X.Y.Z]: https://github.com/stakater/actions/releases/tag/vX.Y.Z`.

   Open a PR titled `release: vX.Y.Z`. It is reviewed like any other PR; `make verify`
   and CI must be green.
2. **Merge** it with a merge commit. Take the commit from GitHub, not from a local ref
   (another merge could land in between):
   `sha=$(gh pr view <n> --repo stakater/actions --json mergeCommit -q .mergeCommit.oid)`.
3. **Run every test against exactly that commit.** The action test workflows run on
   pull requests only, so the merge commit itself has only `verify`. Pin a temporary
   branch to `$sha` (nothing can move it, unlike `main`), dispatch every test workflow
   on it, and require **one successful run per workflow**:

   ```sh
   b="release-check/vX.Y.Z"
   gh api repos/stakater/actions/git/refs -f ref="refs/heads/$b" -f sha="$sha"
   git fetch -q origin "$sha"
   want=$(git ls-tree --full-tree --name-only "$sha" .github/workflows/ | grep -c '/test-.*\.yaml$')
   test "$want" -gt 0  # an empty list must never count as "all passed"
   for wf in $(git ls-tree --full-tree --name-only "$sha" .github/workflows/ | grep '/test-.*\.yaml$'); do
     gh workflow run "$(basename "$wf")" --repo stakater/actions --ref "$b"
   done
   # when all have finished (status "completed"):
   gh run list --repo stakater/actions --branch "$b" --event workflow_dispatch -L 100 \
     --json workflowName,headSha,status,conclusion \
     | jq --arg sha "$sha" '[.[] | select(.headSha == $sha and .conclusion == "success")
         | .workflowName] | unique | length'
   # must equal $want; then delete the temporary branch:
   gh api -X DELETE "repos/stakater/actions/git/refs/heads/$b"
   ```

   Also the push run of `ci` (`verify`) on `$sha` must be `success`. This re-checks
   that the pinned download URLs and signatures still verify.
4. **Create the tag first, on that commit.** Creating the ref fails (HTTP 422) if the
   tag already exists, so a release can never attach to a wrong, older tag:

   ```sh
   gh api repos/stakater/actions/git/refs -f ref="refs/tags/vX.Y.Z" -f sha="$sha"
   ```

5. **Publish the release on that tag**, with the CHANGELOG section as notes.
   `--verify-tag` refuses to create a tag, so the release can only use the one from
   step 4:

   ```sh
   awk '/^## \[X\.Y\.Z\]/{f=1;next} /^## \[/{f=0} f && !/^\[.*\]: /' CHANGELOG.md > notes.md
   gh release create vX.Y.Z --repo stakater/actions --verify-tag \
     --title vX.Y.Z --notes-file notes.md --latest
   ```

6. **Verify**: the tag is a commit ref to `$sha`, and the release shows the notes:

   ```sh
   gh api repos/stakater/actions/git/ref/tags/vX.Y.Z -q '.object.type + " " + .object.sha'
   # expect: commit <sha>
   gh release view vX.Y.Z --repo stakater/actions
   ```

   If step 5 fails after step 4, fix the cause and re-run step 5 only: never delete or
   move the tag.
7. Record the release (tag and SHA) on the Jira story and in the roadmap if it closes one.

A release tag is **never moved or deleted**. A bad release is fixed by the next one.

## What callers do

```yaml
- uses: stakater/actions/<name>@<full sha of the release> # vX.Y.Z
```

Their own Renovate (the `github-actions` manager) keeps the SHA and the comment current.

## Owner settings that make tags immutable

⚠️ Not set (checked 2026-12-04: immutable releases disabled, no rulesets). Until they
are, "never moved" is a rule, not a guarantee:

- GitHub "immutable releases" for the repository. Turn it on **before** a release:
  ⚠️ as far as we know it protects only releases published after it is enabled.
- A tag ruleset for `v*` that blocks updates and deletions (and restricts creation to
  the release managers).
