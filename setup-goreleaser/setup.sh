#!/usr/bin/env bash
# Install GoReleaser: pinned cosign verifies the signature on checksums.txt, then sha256 of the tarball.
# Trust model: see README.md.
set -euo pipefail

COSIGN_VERSION=3.1.6
# From https://github.com/sigstore/cosign/releases/download/v3.1.6/cosign_checksums.txt, whose sigstore
# bundle was verified (identity keyless@projectsigstore.iam.gserviceaccount.com) on 2026-12-04.
declare -A COSIGN_SHA256=(
  [amd64]=318a99ade4156a0c4113aa983b46c0a0830fa7896a096c63121ee47b610a94c6
  [arm64]=bbb2ebc765f483cf9fac42da8763dddc2b55b350ee12ea0c44a520a6d6d52334
)
# Pinned GoReleaser checksums (from its signed checksums.txt, verified 2026-12-04). A listed file must also
# match the checksums.txt downloaded at run time.
declare -A PINNED=(
  [2.20.3/goreleaser_Linux_x86_64.tar.gz]=a36d5d7d07a5e538e052cef2a9f93f1cd4af493cf5a3712b9177c1ebe360f0e7
  [2.20.3/goreleaser_Linux_arm64.tar.gz]=cfce0afc7bcc14447df211cc10c0012cfc395646070bcf23e840b16cbce6d204
)

die() {
  echo "::error title=setup-goreleaser::$*"
  exit 1
}
fetch() { curl -sSfL --retry 3 --proto '=https' --tlsv1.2 -o "$1" "$2"; }

version="${INPUT_VERSION#v}"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "version must be X.Y.Z (got '${INPUT_VERSION}'); latest is not supported"

case "${RUNNER_OS:-}/${RUNNER_ARCH:-}" in
  Linux/X64) arch=amd64 asset=goreleaser_Linux_x86_64.tar.gz ;;
  Linux/ARM64) arch=arm64 asset=goreleaser_Linux_arm64.tar.gz ;;
  *) die "unsupported runner ${RUNNER_OS:-?}/${RUNNER_ARCH:-?}: only Linux X64 and ARM64" ;;
esac

work=$(mktemp -d "$RUNNER_TEMP/setup-goreleaser.XXXXXX")
trap 'rm -rf "$work"' EXIT

fetch "$work/cosign" "https://github.com/sigstore/cosign/releases/download/v$COSIGN_VERSION/cosign-linux-$arch"
echo "${COSIGN_SHA256[$arch]}  $work/cosign" | sha256sum -c --quiet || die "sha256 mismatch for cosign $COSIGN_VERSION"
chmod +x "$work/cosign"

base="https://github.com/goreleaser/goreleaser/releases/download/v$version"
fetch "$work/checksums.txt" "$base/checksums.txt" || die "GoReleaser v$version not found"
fetch "$work/checksums.txt.sigstore.json" "$base/checksums.txt.sigstore.json" ||
  die "GoReleaser v$version has no checksums.txt.sigstore.json; only releases signed with a sigstore bundle are supported"
"$work/cosign" verify-blob \
  --bundle "$work/checksums.txt.sigstore.json" \
  --certificate-identity "https://github.com/goreleaser/goreleaser/.github/workflows/release.yml@refs/tags/v$version" \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  "$work/checksums.txt" || die "cosign signature on checksums.txt of GoReleaser v$version did not verify"

sha=$(awk -v f="$asset" '$2 == f { print $1 }' "$work/checksums.txt")
[[ -n "$sha" ]] || die "$asset not listed in checksums.txt of v$version"
pinned="${PINNED[$version/$asset]:-}"
[[ -z "$pinned" || "$pinned" == "$sha" ]] || die "checksum for $asset v$version ($sha) does not match the pinned one ($pinned) in setup-goreleaser/setup.sh"

fetch "$work/$asset" "$base/$asset"
echo "$sha  $work/$asset" | sha256sum -c --quiet || die "sha256 mismatch for downloaded $asset"

bin="$RUNNER_TEMP/goreleaser-$version/bin"
mkdir -p "$bin"
tar -xzf "$work/$asset" -C "$bin" goreleaser
echo "$bin" >>"$GITHUB_PATH"
echo "version=$version" >>"$GITHUB_OUTPUT"
"$bin/goreleaser" --version
