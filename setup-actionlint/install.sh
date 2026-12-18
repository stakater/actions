#!/usr/bin/env bash
# Installs actionlint for setup-actionlint (see README): pinned sha256 (upstream publishes a checksums file and a GitHub artifact attestation; neither is checked at run time).
# Env: VERSION, RUNNER_OS, RUNNER_ARCH, RUNNER_TEMP, GITHUB_PATH, GITHUB_OUTPUT (set by the runner or the test).
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }
v="v${VERSION#v}"
case "$RUNNER_OS/$RUNNER_ARCH" in
  Linux/X64) arch=amd64 ;;
  Linux/ARM64) arch=arm64 ;;
  *) die "setup-actionlint: supports linux/amd64 and linux/arm64 only, not $RUNNER_OS/$RUNNER_ARCH" ;;
esac
# sha256 from the release's actionlint_<v>_checksums.txt, cross-checked (README)
case "$v/$arch" in
  v1.7.12/amd64) sha=8aca8db96f1b94770f1b0d72b6dddcb1ebb8123cb3712530b08cc387b349a3d8 ;;
  v1.7.12/arm64) sha=325e971b6ba9bfa504672e29be93c24981eeb1c07576d730e9f7c8805afff0c6 ;;
  *) die "no checksum for actionlint $v linux/$arch; add its checksum to setup-actionlint/install.sh" ;;
esac
tmp="$(mktemp -d)"
tarball="actionlint_${v#v}_linux_$arch.tar.gz"
curl -sSfL --retry 3 -o "$tmp/$tarball" "https://github.com/rhysd/actionlint/releases/download/$v/$tarball"
echo "$sha  $tmp/$tarball" | sha256sum -c --quiet - || die "sha256 mismatch for $tarball (expected $sha)"
tar -xzf "$tmp/$tarball" -C "$tmp" actionlint
dir="$RUNNER_TEMP/actionlint-$v/bin"
mkdir -p "$dir"
install -m 0755 "$tmp/actionlint" "$dir/actionlint"
rm -rf "$tmp"
echo "$dir" >> "$GITHUB_PATH"
{ echo "version=$v"; echo "path=$dir"; } >> "$GITHUB_OUTPUT"
