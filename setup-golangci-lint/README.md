# setup-golangci-lint

Installs a pinned **golangci-lint** ([golangci/golangci-lint](https://github.com/golangci/golangci-lint)) on
`linux/amd64` and `linux/arm64` runners, verified against a sha256 hardcoded in [`install.sh`](install.sh), and puts it
on `PATH`.

Replaces: [`golangci/golangci-lint-action`](https://github.com/golangci/golangci-lint-action). This only installs the
binary; run `golangci-lint run` yourself, with Go already on `PATH` (use [`setup-go`](../setup-go)).

## Inputs

| Name | Default | Description |
|------|---------|-------------|
| `version` | `v2.16.0` | golangci-lint version (leading `v` optional). Must be in the checksum table. |

## Outputs

| Name | Description |
|------|-------------|
| `version` | Installed version, with leading `v`. |
| `path` | Directory holding `golangci-lint` (already on `PATH`). |

## Usage

```yaml
      - uses: stakater/actions/setup-go@<full commit sha of a release> # vX.Y.Z
        with:
          go-version: "1.25"
      - uses: stakater/actions/setup-golangci-lint@<full commit sha of a release> # vX.Y.Z
        with:
          version: v2.10.1
      - run: golangci-lint run --timeout 5m
        working-directory: function
```

## Pinned versions

Versions in the table: `v2.16.0` (the current release), `v2.10.1` (what a caller passes to `golangci-lint-action`
today). An unknown version, or an arch other than amd64/arm64, fails with
`add its checksum to setup-golangci-lint/install.sh`.

Download: `https://github.com/golangci/golangci-lint/releases/download/<v>/golangci-lint-<v without v>-linux-<arch>.tar.gz`;
the binary is `golangci-lint-<v without v>-linux-<arch>/golangci-lint` inside it.

Checksums come from the release asset `golangci-lint-<v without v>-checksums.txt`, not from hashing a download,
cross-checked (2026-12-18) against the digest GitHub recorded at upload (`hack/update-checksum.sh`) and against the
upstream's GitHub artifact attestation (`gh attestation verify <tarball> --repo golangci/golangci-lint`: SLSA provenance
signed by `golangci/golangci-lint/.github/workflows/release.yml@refs/tags/<v>`).

### Signature

golangci-lint publishes no cosign signature of its checksums file. It does publish a GitHub artifact attestation for
each release asset; this action uses it as the cross-check when a version enters the table and ⚠️ does not verify it at
run time (that would need an authenticated `gh attestation verify`; see the roadmap follow-ups). Only the pinned sha256 is
checked.

Not supported, from `golangci-lint-action`: `args`, `working-directory`, `only-new-issues`, `problem-matchers`,
`verify`, `install-mode` (`goinstall`, `none`), `install-only`, `github-token`, and every cache input (ADR-005: no action
here caches; `golangci-lint` keeps its own cache under `~/.cache/golangci-lint` for the job only). Pass flags to
`golangci-lint run` and set `working-directory:` on the `run:` step.

## Adding a version

Renovate bumps the `default:` (marker `# renovate: datasource=github-releases ...` above it). The test workflow then
fails until someone adds both amd64 and arm64 checksums to the `case` table in `install.sh`, from the checksums file,
cross-checked with `hack/update-checksum.sh` (and `gh attestation verify`). Keep every version in the table at a release
that is at least 7 days old.
