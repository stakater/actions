# create-pull-request

Commits every change in the workspace to a branch, pushes it to `origin` with `--force-with-lease`, and
opens (or updates) a pull request with `gh`. Replaces [`peter-evans/create-pull-request`](https://github.com/peter-evans/create-pull-request)
for the inputs Stakater workflows use.

## Usage

```yaml
permissions:
  contents: write
  pull-requests: write
steps:
  - uses: stakater/actions/checkout@<full-commit-sha> # <tag>
  - run: echo "1.2.3" > VERSION
  - uses: stakater/actions/create-pull-request@<full-commit-sha> # <tag>
    with:
      commit-message: Bump version to 1.2.3
      title: Bump version to 1.2.3
      body: Updating VERSION
      branch: update-version
      branch-suffix: random
      signoff: true
      labels: release
```

## Inputs and outputs

| Input | Default | Description |
|---|---|---|
| `token` | `github.token` | Pushes the branch and opens the PR. Replaces any credential `checkout` persisted, for this push only. |
| `commit-message` | `[create-pull-request] automated change` | |
| `title` / `body` | (upstream defaults) | Pull request title and body. |
| `branch` | `create-pull-request/patch` | Branch to push. |
| `branch-suffix` | `''` | `random` appends `-` and 7 random characters. |
| `base` | checked-out branch | Base of the PR. |
| `signoff` | `false` | Add `Signed-off-by`. Exactly `true` or `false`. |
| `labels` | `''` | Comma- or newline-separated; the labels must already exist. |
| `dry-run` | `false` | Exactly `true` or `false`. `true` runs every check, then prints the files it would commit and the PR it would open: nothing is committed, pushed or opened. |

| Output | Description |
|---|---|
| `pull-request-number`, `pull-request-url` | Empty when there was nothing to commit. |
| `pull-request-branch` | The branch pushed. |

> **Warning: every change is committed.** The action runs `git add -A`, so untracked files in the
> workspace (a generated `.env`, credentials a step wrote, build output) are committed and pushed too.
> Make sure the workspace holds only what you mean to propose, or `.gitignore` the rest. No caller
> needs `add-paths` today, so it is not implemented.

**Safety checks, before anything is committed or pushed.** The action refuses (fails, naming the reason)
when `origin`'s effective fetch or push URL (after `insteadOf`, `pushInsteadOf` and `pushurl`, as
`git remote get-url [--push] --all` reports them) is not exactly one `https://github.com/<github.repository>[.git]`
(the checks below are made against that repository, so the push must go there too; credentials in a URL
are stripped before it is printed), when the head branch is the base branch, is the repository's default branch, is protected, or when
its protection cannot be verified (any API error other than "branch not found"). The branch is pushed
with `--force-with-lease` against the commit `ls-remote` just reported, so a concurrent push is never
overwritten.

Author is `github.actor`, committer is `github-actions[bot]`, as upstream. If there are no changes,
nothing happens. If an open PR already exists for the branch, its title, body and labels are updated.

## Not supported (no caller uses them)

`add-paths`, `committer`/`author`, `push-to-fork`, `delete-branch`, `draft`, `assignees`, `reviewers`,
`team-reviewers`, `milestone`, rebasing onto an updated base, other `branch-suffix` values, and
`pull-request-operation`/`pull-request-head-sha` outputs. The workspace is left on the new branch.
