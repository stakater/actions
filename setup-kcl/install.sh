#!/usr/bin/env bash
# Installs the KCL CLI for setup-kcl (see README): pinned sha256 (upstream publishes a checksums file but no signature).
# Env: VERSION, RUNNER_OS, RUNNER_ARCH, RUNNER_TEMP, GITHUB_PATH, GITHUB_OUTPUT (set by the runner or the test).
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }
v="v${VERSION#v}"
case "$RUNNER_OS/$RUNNER_ARCH" in
  Linux/X64) arch=amd64 ;;
  Linux/ARM64) arch=arm64 ;;
  *) die "setup-kcl: supports linux/amd64 and linux/arm64 only, not $RUNNER_OS/$RUNNER_ARCH" ;;
esac
# sha256 from the release's cli_<v>_checksums.txt, cross-checked (README)
case "$v/$arch" in
  v0.13.3/amd64) sha=37c8bf8e965f3f04f512a46fdb1ba471174d7d4592a831123115bcedb77d2633 ;;
  v0.13.3/arm64) sha=f9275285bfe7fb8e6911a7459dd4a81305ff176fac68455431c10de50aff36ff ;;
  v0.11.2/amd64) sha=b4d66353a61f2f2bb6b6d904bd740b47d41168ef541bdb0491ced6b2a53a9f1b ;;
  v0.11.2/arm64) sha=ef0f5db5e3cd14c3c3528cfeb8f95574ae5fba0d25b471733500e3a6aa97a287 ;;
  *) die "no checksum for kcl $v linux/$arch; add its checksum to setup-kcl/install.sh" ;;
esac
tmp="$(mktemp -d)"
tarball="kcl-$v-linux-$arch.tar.gz"
curl -sSfL --retry 3 -o "$tmp/$tarball" "https://github.com/kcl-lang/cli/releases/download/$v/$tarball"
echo "$sha  $tmp/$tarball" | sha256sum -c --quiet - || die "sha256 mismatch for $tarball (expected $sha)"
tar -xzf "$tmp/$tarball" -C "$tmp" kcl
dir="$RUNNER_TEMP/kcl-$v/bin"
mkdir -p "$dir"
install -m 0755 "$tmp/kcl" "$dir/kcl"
rm -rf "$tmp"
echo "$dir" >> "$GITHUB_PATH"
{ echo "version=$v"; echo "path=$dir"; } >> "$GITHUB_OUTPUT"
