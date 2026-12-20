#!/usr/bin/env bash
# Installs golangci-lint for setup-golangci-lint (see README): pinned sha256 (upstream publishes a checksums file and a GitHub artifact attestation; neither is checked at run time).
# Env: VERSION, RUNNER_OS, RUNNER_ARCH, RUNNER_TEMP, GITHUB_PATH, GITHUB_OUTPUT (set by the runner or the test).
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }
v="v${VERSION#v}"
case "$RUNNER_OS/$RUNNER_ARCH" in
  Linux/X64) arch=amd64 ;;
  Linux/ARM64) arch=arm64 ;;
  *) die "setup-golangci-lint: supports linux/amd64 and linux/arm64 only, not $RUNNER_OS/$RUNNER_ARCH" ;;
esac
# sha256 from the release's golangci-lint-<v>-checksums.txt, cross-checked (README)
case "$v/$arch" in
  v2.16.0/amd64) sha=9bb2f6f4a1d527a30f4dbf185efcb6435e86578f3bef62eb0a476467ca15e758 ;;
  v2.16.0/arm64) sha=528fd13315d32c624407cbd1f8e0193cbb469c3911ff5c998fbc5a40091e1066 ;;
  v2.10.1/amd64) sha=dfa775874cf0561b404a02a8f4481fc69b28091da95aa697259820d429b09c99 ;;
  v2.10.1/arm64) sha=6652b42ae02915eb2f9cb2a2e0cac99514c8eded8388d88ae3e06e1a52c00de8 ;;
  *) die "no checksum for golangci-lint $v linux/$arch; add its checksum to setup-golangci-lint/install.sh" ;;
esac
tmp="$(mktemp -d)"
name="golangci-lint-${v#v}-linux-$arch"
tarball="$name.tar.gz"
curl -sSfL --retry 3 -o "$tmp/$tarball" "https://github.com/golangci/golangci-lint/releases/download/$v/$tarball"
echo "$sha  $tmp/$tarball" | sha256sum -c --quiet - || die "sha256 mismatch for $tarball (expected $sha)"
tar -xzf "$tmp/$tarball" -C "$tmp" --strip-components=1 "$name/golangci-lint"
dir="$RUNNER_TEMP/golangci-lint-$v/bin"
mkdir -p "$dir"
install -m 0755 "$tmp/golangci-lint" "$dir/golangci-lint"
rm -rf "$tmp"
echo "$dir" >> "$GITHUB_PATH"
{ echo "version=$v"; echo "path=$dir"; } >> "$GITHUB_OUTPUT"
