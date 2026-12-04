# semver-tag

Computes the next semantic version tag and creates it through the GitHub API. Replaces
[`anothrNick/github-tag-action`](https://github.com/anothrNick/github-tag-action) (1.73.0 / 1.75.0)
for the options Stakater workflows use. Needs the tags in the checkout (`fetch-depth: 0`); it also
runs `git fetch --tags origin`.

## Usage

```yaml
- uses: stakater/actions/semver-tag@<full-commit-sha> # <tag>
  id: generate_tag
  with:
    token: ${{ secrets.GH_TOKEN }}
    with-v: true
    default-bump: patch
    dry-run: true
- run: echo "${{ steps.generate_tag.outputs.new_tag }}"
```

## Inputs and outputs

| Input (upstream env) | Default | Description |
|---|---|---|
| `token` (`GITHUB_TOKEN`) | `github.token` | Creates `refs/tags/<new_tag>` via `POST repos/{repo}/git/refs`. |
| `default-bump` (`DEFAULT_BUMP`) | `minor` | `major`, `minor`, `patch` or `none`, used when no marker is found. |
| `with-v` (`WITH_V`) | `false` | Prefix tags with `v`. |
| `custom-tag` (`CUSTOM_TAG`) | `''` | Create exactly this tag. |
| `dry-run` (`DRY_RUN`) | `false` | Compute and output only. |

| Output | Description |
|---|---|
| `new_tag` | The new tag; the latest tag when there are no new commits or the bump is `none`. |
| `old_tag` | The latest semver tag before this run (`0.0.0` / `v0.0.0` if none). |

## Behaviour (same as upstream)

- Latest tag = highest `X.Y.Z` tag by version sort (`vX.Y.Z` or `X.Y.Z` when `with-v`).
- Commit messages since that tag are searched for `#major`, `#minor`, `#patch`, `#none`, in that order;
  otherwise `default-bump` applies. Pre-release and build parts are not produced.
- If HEAD already carries the latest tag, nothing is created and `new_tag` is that tag.

## Differences and not supported

- `RELEASE_BRANCHES`: dropped. Upstream only uses it to turn `PRERELEASE` back off, and no caller sets
  `PRERELEASE`, so it had no effect. Remove it when migrating.
- `custom-tag` is created even when HEAD already carries the latest semver tag (upstream silently skipped it).
- Not supported: `PRERELEASE`, `PRERELEASE_SUFFIX`, `TAG_PREFIX`, `INITIAL_VERSION`, `TAG_CONTEXT=branch`,
  `BRANCH_HISTORY`, custom marker tokens, `FORCE_WITHOUT_CHANGES`, `TAG_MESSAGE` (annotated tags),
  `GIT_API_TAGGING=false`, `SOURCE`, outputs `tag` and `part`.
