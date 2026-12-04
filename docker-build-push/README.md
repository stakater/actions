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
| `secrets` | | One `id=value` per line; use with `RUN --mount=type=secret,id=<id>` |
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
- uses: stakater/actions/setup-qemu@<commit-sha> # main
- uses: stakater/actions/setup-buildx@<commit-sha> # main
- id: build
  uses: stakater/actions/docker-build-push@<commit-sha> # main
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

Every list item becomes exactly one argument in a bash array passed to `docker`: no word-splitting, no
globbing, no `eval`. Lines are trimmed and blank lines skipped. Only `tags` also splits on commas
(as upstream); `labels`, `build-args`, `build-contexts` and `secrets` split on newlines only, so values
may contain commas and spaces. Each secret value is masked, written to a `0600` file under
`$RUNNER_TEMP`, passed as `--secret id=<id>,src=<file>`, and the file is deleted when the step ends.

## Intentionally not supported

- **`cache-from` / `cache-to` (any cache)**: banned. A shared build cache can be poisoned by a
  less-trusted workflow and then baked into a release image. Callers that set `cache-to: type=inline`
  (several `stakater/.github` workflows and `reloader-enterprise`) must drop it when migrating.
- `context` default is the local path `.`, not upstream's Git URL context.
- Not implemented because no Stakater workflow uses them: `builder` (the current builder from
  `setup-buildx` is used), `provenance`, `sbom`, `attests`, `annotations`, `outputs`, `no-cache`,
  `no-cache-filters`, `network`, `shm-size`, `ulimit`, `ssh`, `secret-files`, `secret-envs`,
  `allow`, `add-hosts`, `cgroup-parent`, `call`. Provenance and SBOM follow the buildx defaults
  (min-mode provenance on push), same as upstream when unset.
- No job summary / build record export.
