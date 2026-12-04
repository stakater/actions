#!/usr/bin/env bash
# Installs cosign for setup-cosign (see README); also used by setup-trivy, setup-yq and setup-kubectl to get a verified cosign.
# Env: VERSION, RUNNER_OS, RUNNER_ARCH, RUNNER_TEMP, GITHUB_PATH, GITHUB_OUTPUT (set by the runner or the test).
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }
v="v${VERSION#v}"
case "$RUNNER_OS/$RUNNER_ARCH" in
  Linux/X64) arch=amd64 ;;
  Linux/ARM64) arch=arm64 ;;
  *) die "setup-cosign: supports linux/amd64 and linux/arm64 only, not $RUNNER_OS/$RUNNER_ARCH" ;;
esac
# sha256 from the release's cosign_checksums.txt
case "$v/$arch" in
  v3.1.6/amd64) sha=318a99ade4156a0c4113aa983b46c0a0830fa7896a096c63121ee47b610a94c6 ;;
  v3.1.6/arm64) sha=bbb2ebc765f483cf9fac42da8763dddc2b55b350ee12ea0c44a520a6d6d52334 ;;
  *) die "no checksum for cosign $v linux/$arch; add its checksum to setup-cosign/install.sh" ;;
esac
tmp="$(mktemp -d)"
curl -sSfL --retry 3 -o "$tmp/cosign" "https://github.com/sigstore/cosign/releases/download/$v/cosign-linux-$arch"
echo "$sha  $tmp/cosign" | sha256sum -c --quiet - || die "sha256 mismatch for cosign-linux-$arch $v (expected $sha)"
dir="$RUNNER_TEMP/cosign-$v/bin"
mkdir -p "$dir"
install -m 0755 "$tmp/cosign" "$dir/cosign"
rm -rf "$tmp"
echo "$dir" >> "$GITHUB_PATH"
{ echo "version=$v"; echo "path=$dir"; } >> "$GITHUB_OUTPUT"
