#!/usr/bin/env bash
# Installs the Crossplane CLI for setup-crossplane (see README): pinned sha256 (upstream publishes a .sha256 beside each binary, no signature).
# Env: VERSION, RUNNER_OS, RUNNER_ARCH, RUNNER_TEMP, GITHUB_PATH, GITHUB_OUTPUT (set by the runner or the test).
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }
v="v${VERSION#v}"
case "$RUNNER_OS/$RUNNER_ARCH" in
  Linux/X64) arch=amd64 ;;
  Linux/ARM64) arch=arm64 ;;
  *) die "setup-crossplane: supports linux/amd64 and linux/arm64 only, not $RUNNER_OS/$RUNNER_ARCH" ;;
esac
# sha256 from the <binary>.sha256 file published beside each binary (README); host and binary name per version below
case "$v/$arch" in
  v2.5.1/amd64) sha=00e56a7a40750d8e6d54c9d9d50bf44a22042f9fb2c27435bebabfbe566d9edb ;;
  v2.5.1/arm64) sha=928f079f121613b04c42c507823e170c2f80446fea58e8be03747cd8ad14c45d ;;
  v2.1.4/amd64) sha=6bd5e1bf25a097822469082debe07d8f8a840d15af1ade88e34bd60128769e80 ;;
  v2.1.4/arm64) sha=c8823593da7743e3d50652f6f7add31019b719b1b3e57d76a96a13a2ce15ed48 ;;
  *) die "no checksum for crossplane $v linux/$arch; add its checksum to setup-crossplane/install.sh" ;;
esac
# From v2.3.0 the CLI is released from crossplane/cli to cli.crossplane.io as `crossplane`; earlier
# versions came from crossplane/crossplane to releases.crossplane.io as `crank`. The upstream
# install.sh makes the same choice. Either way the binary is installed as `crossplane`.
major="${v#v}" major="${major%%.*}"
minor="${v#v*.}" minor="${minor%%.*}"
if [ "$major" -lt 2 ] || { [ "$major" -eq 2 ] && [ "$minor" -lt 3 ]; }; then
  host=releases.crossplane.io bin=crank
else
  host=cli.crossplane.io bin=crossplane
fi
tmp="$(mktemp -d)"
curl -sSfL --retry 3 -o "$tmp/$bin" "https://$host/stable/$v/bin/linux_$arch/$bin"
echo "$sha  $tmp/$bin" | sha256sum -c --quiet - || die "sha256 mismatch for $bin linux_$arch $v (expected $sha)"
dir="$RUNNER_TEMP/crossplane-$v/bin"
mkdir -p "$dir"
install -m 0755 "$tmp/$bin" "$dir/crossplane"
rm -rf "$tmp"
echo "$dir" >> "$GITHUB_PATH"
{ echo "version=$v"; echo "path=$dir"; } >> "$GITHUB_OUTPUT"
