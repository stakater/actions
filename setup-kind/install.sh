#!/usr/bin/env bash
# Installs kind for setup-kind (see README).
# Env: VERSION, RUNNER_OS, RUNNER_ARCH, RUNNER_TEMP, GITHUB_PATH, GITHUB_OUTPUT (set by the runner or the test).
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }
v="v${VERSION#v}"
case "$RUNNER_OS/$RUNNER_ARCH" in
  Linux/X64) arch=amd64 ;;
  Linux/ARM64) arch=arm64 ;;
  *) die "setup-kind: supports linux/amd64 and linux/arm64 only, not $RUNNER_OS/$RUNNER_ARCH" ;;
esac
# sha256 from the release's kind-linux-<arch>.sha256sum files
case "$v/$arch" in
  v0.33.0/amd64) sha=aee6151561422756b764a4ae28e7f44cda5af5a9eead3cc9985112b1de8d8e0d ;;
  v0.33.0/arm64) sha=20022bee6cfcd5086cb7234d218e3454e6090022f2a8f55d1fa7fcf42c3867a2 ;;
  v0.23.0/amd64) sha=1d86e3069ffbe3da9f1a918618aecbc778e00c75f838882d0dfa2d363bc4a68c ;;
  v0.23.0/arm64) sha=a416d6c311882337f0e56910e4a2e1f8c106ec70c22cbf0ac1dd8f33c1e284fe ;;
  *) die "no checksum for kind $v linux/$arch; add its checksum to setup-kind/install.sh" ;;
esac
tmp="$(mktemp -d)"
curl -sSfL --retry 3 -o "$tmp/kind" "https://github.com/kubernetes-sigs/kind/releases/download/$v/kind-linux-$arch"
echo "$sha  $tmp/kind" | sha256sum -c --quiet - || die "sha256 mismatch for kind-linux-$arch $v (expected $sha)"
dir="$RUNNER_TEMP/kind-$v/bin"
mkdir -p "$dir"
install -m 0755 "$tmp/kind" "$dir/kind"
rm -rf "$tmp"
echo "$dir" >> "$GITHUB_PATH"
{ echo "version=$v"; echo "path=$dir"; } >> "$GITHUB_OUTPUT"
