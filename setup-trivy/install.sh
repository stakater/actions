#!/usr/bin/env bash
# Installs trivy for setup-trivy (see README): cosign signature on the checksums file, our pinned sha256 listed in it, then the tarball against that sha256.
# Env: VERSION, RUNNER_OS, RUNNER_ARCH, RUNNER_TEMP, GITHUB_PATH, GITHUB_OUTPUT, COSIGN_VERSION (set by the runner or the test).
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }
v="v${VERSION#v}"
case "$RUNNER_OS/$RUNNER_ARCH" in
  Linux/X64) arch=amd64 ;;
  Linux/ARM64) arch=arm64 ;;
  *) die "setup-trivy: supports linux/amd64 and linux/arm64 only, not $RUNNER_OS/$RUNNER_ARCH" ;;
esac
case "$arch" in amd64) tarch=64bit ;; arm64) tarch=ARM64 ;; esac
# sha256 from the release's trivy_<v>_checksums.txt (its signature is verified below)
case "$v/$arch" in
  v0.76.2/amd64) sha=bc0fc726e017b8927a62b2d3531d7a84ee01769daf5c99ed866dced54089fdbf ;;
  v0.76.2/arm64) sha=ab9d51f86e6a5fb936f605faff6b593ac51bc378fff4d3e8b9d58358b9c367c3 ;;
  *) die "no checksum for trivy $v linux/$arch; add its checksum to setup-trivy/install.sh" ;;
esac
tmp="$(mktemp -d)"
base="https://github.com/aquasecurity/trivy/releases/download/$v"
tarball="trivy_${v#v}_Linux-$tarch.tar.gz"
sums="trivy_${v#v}_checksums.txt"

# cosign, installed by ../setup-cosign/install.sh (its pinned sha256) into a temp dir, not on PATH
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
: > "$tmp/cosign.out"
RUNNER_TEMP="$tmp" GITHUB_PATH=/dev/null GITHUB_OUTPUT="$tmp/cosign.out" VERSION="${COSIGN_VERSION:?COSIGN_VERSION must be set}" \
  bash "$here/../setup-cosign/install.sh" >&2
cosign="$(sed -n "s/^path=//p" "$tmp/cosign.out")/cosign"
curl -sSfL --retry 3 -o "$tmp/$sums" "$base/$sums"
curl -sSfL --retry 3 -o "$tmp/$sums.sigstore.json" "$base/$sums.sigstore.json"
"$cosign" verify-blob "$tmp/$sums" --bundle "$tmp/$sums.sigstore.json" \
  --certificate-identity "https://github.com/aquasecurity/trivy/.github/workflows/reusable-release.yaml@refs/tags/$v" \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  || die "signature check failed for $sums"
grep -qxF "$sha  $tarball" "$tmp/$sums" || die "signed $sums does not list $sha for $tarball"

curl -sSfL --retry 3 -o "$tmp/$tarball" "$base/$tarball"
echo "$sha  $tmp/$tarball" | sha256sum -c --quiet - || die "sha256 mismatch for $tarball (expected $sha)"
tar -xzf "$tmp/$tarball" -C "$tmp" trivy
dir="$RUNNER_TEMP/trivy-$v/bin"
mkdir -p "$dir"
install -m 0755 "$tmp/trivy" "$dir/trivy"
rm -rf "$tmp"
echo "$dir" >> "$GITHUB_PATH"
{ echo "version=$v"; echo "path=$dir"; } >> "$GITHUB_OUTPUT"
