# create-pull-request

Commits every change in the workspace to a branch, force-pushes it to `origin`, and opens (or updates)
a pull request with `gh`. Replaces [`peter-evans/create-pull-request`](https://github.com/peter-evans/create-pull-request)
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
| `signoff` | `false` | Add `Signed-off-by`. |
| `labels` | `''` | Comma- or newline-separated; the labels must already exist. |
| `dry-run` | `false` | Commit and push, then print the PR instead of opening it. |

| Output | Description |
|---|---|
| `pull-request-number`, `pull-request-url` | Empty when there was nothing to commit. |
| `pull-request-branch` | The branch pushed. |

Author is `github.actor`, committer is `github-actions[bot]`, as upstream. If there are no changes,
nothing happens. If an open PR already exists for the branch, its title, body and labels are updated.

## Not supported (no caller uses them)

`add-paths`, `committer`/`author`, `push-to-fork`, `delete-branch`, `draft`, `assignees`, `reviewers`,
`team-reviewers`, `milestone`, rebasing onto an updated base, other `branch-suffix` values, and
`pull-request-operation`/`pull-request-head-sha` outputs. The workspace is left on the new branch.
