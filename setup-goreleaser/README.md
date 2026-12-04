# setup-goreleaser

Installs [GoReleaser](https://goreleaser.com) (OSS) from its GitHub release and puts it on `PATH`.
Replaces [`goreleaser/goreleaser-action`](https://github.com/goreleaser/goreleaser-action). It only installs;
run GoReleaser yourself in the next step.

## Usage

```yaml
- uses: stakater/actions/setup-goreleaser@<full-commit-sha> # <tag>
  with:
    version: 2.20.3
- run: goreleaser release --clean
  env:
    GITHUB_TOKEN: ${{ secrets.PUBLISH_TOKEN }}
```

## Inputs

| Input | Default | Description |
|---|---|---|
| `version` | `2.20.3` | `X.Y.Z`, leading `v` accepted. Must be listed in `GORELEASER_SHA256` in `action.yml`; any other version fails with "add its checksum to setup-goreleaser/action.yml" (ADR-004). Default is the newest release at least 7 days old on 2026-12-04; Renovate bumps it (`# renovate:` marker), then add the checksums in the same PR. |

## Outputs

| Output | Description |
|---|---|
| `version` | The version installed, e.g. `2.20.3`. |

## Trust model

1. cosign `v3.1.6` (`COSIGN_VERSION` in `action.yml`, the same version as `setup-cosign`) is downloaded from the sigstore/cosign GitHub release and checked against a hardcoded
   sha256 (`linux-amd64`, `linux-arm64`). Those values come from that release's `cosign_checksums.txt`, whose
   sigstore bundle was verified (identity `keyless@projectsigstore.iam.gserviceaccount.com`, issuer
   `https://accounts.google.com`) with an independently installed cosign on 2026-12-04. It is used only
   inside the action and is not left on `PATH`.
2. GoReleaser's `checksums.txt` and `checksums.txt.sigstore.json` are downloaded and verified with
   `cosign verify-blob`, requiring the certificate identity
   `https://github.com/goreleaser/goreleaser/.github/workflows/release.yml@refs/tags/v<version>` and issuer
   `https://token.actions.githubusercontent.com`. So the trust anchor is GoReleaser's
   own release workflow (via Sigstore/Fulcio/Rekor), not just GitHub's download server.
3. The sha256 in that signed `checksums.txt` must also equal the hardcoded one in `GORELEASER_SHA256`
   (taken from the signed `checksums.txt`, verified 2026-12-04). Only pinned versions install.
4. The tarball is checked with `sha256sum -c` before only the `goreleaser` binary is extracted.

Releases without a `checksums.txt.sigstore.json` (older ones signed with `.sig`/`.pem`) are rejected.

## Migrating from goreleaser/goreleaser-action

Replace `version: latest` with a pinned version (or drop it for the default) and move `args:` / `workdir:` into
a `run: goreleaser <args>` step (with `working-directory:`), keeping the same `env:` (e.g. `GITHUB_TOKEN`).

## Not supported (on purpose)

- `version: latest`, `~> v2` or any range: pin a version (Renovate can bump it). A floating version skips the cooldown and the checksum table.
- `args`, `workdir`, `install-only`: run `goreleaser ...` in your own step; this action is always install-only.
- `distribution: goreleaser-pro`: not used by the callers checked (stakater/Reloader).
- macOS and Windows runners; only `ubuntu-*` runners on X64 and ARM64.
