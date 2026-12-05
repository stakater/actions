#!/usr/bin/env bash
# Installs vale for setup-vale (see README): pinned sha256 (upstream publishes a checksums file but no signature).
# Env: VERSION, RUNNER_OS, RUNNER_ARCH, RUNNER_TEMP, GITHUB_PATH, GITHUB_OUTPUT (set by the runner or the test).
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }
v="v${VERSION#v}"
case "$RUNNER_OS/$RUNNER_ARCH" in
  Linux/X64) arch=amd64 varch=64-bit ;;
  Linux/ARM64) arch=arm64 varch=arm64 ;;
  *) die "setup-vale: supports linux/amd64 and linux/arm64 only, not $RUNNER_OS/$RUNNER_ARCH" ;;
esac
# sha256 from the release's vale_<v>_checksums.txt, cross-checked (README)
case "$v/$arch" in
  v3.28.1/amd64) sha=068954ad869ebec24b8dec6ebcd1cbb1fd5f5a83e966a35baedfae8b2cdc093a ;;
  v3.28.1/arm64) sha=af0ca36ec6133ba20093295591e43ed2823b2632520d1f3811293aa4cbe758f2 ;;
  v3.25.1/amd64) sha=4bf5c5176b682b1da0830f471584d3494f1c2e27ee3029e1ad6f6661d4962182 ;;
  v3.25.1/arm64) sha=2a69755b68118c612c455fc0c5ea1b9438519aa1c852e3fb303b3ad97141bbb0 ;;
  *) die "no checksum for vale $v linux/$arch; add its checksum to setup-vale/install.sh" ;;
esac
tmp="$(mktemp -d)"
tarball="vale_${v#v}_Linux_$varch.tar.gz"
curl -sSfL --retry 3 -o "$tmp/$tarball" "https://github.com/vale-cli/vale/releases/download/$v/$tarball"
echo "$sha  $tmp/$tarball" | sha256sum -c --quiet - || die "sha256 mismatch for $tarball (expected $sha)"
tar -xzf "$tmp/$tarball" -C "$tmp" vale
dir="$RUNNER_TEMP/vale-$v/bin"
mkdir -p "$dir"
install -m 0755 "$tmp/vale" "$dir/vale"
rm -rf "$tmp"
echo "$dir" >> "$GITHUB_PATH"
{ echo "version=$v"; echo "path=$dir"; } >> "$GITHUB_OUTPUT"
