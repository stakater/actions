# repository-dispatch

Sends a `repository_dispatch` event with `gh api`. Replaces
[`peter-evans/repository-dispatch`](https://github.com/peter-evans/repository-dispatch).

## Usage

```yaml
- uses: stakater/actions/repository-dispatch@<full-commit-sha> # <tag>
  with:
    token: ${{ secrets.PUBLISH_TOKEN }}
    repository: stakater/reloader-docs
    event-type: update-docs-workflow
    client-payload: '{"version": "v1.2.3"}'
```

## Inputs

| Input | Default | Description |
|---|---|---|
| `token` | `github.token` | Token allowed to dispatch to `repository` (contents write). |
| `repository` | `github.repository` | Target `owner/name`. |
| `event-type` | (required) | The `event_type`. |
| `client-payload` | `{}` | Must be a JSON object; validated with `jq` and sent as `client_payload`. The request body is built with `jq`, never by string concatenation. |
| `dry-run` | `false` | Exactly `true` or `false`; `true` prints the body instead of sending it. |

No outputs. `jq` reads the payload from stdin, not the command line, but the input still reaches the
step as an environment variable, which Linux caps at 128 KiB. GitHub also limits `client_payload` to
10 top-level properties.
