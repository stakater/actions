#!/usr/bin/env bash
# Installs opm for setup-opm (see README): pinned sha256 (upstream publishes checksums.txt but no signature).
# Env: VERSION, RUNNER_OS, RUNNER_ARCH, RUNNER_TEMP, GITHUB_PATH, GITHUB_OUTPUT (set by the runner or the test).
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }
v="v${VERSION#v}"
case "$RUNNER_OS/$RUNNER_ARCH" in
  Linux/X64) arch=amd64 ;;
  Linux/ARM64) arch=arm64 ;;
  *) die "setup-opm: supports linux/amd64 and linux/arm64 only, not $RUNNER_OS/$RUNNER_ARCH" ;;
esac
# sha256 from the release's checksums.txt, cross-checked (README)
case "$v/$arch" in
  v1.74.0/amd64) sha=cf1bd699be72e0a4511208afdf45444fc47d21eb2ffed0c204520ff50b5a4691 ;;
  v1.74.0/arm64) sha=348a9682975eb220bea3b98b83aa82dc6d2630e6868331ed9bf14f97e462d8be ;;
  v1.50.0/amd64) sha=d9bfdc08dd9640c1d9085d191f10f884f2ef29370db1ac097a73a0e23e803f95 ;;
  v1.50.0/arm64) sha=888b5ef195d0de6b5defa9f64784415d9ca17f55802b5e8c33e08b0cb7b92a87 ;;
  *) die "no checksum for opm $v linux/$arch; add its checksum to setup-opm/install.sh" ;;
esac
tmp="$(mktemp -d)"
bin="linux-$arch-opm"
curl -sSfL --retry 3 -o "$tmp/$bin" "https://github.com/operator-framework/operator-registry/releases/download/$v/$bin"
echo "$sha  $tmp/$bin" | sha256sum -c --quiet - || die "sha256 mismatch for $bin $v (expected $sha)"
dir="$RUNNER_TEMP/opm-$v/bin"
mkdir -p "$dir"
install -m 0755 "$tmp/$bin" "$dir/opm"
rm -rf "$tmp"
echo "$dir" >> "$GITHUB_PATH"
{ echo "version=$v"; echo "path=$dir"; } >> "$GITHUB_OUTPUT"
