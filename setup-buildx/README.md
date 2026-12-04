# setup-buildx

Creates a `docker-container` buildx builder, boots it, and makes it the current builder (`--use`), so
later `docker buildx build` calls (and [`docker-build-push`](../docker-build-push)) use it.
Own replacement for [`docker/setup-buildx-action`](https://github.com/docker/setup-buildx-action)
(SA-9916).

## Inputs

| Input | Required | Default | Description |
|---|---|---|---|
| `image` | no | `moby/buildkit@sha256:baf6…0b4c` (v0.35.1) | BuildKit image, must end in `@sha256:<64 hex>`. An `image=` line in `driver-opts` overrides it and must be pinned too |
| `driver-opts` | no | `""` | Extra driver options, one `key=value` per line (e.g. `network=host`) |
| `buildkitd-flags` | no | `""` | Flags for buildkitd (e.g. `--debug`) |

## Outputs

| Output | Description |
|---|---|
| `name` | Name of the builder created (`builder-<uuid>`) |

## Usage

```yaml
- uses: stakater/actions/setup-buildx@<full commit sha of a release> # vX.Y.Z
```

## Pinned image

`moby/buildkit:v0.35.1` (released 2026-11-19), index digest
`sha256:baf6138eb8c37644800c7c913fba051e840ebb9ba13eaf92d92ef9a1712d0b4c`, resolved with
`docker buildx imagetools inspect moby/buildkit:v0.35.1`.

**Any BuildKit image not pinned by digest is refused** ("BuildKit image must be pinned by digest"),
whether it comes from `image` or from an `image=` line in `driver-opts`. That includes the tag-only
images some `stakater/.github` workflows pass today, `driver-opts: image=moby/buildkit:v0.10.6` and
`image=moby/buildkit:v0.9.3`. Two reasons: a tag can be repointed to different code at any time, and
those releases predate BuildKit v0.12.5, which fixed the January 2024 "Leaky Vessels" BuildKit CVEs
(CVE-2024-23651, CVE-2024-23652, CVE-2024-23653). Drop that `driver-opts` line when migrating and use
the pinned default.

buildx reads each `--driver-opt` as a CSV record (`a=1,b=2`) and a later `image=` wins, so every
`driver-opts` line is checked the way buildx will read it: a line containing `"` or `'` is refused,
each line is split on `,`, every field whose key (trimmed, any case) is `image` must be pinned, and more
than one `image` field in total is refused. When `driver-opts` has no `image` field, the `image` input
is used.

The logic lives in [`setup-buildx.sh`](setup-buildx.sh); `action.yml` only maps inputs to env.

## Differences from upstream

- The builder is not removed at the end of the job (upstream `cleanup` post step); composite
  actions have no post steps and hosted runners are ephemeral.
- Not supported: drivers other than `docker-container`, `version` (uses the buildx on the runner),
  `name`, `endpoint`, `platforms`, `append`, `config`/`config-inline`, `install`, `use: false`,
  `keep-state`, `cache-binary`, outputs other than `name`. No Stakater workflow uses them.
