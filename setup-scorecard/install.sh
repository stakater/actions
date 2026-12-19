#!/usr/bin/env bash
# Installs the OpenSSF Scorecard CLI for setup-scorecard (see README): the tarball against our pinned sha256, then its
# SLSA provenance (the release's multiple.intoto.jsonl, a sigstore bundle) with cosign against Scorecard's release identity.
# Env: VERSION, RUNNER_OS, RUNNER_ARCH, RUNNER_TEMP, GITHUB_PATH, GITHUB_OUTPUT, COSIGN_VERSION (set by the runner or the test).
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }
v="v${VERSION#v}"
case "$RUNNER_OS/$RUNNER_ARCH" in
  Linux/X64) arch=amd64 ;;
  Linux/ARM64) arch=arm64 ;;
  *) die "setup-scorecard: supports linux/amd64 and linux/arm64 only, not $RUNNER_OS/$RUNNER_ARCH" ;;
esac
# sha256 from the release's scorecard_checksums.txt, cross-checked (README)
case "$v/$arch" in
  v5.7.0/amd64) sha=3b08ec0a8681806c3e744ec9210742a502c7d66f06f25523b70f7128738235d3 ;;
  v5.7.0/arm64) sha=4e1e472e629689aff5877ddf160e3df0d0bc9a94694342d91b17a5f3f83581e2 ;;
  v5.6.0/amd64) sha=19bde07129450cb65a95c6e3b9f34e034341579e6f0e241546ec3ae6efb2dd9a ;;
  v5.6.0/arm64) sha=3eacaceb3fdee6d0ba5df6ede45d1ada73321949029921bb63633802e8ec5951 ;;
  *) die "no checksum for scorecard $v linux/$arch; add its checksum to setup-scorecard/install.sh" ;;
esac
tmp="$(mktemp -d)"
base="https://github.com/ossf/scorecard/releases/download/$v"
tarball="scorecard_${v#v}_linux_$arch.tar.gz"
provenance="multiple.intoto.jsonl"

curl -sSfL --retry 3 -o "$tmp/$tarball" "$base/$tarball"
echo "$sha  $tmp/$tarball" | sha256sum -c --quiet - || die "sha256 mismatch for $tarball (expected $sha)"

# cosign, installed by ../setup-cosign/install.sh (its pinned sha256) into a temp dir, not on PATH
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
: > "$tmp/cosign.out"
RUNNER_TEMP="$tmp" GITHUB_PATH=/dev/null GITHUB_OUTPUT="$tmp/cosign.out" VERSION="${COSIGN_VERSION:?COSIGN_VERSION must be set}" \
  bash "$here/../setup-cosign/install.sh" >&2
cosign="$(sed -n "s/^path=//p" "$tmp/cosign.out")/cosign"
curl -sSfL --retry 3 -o "$tmp/$provenance" "$base/$provenance"
# Scorecard signs its provenance through the SLSA generic generator (slsa-framework/slsa-github-generator), so the
# certificate's identity is the generator's reusable workflow; the source repository and tag claims bind it to this release.
# cosign also requires the tarball's digest to be a subject of the signed statement.
"$cosign" verify-blob-attestation "$tmp/$tarball" --bundle "$tmp/$provenance" --type slsaprovenance \
  --certificate-identity-regexp '^https://github\.com/slsa-framework/slsa-github-generator/\.github/workflows/generator_generic_slsa3\.yml@refs/tags/v[0-9.]+$' \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-github-workflow-repository ossf/scorecard \
  --certificate-github-workflow-ref "refs/tags/$v" \
  || die "provenance check failed for $tarball $v"

tar -xzf "$tmp/$tarball" -C "$tmp" scorecard
dir="$RUNNER_TEMP/scorecard-$v/bin"
mkdir -p "$dir"
install -m 0755 "$tmp/scorecard" "$dir/scorecard"
rm -rf "$tmp"
echo "$dir" >> "$GITHUB_PATH"
{ echo "version=$v"; echo "path=$dir"; } >> "$GITHUB_OUTPUT"
