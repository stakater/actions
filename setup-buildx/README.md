# setup-buildx

Creates a `docker-container` buildx builder, boots it, and makes it the current builder (`--use`), so
later `docker buildx build` calls (and [`docker-build-push`](../docker-build-push)) use it.
Own replacement for [`docker/setup-buildx-action`](https://github.com/docker/setup-buildx-action)
(SA-9916).

## Inputs

| Input | Required | Default | Description |
|---|---|---|---|
| `image` | no | `moby/buildkit@sha256:baf6…0b4c` (v0.35.1) | BuildKit image. Pin it by digest. Ignored when `driver-opts` sets `image=` |
| `driver-opts` | no | `""` | Extra driver options, one `key=value` per line (e.g. `network=host`) |
| `buildkitd-flags` | no | `""` | Flags for buildkitd (e.g. `--debug`) |

## Outputs

| Output | Description |
|---|---|
| `name` | Name of the builder created (`builder-<uuid>`) |

## Usage

```yaml
- uses: stakater/actions/setup-buildx@<commit-sha> # main
```

## Pinned image

`moby/buildkit:v0.35.1` (released 2026-11-19), index digest
`sha256:baf6138eb8c37644800c7c913fba051e840ebb9ba13eaf92d92ef9a1712d0b4c`, resolved with
`docker buildx imagetools inspect moby/buildkit:v0.35.1`.

Some `stakater/.github` workflows pass `driver-opts: image=moby/buildkit:v0.10.6` (or `v0.9.3`): an
old BuildKit pinned only by tag. That still works here (`image=` in `driver-opts` wins), but drop it when
migrating and use the pinned default.

## Differences from upstream

- The builder is not removed at the end of the job (upstream `cleanup` post step); composite
  actions have no post steps and hosted runners are ephemeral.
- Not supported: drivers other than `docker-container`, `version` (uses the buildx on the runner),
  `name`, `endpoint`, `platforms`, `append`, `config`/`config-inline`, `install`, `use: false`,
  `keep-state`, `cache-binary`, outputs other than `name`. No Stakater workflow uses them.
