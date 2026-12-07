# github-app-token

Mints a GitHub App installation token in bash (`openssl` signs the JWT, `curl` calls the
API), masks it and returns it as an output. Own replacement (ADR-003) for
`actions/create-github-app-token`.

```yaml
- id: app
  uses: stakater/actions/github-app-token@<full sha> # vX.Y.Z
  with:
    app-id: ${{ secrets.RELEASE_APP_ID }}
    private-key: ${{ secrets.RELEASE_APP_PRIVATE_KEY }}
    permission-contents: write
- env:
    GH_TOKEN: ${{ steps.app.outputs.token }}
  run: gh release create ...
```

## Inputs

| Input | Default | Description |
|---|---|---|
| `app-id` | (required) | The app's numeric ID, or its client ID (`Iv…`). |
| `private-key` | (required) | The app's private key, PEM. A single-line secret with literal `\n` is accepted. |
| `owner` | `''` | Owner of the installation. Empty: this repository's owner, and `repositories` defaults to this repository. |
| `repositories` | `''` | Repositories the token may access, newline- or comma-separated. Empty with `owner` set: every repository of the installation. |
| `permission-contents` | `''` | `read` or `write`: limits the token's contents permission. Empty: the app's own permissions. |
| `github-api-url` | `${{ github.api_url }}` | The REST API URL. |

## Outputs

| Output | Description |
|---|---|
| `token` | The installation token, masked. Valid for one hour. |

## Replaces

`actions/create-github-app-token` as Stakater workflows use it (`app-id`, `private-key`,
`owner`, `repositories`, output `token`), plus `permission-contents` for the go-service
release (ST.1b).

## Not supported

- **Revocation at the end of the job.** Upstream revokes the token in a post step; a
  composite action has none. Revoke it yourself in a final step when the job is done:

  ```yaml
  - if: always() && steps.app.outputs.token != ''
    env:
      GH_TOKEN: ${{ steps.app.outputs.token }}
    run: |
      set -euo pipefail
      gh api -X DELETE /installation/token
  ```

- Permissions other than `contents` (`permission-<name>` inputs of upstream), outputs
  `installation-id` and `app-slug`, `skip-token-revoke`, proxy settings.

## Trust model

- The private key is written to a mode-600 file in a temporary directory that is removed
  when the script exits; it never appears on a command line, in an environment of a
  child process other than `openssl`, or in the log.
- The JWT lives 9 minutes (`iat` backdated 60 s for clock skew) and is sent from a
  header file (`curl -H @file`), never on a command line.
- Repository and owner names are validated (`[A-Za-z0-9._-]+`) before they go into an API
  path. The API answer decides everything else; errors say which call failed and why
  (401: wrong key or app ID; 404: app not installed there).
- Tested against a local fake API that verifies the JWT signature with the app's public
  key (`testdata/fake-api.py`), with throwaway keys generated in the test.
