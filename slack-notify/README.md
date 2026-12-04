# slack-notify

Posts a run status to a Slack incoming webhook with `curl`. Replaces
[`8398a7/action-slack`](https://github.com/8398a7/action-slack) (archived upstream).

## Usage

```yaml
- uses: stakater/actions/slack-notify@<full-commit-sha> # <tag>
  if: always()
  with:
    webhook-url: ${{ secrets.STAKATER_DELIVERY_SLACK_WEBHOOK }}
    status: ${{ job.status }}
    fields: repo,author,action,eventName,ref,workflow
```

## Inputs

| Input | Default | Description |
|---|---|---|
| `webhook-url` | (required) | Slack webhook URL, from a secret. Masked, passed to `curl` on stdin, never printed. |
| `status` | (required) | `success`, `failure`, `cancelled` (pass `job.status`), or `custom`. |
| `fields` | `repo,commit` | Comma-separated: `repo`, `message`, `commit`, `author`, `action`, `eventName`, `ref`, `workflow`, or `all`. |
| `custom-payload` | `''` | Slack message JSON sent unchanged when `status: custom`. |
| `github-token` | `''` | Optional. Reads the commit message and author from the API; without it they come from the event payload. |

No outputs. The message matches action-slack's layout: text `:white_check_mark: Succeeded GitHub Actions` (or Failed / Canceled), one attachment coloured `good` / `danger` / `warning` with the chosen fields.

## Migrating from 8398a7/action-slack

- `env.SLACK_WEBHOOK_URL` becomes the `webhook-url` input. `env.GITHUB_TOKEN` becomes `github-token` (optional).
- `custom_payload` becomes `custom-payload` and must be **strict JSON**. action-slack evaluated it as
  JavaScript, so payloads written as `{ attachments: [{ text: `...` }] }` must be rewritten as
  `{"attachments": [{"text": "..."}]}`; the action fails on anything that is not a JSON object.

## Not supported (no caller uses them)

`mention`, `if_mention`, `author_name`, `channel`, `username`, `icon_emoji`, `job_name`, the `job`, `took` and `pullRequest` fields, and `text` overrides.
