#!/usr/bin/env bash
# Installs the helm-unittest plugin into the helm on PATH, for setup-helm-unittest (see README).
# Env: VERSION, RUNNER_OS, RUNNER_ARCH, RUNNER_TEMP, GITHUB_PATH, GITHUB_OUTPUT (set by the runner or the test).
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }
v="v${VERSION#v}"
case "$RUNNER_OS/$RUNNER_ARCH" in
  Linux/X64) arch=amd64 ;;
  Linux/ARM64) arch=arm64 ;;
  *) die "setup-helm-unittest: supports linux/amd64 and linux/arm64 only, not $RUNNER_OS/$RUNNER_ARCH" ;;
esac
command -v helm >/dev/null || die "helm is not on PATH; run setup-helm first"
# sha256 from the release's helm-unittest-checksum.sha
case "$v/$arch" in
  v1.3.0/amd64) sha=086174ce86e866266a70d1144764a8eac7dc04b9825141df09df0900773b040a ;;
  v1.3.0/arm64) sha=166bb056a03bd3d06bd7621157c01a3d386b17461a0a0f776311fe2670346e52 ;;
  *) die "no checksum for helm-unittest $v linux/$arch; add its checksum to setup-helm-unittest/install.sh" ;;
esac
tmp="$(mktemp -d)"
asset="helm-unittest-linux-$arch-${v#v}.tgz"
curl -sSfL --retry 3 -o "$tmp/$asset" "https://github.com/helm-unittest/helm-unittest/releases/download/$v/$asset"
echo "$sha  $tmp/$asset" | sha256sum -c --quiet - || die "sha256 mismatch for $asset (expected $sha)"
# Unpack straight into helm's plugin dir: `helm plugin install` would run the plugin's
# install hook, which downloads the binary again without our checksum.
plugins="$(helm env HELM_PLUGINS)"
dir="${plugins%%:*}/unittest" # HELM_PLUGINS may be a colon-separated list; helm installs into the first
rm -rf "$dir"
mkdir -p "$dir"
tar -xzf "$tmp/$asset" -C "$dir"
rm -rf "$tmp"
{ echo "version=$v"; echo "path=$dir"; } >> "$GITHUB_OUTPUT"
