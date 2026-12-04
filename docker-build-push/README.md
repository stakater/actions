# docker-build-push

Builds an image with `docker buildx build` and optionally pushes or loads it.
Own replacement for [`docker/build-push-action`](https://github.com/docker/build-push-action)
(SA-9916), covering the inputs Stakater workflows use. Run [`setup-buildx`](../setup-buildx) (and
[`setup-qemu`](../setup-qemu) for multi-arch) first.

## Inputs

| Input | Default | Description |
|---|---|---|
| `context` | `.` | Build context path |
| `file` | `<context>/Dockerfile` | Dockerfile path |
| `platforms` | builder's | Comma-separated, e.g. `linux/amd64,linux/arm64,linux/arm` |
| `tags` | | One per line and/or comma-separated |
| `labels` | | One `key=value` per line |
| `build-args` | | One `KEY=value` per line |
| `build-contexts` | | One `name=path` per line |
| `secrets` | | One `id=value` per line, value verbatim; use with `RUN --mount=type=secret,id=<id>` |
| `target` | | Stage to build |
| `pull` | `false` | `--pull` |
| `push` | `false` | `--push` |
| `load` | `false` | `--load` (single platform) |

Boolean inputs must be exactly `true` or `false`.

## Outputs

| Output | Description |
|---|---|
| `digest` | Image digest (the index digest for multi-arch), from `containerimage.digest` |
| `imageid` | Config digest (`containerimage.config.digest`) for a single-platform build; for multi-platform, the index digest (as upstream) |
| `metadata` | The whole `--metadata-file` JSON, on one line |

## Usage

```yaml
- uses: stakater/actions/setup-qemu@<full commit sha of a release> # vX.Y.Z
- uses: stakater/actions/setup-buildx@<full commit sha of a release> # vX.Y.Z
- id: build
  uses: stakater/actions/docker-build-push@<full commit sha of a release> # vX.Y.Z
  with:
    context: .
    file: Dockerfile
    platforms: linux/amd64,linux/arm64
    pull: true
    push: true
    tags: |
      ghcr.io/stakater/app:1.2.3
    build-args: |
      VERSION=1.2.3
    labels: |
      org.opencontainers.image.revision=${{ github.sha }}
```

## How input is handled

The logic lives in [`docker-build-push.sh`](docker-build-push.sh); `action.yml` only maps inputs to
env. Every list item becomes exactly one `--flag=value` argument in a bash array passed to `docker`:
no word-splitting, no globbing, no `eval`, and an item that starts with `--` stays a value. Blank lines
are skipped. Only `tags` also splits on commas (as upstream); the other lists split on newlines only, so
values may contain commas and spaces.

- `tags`, `labels`, `build-args`, `build-contexts`: each line is trimmed, as upstream. A `labels` line
  without `key=` is refused instead of silently becoming a key.
- `secrets`: each line is taken **verbatim** (not trimmed, as upstream's `trimWhitespace: false`) and
  split at the first `=`. A trailing `\r` (CRLF input) is dropped; a whitespace-only line is skipped
  with a warning, as upstream. Differences from upstream, all of which fail loudly instead of changing a
  value: upstream parses CSV quoting (`"..."`), we refuse any line containing `"`; upstream skips an
  empty value with a warning, we fail; the id must match `[A-Za-z0-9_.-]+`. A value cannot span
  lines. Each value is masked, written to a `0600` file under `$RUNNER_TEMP`, passed as
  `--secret=id=<id>,src=<file>`, and the file is deleted when the step ends.
- **Masking covers `secrets.*` only in the step's env header.** GitHub prints each step's `with:`
  and `env:` values before the step runs. Values that come from `secrets.*` are already masked
  there; a value from a step output or other expression is printed in clear before this action's
  `::add-mask::` runs. Pass secrets from `secrets.*`.

## Provenance

As upstream does when `provenance`/`attests` are unset (`src/context.ts`, `getAttestArgs`), every
build that is not `load: true` gets `--attest=type=provenance,…,builder-id=<server>/<repo>/actions/runs/<run id>/attempts/<attempt>`:

- public repository (`repository.private` is `false` in `$GITHUB_EVENT_PATH`): `mode=max`;
- private repository: `mode=min,inline-only=true`;
- visibility unknown (no event payload or no `repository`): `mode=min,inline-only=true`. **Upstream
  treats unknown as public (`max`)**; we pick `min` so a private repo's build details never leak.
- `BUILDX_NO_DEFAULT_ATTESTATIONS=true` turns it off, as upstream.

Upstream also skips the default when BuildKit is older than v0.11; we do not check, because
`setup-buildx` defaults to v0.35.1. There is no `provenance` input to override it.

## Intentionally not supported

- **`cache-from` / `cache-to` (any cache)**: banned. A shared build cache can be poisoned by a
  less-trusted workflow and then baked into a release image. Callers that set `cache-to: type=inline`
  (several `stakater/.github` workflows and `reloader-enterprise`) must drop it when migrating.
- `context` default is the local path `.`, not upstream's Git URL context.
- Not implemented because no Stakater workflow uses them: `builder` (the current builder from
  `setup-buildx` is used), `provenance`, `sbom`, `attests`, `annotations`, `outputs`, `no-cache`,
  `no-cache-filters`, `network`, `shm-size`, `ulimit`, `ssh`, `secret-files`, `secret-envs`,
  `allow`, `add-hosts`, `cgroup-parent`, `call`, `github-token`. Provenance follows upstream's
  default (see above); no SBOM, as upstream when `sbom` is unset.
- No job summary / build record export.
