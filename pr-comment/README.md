# pr-comment

Posts a comment on a pull request with `gh api`, or updates the comment it posted before.
Replaces [`mshick/add-pr-comment`](https://github.com/mshick/add-pr-comment) for what Stakater
callers use (7 uses in `stakater/.github`).

## Usage

```yaml
- uses: stakater/actions/pr-comment@<full-commit-sha> # <tag>
  if: always()
  with:
    message-success: "@${{ github.actor }} Image is available for testing."
    message-failure: "@${{ github.actor }} Build has failed!"
    allow-repeats: true
```

Update one comment in place on every run (as the operator coverage report does):

```yaml
- uses: stakater/actions/pr-comment@<full-commit-sha> # <tag>
  with:
    message-id: coverage-report
    message: ${{ steps.coverage.outputs.report }}
```

## Inputs

| Input | Default | Description |
|---|---|---|
| `token` | `github.token` | May comment on the pull request (`pull-requests: write`). mshick never read the `GITHUB_TOKEN` env var the callers set (it used its `repo-token` input, default `github.token`): drop that env and leave `token` at its default, which is what mshick used. Masked; reaches `gh` through `GH_TOKEN`, never argv. |
| `message` | `''` | Comment text when no status-specific message applies. |
| `message-success` / `message-failure` | `''` | Comment text when `status` is `success` / `failure`; falls back to `message`. |
| `status` | `job.status` | Picks the message. Any other value (`cancelled`, …) uses `message`. |
| `message-id` | `add-pr-comment` | Written as a hidden marker `<!-- add-pr-comment:<id> -->` at the top of the comment. Letters, digits, `.` `_` `:` `-` only. |
| `allow-repeats` | `false` | Exactly `true` or `false`. `true` always posts a new comment. `false` updates the first comment (oldest, all pages) written by a bot (`user.type` Bot; every caller comments as github-actions[bot]) whose body starts with the marker, or posts one if there is none. |
| `issue` | `''` | Pull request number. Without it: the event's `pull_request.number` (or `issue.number`); on other events (push) the first pull request `GET /repos/{repo}/commits/{sha}/pulls` returns. If there is none, the action logs a notice and posts nothing (as upstream). |

No outputs (no caller reads mshick's `comment-created`, `comment-updated`, `comment-id`).

A message with no text for the current status (for example `status: cancelled` with only
`message-success`/`message-failure`) fails the step. Every read (the commit lookup, the comment
list) happens before any write; a failed read fails the step and posts nothing.

## Callers (stakater/.github, ccd16f3)

| Caller | Uses |
|---|---|
| `push_container.yaml`, `push_container_only.yaml` | `message-success`, `message-failure`, `allow-repeats: false`; push events, so the PR comes from the commit lookup |
| `pull_request_container_build.yaml`, `pull_request_versioned_doc.yaml`, `pull_request_closed.yaml`, `.github/actions/operator/notify` | `message-success`, `message-failure`, `allow-repeats: true` |
| `.github/actions/operator/coverage` | `message-id: coverage-report`, `message`, `allow-repeats` default (`false`): one comment updated per run. Its PR number comes from `jwalton/gh-find-current-pr`; when migrating, pass it as `issue`. |

## Not supported (no caller uses them)

`message-path`, `message-cancelled`, `message-skipped`, `refresh-message-position`, `repo-owner`,
`repo-name`, `update-only`, `preformatted`, `find`/`replace`, `proxy-url`, and the outputs.
Commenting on another repository. Bodies over 65,536 characters fail with HTTP 422 (no truncation).

## Trust model and limits

- A marker comment is only updated if a bot wrote it and its body starts with the marker. A
  marker written by a person (member or not), or quoted mid-body by a bot, is ignored and a new
  comment is posted.
- `status` defaults to `${{ job.status }}`: with the caller step under a top-level `if: always()`,
  it is the job's status. A failure inside a composite action does not change `job.status`
  (same as mshick). This comes from reading the runner source, not from a test: the test
  covers only the success path.
- The marker is mshick v3's exactly (`<!-- add-pr-comment:<id> -->`, a blank line, the message),
  so the first run after migrating updates the comment mshick wrote.
- Tested only against a stub of `gh` (`testdata/`); no real API call is made in CI. The local
  tests need bash 4.4 or later (`inherit_errexit`); macOS's bash 3.2 cannot run them.
