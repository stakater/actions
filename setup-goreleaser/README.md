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
| `version` | `2.20.3` | `X.Y.Z`, leading `v` accepted. Default is the newest release at least 7 days old on 2026-12-04. |

## Outputs

| Output | Description |
|---|---|
| `version` | The version installed, e.g. `2.20.3`. |

## Trust model

1. cosign `v3.1.6` is downloaded from the sigstore/cosign GitHub release and checked against a hardcoded
   sha256 (`linux-amd64`, `linux-arm64`). Those values come from that release's `cosign_checksums.txt`, whose
   sigstore bundle was verified (identity `keyless@projectsigstore.iam.gserviceaccount.com`, issuer
   `https://accounts.google.com`) with an independently installed cosign on 2026-12-04. It is used only
   inside the action and is not left on `PATH`.
2. GoReleaser's `checksums.txt` and `checksums.txt.sigstore.json` are downloaded and verified with
   `cosign verify-blob`, requiring the certificate identity
   `https://github.com/goreleaser/goreleaser/.github/workflows/release.yml@refs/tags/v<version>` and issuer
   `https://token.actions.githubusercontent.com`. So any version works, and the trust anchor is GoReleaser's
   own release workflow (via Sigstore/Fulcio/Rekor), not just GitHub's download server.
3. For pinned versions (`PINNED` in `setup.sh`, currently 2.20.3) the sha256 from `checksums.txt` must also
   equal the hardcoded one, taken from the signed `checksums.txt` verified on 2026-12-04.
4. The tarball is checked with `sha256sum -c` before only the `goreleaser` binary is extracted.

Releases without a `checksums.txt.sigstore.json` (older ones signed with `.sig`/`.pem`) are rejected.

## Not supported (on purpose)

- `version: latest` / `~> v2`: pin a version (Renovate can bump it). A floating version skips the cooldown.
- `args`, `workdir`, `install-only`: run `goreleaser ...` in your own step; this action is always install-only.
- `distribution: goreleaser-pro`: not used by the callers checked (stakater/Reloader).
- macOS and Windows runners; only `ubuntu-*` runners on X64 and ARM64.
