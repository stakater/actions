# setup-go

Installs a Go toolchain from <https://go.dev/dl/>, verified by sha256, and puts it on `PATH`.
Replaces [`actions/setup-go`](https://github.com/actions/setup-go) (not vendored: see below).

## Usage

```yaml
- uses: stakater/actions/setup-go@<full-commit-sha> # <tag>
  with:
    go-version-file: go.mod
- run: go version
```

## Inputs

| Input | Default | Description |
|---|---|---|
| `go-version` | `''` | `1.26.11` (exact), or `1.26` (latest stable `1.26.x`). A leading `go` is accepted. Wins over `go-version-file` when both are set, like `actions/setup-go`. |
| `go-version-file` | `''` | Path to `go.mod` or `go.work`. Uses the higher of the `toolchain` and `go` directives (as Go does: an older `toolchain` line is ignored). `go 1.26` (no patch) resolves to the latest stable `1.26.x`. |

Accepted forms: `1.26.11`, `1.26`, prereleases such as `1.27rc1` (with a `::warning`), each with an optional
leading `go`. **Not accepted:** ranges and aliases such as `~1.26`, `^1.26`, `>=1.26`, `1.x`, `1.26.x`,
`stable`, `oldstable`; they fail with a clear error.

One of the two must be set; there is no default version.

## Outputs

| Output | Description |
|---|---|
| `go-version` | The version installed, e.g. `1.26.11`. |

## What it sets

- `PATH`: `$RUNNER_TEMP/go-<version>/go/bin` first, then `$(go env GOPATH)/bin` (so `go install`ed tools run, as with `actions/setup-go`).
- `GOROOT=$RUNNER_TEMP/go-<version>/go`.
- `GOTOOLCHAIN=local`: a `go.mod` that asks for a newer Go fails the build instead of silently
  downloading another toolchain that this action never verified. The action's own `go` commands also run
  with `GOTOOLCHAIN=local`, so a `go.mod` in the caller's working directory cannot trigger a download either.

## Trust model

1. The version list and sha256 come from `https://go.dev/dl/?mode=json&include=all`, fetched over HTTPS
   (`--proto =https --tlsv1.2`) at run time. Go releases too often for a hand-maintained table to cover
   every version, so for most versions **the trust anchor is TLS to go.dev**: whoever controls go.dev
   (or its TLS) controls both the tarball and its checksum. That is the same trust `actions/setup-go` gives,
   minus its fallback to a GitHub-hosted mirror.
2. For the versions Stakater pins today, `action.yml` also carries a hardcoded table (`GO_SHA256`):
   Go 1.26.10, 1.26.11 and 1.25.14 (latest 1.25.x), `linux-amd64` and `linux-arm64`. These values were
   taken from the go.dev JSON on 2026-12-04 and compared with `https://dl.google.com/go/<file>.sha256`.
   Both are run by Google, so that comparison is a consistency check, not an independent source. When the requested file is in the table, the go.dev checksum **must equal** the pinned one or
   the action fails, so a later change on go.dev cannot swap these versions.
3. The tarball is downloaded from `https://go.dev/dl/<file>` and checked with `sha256sum -c` against
   that checksum before it is extracted.

Add a version to `GO_SHA256` in `action.yml` when a repo starts pinning it. Not done: verifying against the Go checksum
database (`golang.org/toolchain` module in sum.golang.org), which would be an independent, transparency-logged
source; and a 7-day cooldown when resolving a bare minor such as `1.26` (the go.dev JSON has no release
dates), so `1.26` picks up a new patch on the day it ships. Pin an exact version to avoid that.

## Not supported (on purpose)

- `cache`, `cache-dependency-path`: no caching at all. A cache restored into a later job is a cache-poisoning
  path (a PR job can write a cache entry that a release job then trusts), and Reloader already sets
  `cache: false` everywhere.
- `check-latest`: an exact version is exact; a bare minor always resolves to the latest patch.
- `architecture`, `token`, `.go-version`/`.tool-versions` files, stable/oldstable aliases, macOS and Windows runners.
  Only `ubuntu-*` runners on X64 and ARM64.

## Migrating from actions/setup-go

- Keep `go-version` / `go-version-file`; drop `cache:`, `cache-dependency-path:` and `check-latest:`
  (unknown inputs only warn, but they do nothing here).
- `GOTOOLCHAIN=local` stays set for the rest of the job. `go install tool@latest` (or `@vX`) then fails when that
  tool's `go.mod` needs a newer Go than the one installed, instead of downloading a toolchain. Pin the tool to a
  version that builds with your Go, or raise `go-version`. Known callers that do this: stakater/.github
  `run-govulncheck.sh`, `helm.mk` and `generate-api-reference.sh`.
- macOS/Windows jobs need another way to get Go.

## Why not vendor actions/setup-go

It downloads Go from a GitHub-hosted mirror (`actions/go-versions`) with no independent checksum check, and its
default-on cache is a cache-poisoning risk. This action is one short bash script and has neither.
