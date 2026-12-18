# setup-crossplane

Installs a pinned **Crossplane CLI** (`crossplane`; [crossplane/cli](https://github.com/crossplane/cli), before v2.3.0
part of [crossplane/crossplane](https://github.com/crossplane/crossplane) as `crank`) on `linux/amd64` and `linux/arm64`
runners, verified against a sha256 hardcoded in [`install.sh`](install.sh), and puts it on `PATH` as `crossplane`.

Replaces: `curl -sL https://raw.githubusercontent.com/crossplane/crossplane/master/install.sh | sh` in callers (no
third-party action was used). That script runs unreviewed, downloads whatever the bucket serves for "current" and
checks nothing. Run `crossplane xpkg build`, `crossplane render`, `crossplane beta validate` and so on yourself.

## Inputs

| Name | Default | Description |
|------|---------|-------------|
| `version` | `v2.5.1` | Crossplane CLI version (leading `v` optional). Must be in the checksum table. |

## Outputs

| Name | Description |
|------|-------------|
| `version` | Installed version, with leading `v`. |
| `path` | Directory holding `crossplane` (already on `PATH`). |

## Usage

```yaml
      - uses: stakater/actions/setup-crossplane@<full commit sha of a release> # vX.Y.Z
        with:
          version: v2.1.4
      - run: |
          set -euo pipefail
          crossplane render examples/xr.yaml apis/composition.yaml test/functions.yaml | crossplane beta validate test/schemas -
```

## Pinned versions

Versions in the table: `v2.5.1` (the current release), `v2.1.4` (the last CLI released from `crossplane/crossplane`
that keeps in-process `crossplane render` and `crossplane beta validate`; a caller's validation harness depends on
exactly that behaviour). An unknown version, or an arch other than amd64/arm64, fails with
`add its checksum to setup-crossplane/install.sh`.

Download, by version (the choice the upstream `install.sh` makes):

- v2.3.0 and later: `https://cli.crossplane.io/stable/<v>/bin/linux_<arch>/crossplane`
- before v2.3.0: `https://releases.crossplane.io/stable/<v>/bin/linux_<arch>/crank`

Checksums come from the upstream's published file beside each binary (`crossplane.sha256` or `crank.sha256` in the
same directory), not from hashing a download; cross-checked (2026-12-18) by downloading each binary outside GitHub and
hashing it, for both architectures.

### Signature

None published. The Crossplane CLI is not signed or attested, and the GitHub releases of `crossplane/cli` carry no
assets, so there is no GitHub-recorded digest either (`hack/update-checksum.sh` does not apply). ⚠️ The `.sha256` file
and the binary come from the same bucket: the pin fixes the bytes that were reviewed when the version entered the
table; it cannot prove who built them. Only the pinned sha256 is checked.

Not supported: the `XP_CHANNEL=master` channel and the `current` alias (pin a version), macOS and Windows binaries,
the compressed bundles (`crank.tar.gz` / `crossplane-cli.tar.gz`).

## Adding a version

Renovate bumps the `default:` (marker `# renovate: datasource=github-releases ...` above it) from the releases of
`crossplane/cli`. The test workflow then fails until someone adds both amd64 and arm64 checksums to the `case` table in
`install.sh`, from the `.sha256` files described above, and hashes the downloaded binaries to cross-check. Keep every
version in the table at a release that is at least 7 days old.
