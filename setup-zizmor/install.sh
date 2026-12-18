#!/usr/bin/env bash
# Installs zizmor for setup-zizmor (see README): pinned sha256 (upstream publishes no checksums file; the pin is GitHub's recorded asset digest, cross-checked with the upstream's artifact attestation when it entered the table).
# Env: VERSION, RUNNER_OS, RUNNER_ARCH, RUNNER_TEMP, GITHUB_PATH, GITHUB_OUTPUT (set by the runner or the test).
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }
v="v${VERSION#v}"
case "$RUNNER_OS/$RUNNER_ARCH" in
  Linux/X64) arch=amd64 zarch=x86_64 ;;
  Linux/ARM64) arch=arm64 zarch=aarch64 ;;
  *) die "setup-zizmor: supports linux/amd64 and linux/arm64 only, not $RUNNER_OS/$RUNNER_ARCH" ;;
esac
# sha256: the digest GitHub recorded for the release asset (hack/update-checksum.sh), cross-checked (README)
case "$v/$arch" in
  v1.33.1/amd64) sha=3e6a301c7a820a2501915f5a9de8c0486da82bdec7965f068477538a98743d43 ;;
  v1.33.1/arm64) sha=aa487c792a7cbbe86e4f8dccd3b66de33b3b51813c090aaa0842d7ea08a3fc35 ;;
  *) die "no checksum for zizmor $v linux/$arch; add its checksum to setup-zizmor/install.sh" ;;
esac
tmp="$(mktemp -d)"
tarball="zizmor-$zarch-unknown-linux-gnu.tar.gz"
curl -sSfL --retry 3 -o "$tmp/$tarball" "https://github.com/zizmorcore/zizmor/releases/download/$v/$tarball"
echo "$sha  $tmp/$tarball" | sha256sum -c --quiet - || die "sha256 mismatch for $tarball $v (expected $sha)"
tar -xzf "$tmp/$tarball" -C "$tmp" zizmor
dir="$RUNNER_TEMP/zizmor-$v/bin"
mkdir -p "$dir"
install -m 0755 "$tmp/zizmor" "$dir/zizmor"
rm -rf "$tmp"
echo "$dir" >> "$GITHUB_PATH"
{ echo "version=$v"; echo "path=$dir"; } >> "$GITHUB_OUTPUT"
