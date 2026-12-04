# setup-qemu

Registers QEMU `binfmt_misc` handlers on the runner so `docker buildx` can build and run images for
other CPU architectures. Own replacement for
[`docker/setup-qemu-action`](https://github.com/docker/setup-qemu-action) (SA-9916).

It runs `docker run --rm --privileged tonistiigi/binfmt@sha256:… --install <platforms>`, exactly the
image upstream uses, but pinned by digest.

## Inputs

| Input | Required | Default | Description |
|---|---|---|---|
| `platforms` | no | `all` | Comma-separated platforms to install emulators for, e.g. `arm64,arm`, or `all` |

No outputs.

## Usage

```yaml
- uses: stakater/actions/setup-qemu@<full commit sha of a release> # vX.Y.Z
```

## Pinned image

`tonistiigi/binfmt:qemu-v10.2.3` (released 2026-06-08), index digest
`sha256:400a4873b838d1b89194d982c45e5fb3cda4593fbfd7e08a02e76b03b21166f0`, resolved with
`docker buildx imagetools inspect tonistiigi/binfmt:qemu-v10.2.3`. To update: pick a `qemu-v*` tag at
least 7 days old, resolve its digest the same way, and change `IMAGE` in `action.yml`.

## Not supported

`image` (override of the binfmt image), `cache-image`, `reset`, and the `platforms` output. No
Stakater workflow uses them.
