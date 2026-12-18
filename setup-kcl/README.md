# setup-kcl

Installs a pinned **KCL CLI** (`kcl`; [kcl-lang/cli](https://github.com/kcl-lang/cli)) on `linux/amd64` and
`linux/arm64` runners, verified against a sha256 hardcoded in [`install.sh`](install.sh), and puts it on `PATH`.

Replaces: running `kcl` from a container image in callers (an image pulled by tag, with its own copy of the CLI), and
the upstream `curl … install-cli.sh | sh`. Run `kcl`, `kcl mod`, `kcl fmt`, `kcl test` and so on yourself.

## Inputs

| Name | Default | Description |
|------|---------|-------------|
| `version` | `v0.13.3` | KCL CLI version (leading `v` optional). Must be in the checksum table. |

## Outputs

| Name | Description |
|------|-------------|
| `version` | Installed version, with leading `v`. |
| `path` | Directory holding `kcl` (already on `PATH`). |

## Usage

```yaml
      - uses: stakater/actions/setup-kcl@<full commit sha of a release> # vX.Y.Z
        with:
          version: v0.11.2
      - run: |
          set -euo pipefail
          kcl fmt --recursive .
          kcl test ./...
```

## Pinned versions

Versions in the table: `v0.13.3` (the current release), `v0.11.2` (the `edition` a caller's `kcl.mod` declares). An
unknown version, or an arch other than amd64/arm64, fails with `add its checksum to setup-kcl/install.sh`.

Download: `https://github.com/kcl-lang/cli/releases/download/<v>/kcl-<v>-linux-<arch>.tar.gz`; the binary is `kcl` at
the root of the tarball. The `linux-musl-amd64` tarball some releases also carry is not used.

Checksums come from the release asset `cli_<v without v>_checksums.txt`, not from hashing a download, cross-checked
(2026-12-18) against the digest GitHub recorded at upload (`hack/update-checksum.sh`; recorded for v0.13.3, not for
v0.11.2, which predates GitHub recording digests) and against a download of each tarball hashed outside GitHub, for
both architectures.

### Signature

None published. kcl-lang/cli releases with GoReleaser without signing or attesting: no cosign signature, no GitHub
artifact attestation (checked for v0.13.3 and v0.11.2). Only the pinned sha256 is checked.

Not supported: the `kcl` container image's bundled tools, `kcl mod` dependency downloads (they go to the registry the
caller's `kcl.mod` names and are not verified by this action), macOS and Windows binaries, the `linux-musl` tarball.

## Adding a version

Renovate bumps the `default:` (marker `# renovate: datasource=github-releases ...` above it). The test workflow then
fails until someone adds both amd64 and arm64 checksums to the `case` table in `install.sh`, from the checksums file,
cross-checked with `hack/update-checksum.sh`. Keep every version in the table at a release that is at least 7 days old.
