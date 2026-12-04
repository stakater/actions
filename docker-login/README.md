# docker-login

Logs in to a container registry with `docker login --username … --password-stdin`.
Own replacement for [`docker/login-action`](https://github.com/docker/login-action) (SA-9916).

## Inputs

| Input | Required | Default | Description |
|---|---|---|---|
| `registry` | no | `""` (Docker Hub) | Registry host, e.g. `ghcr.io`, `quay.io` |
| `username` | yes | | Username |
| `password` | yes | | Password or token. Pass it from a secret |

No outputs.

## Usage

```yaml
- uses: stakater/actions/docker-login@<full commit sha of a release> # vX.Y.Z
  with:
    registry: ghcr.io
    username: stakater-user
    password: ${{ secrets.GITHUB_TOKEN }}
```

## Behaviour and differences from upstream

- The password goes to `docker login` on stdin, never on the command line, and is masked with
  `::add-mask::`. A password containing a newline is refused ("password must be a single line"),
  because `::add-mask::` masks one line only. One trailing `\n` or `\r\n` is dropped first from both
  username and password, as upstream's `core.getInput` trims (e.g. a secret saved from a file).
- **Masking covers `secrets.*` only in the step's env header.** GitHub prints each step's `with:`
  and `env:` values before the step runs. Values that come from `secrets.*` are already masked
  there; a value from a step output or other expression is printed in clear before this action's
  `::add-mask::` runs. Pass credentials from `secrets.*`.
- The logic lives in [`docker-login.sh`](docker-login.sh); `action.yml` only maps inputs to env.
- Credentials are written to `~/.docker/config.json` as `docker login` always does.
- **No logout.** Upstream logs out in a post step; composite actions cannot have post steps.
  GitHub-hosted runners are ephemeral and destroyed after the job, so the credential dies with the
  VM. On a self-hosted (persistent) runner, run `docker logout <registry>` yourself at the end of
  the job, with `if: always()`.
- Not supported: `ecr` (AWS ECR auto-login), `scope`, `logout: false` (there is never a logout),
  multi-registry `registry-auth` YAML. No Stakater workflow uses them; call the action once per
  registry instead.
