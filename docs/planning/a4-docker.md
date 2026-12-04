# A.4 — container builds

> **Written after the implementation** (method deviation, see `docs/method.md`). It records what was built and why, so a cold session can maintain it.

Story: `docs/roadmap.md` A.4 (✅ Done; approved 2026-12-04). PR #4.

## Why (one paragraph)
The docker/* actions are large JavaScript wrappers around the docker CLI and pull
unpinned helper images; the CLI is on every runner.

## Governing constraints
ADR-004 (images by digest), ADR-005 (no `cache-from`/`cache-to`), invariant 6 (secrets).

## Prior art
docker buildx `--metadata-file` (upstream build-push-action reads the same file).

## Design
Logic in `<name>/<name>.sh` (setup-qemu: one inline step), `action.yml` maps inputs to env. `docker-login`: password
on stdin, masked, single line (one trailing newline trimmed, as upstream). `setup-qemu`:
tonistiigi/binfmt pinned by digest. `setup-buildx`: docker-container driver; **the
BuildKit image must be pinned by digest from every route** — the `image` input and any
`image` field in `driver-opts`, parsed the way buildx does (comma-separated fields,
case-insensitive keys, quotes refused, at most one image), so the tag-only
`moby/buildkit:v0.10.6` some callers pass is refused. `docker-build-push`: every value
passed as `--flag=value`, list items one argument each; secrets verbatim to 0600 temp
files (no quotes, CRLF and whitespace-only lines handled as upstream); labels need
`key=`; provenance default close to upstream (`mode=max` for public repositories, `mode=min`
otherwise, builder-id in both; unknown visibility gives `mode=min`, a deliberate
deviation: upstream assumes public); outputs digest, imageid, metadata.

## Checks (red first)
amd64 + arm64: foreign-arch containers run under QEMU; builder runs the pinned BuildKit;
multi-arch push to a local `registry:2` (by digest) with the digest output matching
`imagetools inspect`; a build-arg containing `$(touch /tmp/pwned)` arrives unchanged and
runs nothing; wrong and empty passwords fail.

## Human steps and outward-facing actions
None.

## Out of scope
Dropped inputs are listed in each README (cache, provenance/sbom, ecr, …). Callers must
drop `cache-to: type=inline` and the BuildKit v0.10.6 pin when migrating. ⚠️ Not tested
against Docker Hub or GHCR.

## Done means
Roadmap A.4 Done line; eight test jobs green.
