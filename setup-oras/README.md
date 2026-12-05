# setup-oras

Installs a pinned **oras** ([oras-project/oras](https://github.com/oras-project/oras)) on `linux/amd64` and `linux/arm64`
runners and puts it on `PATH`. The release's checksums file is PGP-verified against the key pinned for that version, then
the tarball against a sha256 hardcoded in [`install.sh`](install.sh).

Replaces: [`oras-project/setup-oras`](https://github.com/oras-project/setup-oras). This only installs oras; run it yourself.

## Inputs

| Name | Default | Description |
|------|---------|-------------|
| `version` | `v1.4.0` | oras version (leading `v` optional). Must be in the checksum table. |

## Outputs

| Name | Description |
|------|-------------|
| `version` | Installed version, with leading `v`. |
| `path` | Directory holding `oras` (already on `PATH`). |

## Usage

```yaml
      - uses: stakater/actions/setup-oras@<full commit sha of a release> # vX.Y.Z
      - run: oras tag "$REGISTRY/$CHART:$VERSION" latest
```

## Pinned versions

Versions in the table: `v1.4.0`, `v1.3.1` (the default of `oras-project/setup-oras` v2.0.2, which callers get today). An
unknown version, or an arch other than amd64/arm64, fails with `add its checksum to setup-oras/install.sh`.

Download: `https://github.com/oras-project/oras/releases/download/<v>/oras_<v without v>_linux_{amd64,arm64}.tar.gz`

Checksums come from the release asset `oras_<v>_checksums.txt` (signature-checked, below), cross-checked (2026-12-05)
against the digest GitHub recorded at upload (`hack/update-checksum.sh`).

### Signature

Checked on every run. oras signs `oras_<v>_checksums.txt` with PGP (`.asc` asset). [`keys.asc`](keys.asc) holds the two
public keys that signed the pinned versions, exported from oras's
[`KEYS`](https://github.com/oras-project/oras/blob/3b6df922c93769c4132eee4e0b332a976de78253/KEYS) file at that commit:

| Versions | Key | Fingerprint |
|---|---|---|
| `v1.4.0` | ORAS Project Release Signing | `C6FC42F0DE84A345FAADB742F44418110791EF37` |
| `v1.3.1` | Terry Howe (maintainer) | `2DA461D13B0C27845EDFA77FE462A3894CBAAA47` |

`install.sh` runs `gpgv` (on every Ubuntu runner) with only those keys, requires the valid signature to come from the
fingerprint pinned for that version, then requires the signed file to list exactly the pinned sha256 for the tarball, and
only then downloads the tarball and checks it. No keyserver is contacted.

oras v1.4.0 also publishes a Sigstore SLSA provenance attestation; it is not checked (v1.3.1 has none, and the PGP
signature covers both).

Not supported: the `url` and `checksum` inputs of `setup-oras` (custom builds).

## Adding a version

Renovate bumps the `default:` (marker `# renovate: datasource=github-releases ...` above it). The test workflow then fails
until someone adds both amd64 and arm64 checksums and the signer's fingerprint to the `case` table in `install.sh`. Newer
releases are signed by the release key already pinned; a version signed by another key needs that key added to
`keys.asc` from oras's `KEYS` file, reviewed in the PR. Keep every version in the table at a release that is at least
7 days old.
