#!/usr/bin/env bash
# Installs kubectl for setup-kubectl (see README): pinned sha256, then the upstream cosign signature.
# Env: VERSION, RUNNER_OS, RUNNER_ARCH, RUNNER_TEMP, GITHUB_PATH, GITHUB_OUTPUT, COSIGN_VERSION (set by the runner or the test).
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }
v="v${VERSION#v}"
case "$RUNNER_OS/$RUNNER_ARCH" in
  Linux/X64) arch=amd64 ;;
  Linux/ARM64) arch=arm64 ;;
  *) die "setup-kubectl: supports linux/amd64 and linux/arm64 only, not $RUNNER_OS/$RUNNER_ARCH" ;;
esac
# sha256 from dl.k8s.io/release/<v>/bin/linux/<arch>/kubectl.sha256
case "$v/$arch" in
  v1.37.3/amd64) sha=9a1b55af2795b25dd288dbef62387db9b5530087ab918d28c6ad067f2e3cb07c ;;
  v1.37.3/arm64) sha=da160b41491cc5c5e575d78bb665810fb900f70fad666d834094b24ec56d304f ;;
  v1.30.0/amd64) sha=7c3807c0f5c1b30110a2ff1e55da1d112a6d0096201f1beb81b269f582b5d1c5 ;;
  v1.30.0/arm64) sha=669af0cf520757298ea60a8b6eb6b719ba443a9c7d35f36d3fb2fd7513e8c7d2 ;;
  *) die "no checksum for kubectl $v linux/$arch; add its checksum to setup-kubectl/install.sh" ;;
esac
tmp="$(mktemp -d)"
base="https://dl.k8s.io/release/$v/bin/linux/$arch"
curl -sSfL --retry 3 -o "$tmp/kubectl" "$base/kubectl"
echo "$sha  $tmp/kubectl" | sha256sum -c --quiet - || die "sha256 mismatch for kubectl $v linux/$arch (expected $sha)"

# cosign, installed by ../setup-cosign/install.sh (its pinned sha256) into a temp dir, not on PATH
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
: > "$tmp/cosign.out"
RUNNER_TEMP="$tmp" GITHUB_PATH=/dev/null GITHUB_OUTPUT="$tmp/cosign.out" VERSION="${COSIGN_VERSION:?COSIGN_VERSION must be set}" \
  bash "$here/../setup-cosign/install.sh" >&2
cosign="$(sed -n "s/^path=//p" "$tmp/cosign.out")/cosign"
curl -sSfL --retry 3 -o "$tmp/kubectl.sig" "$base/kubectl.sig"
curl -sSfL --retry 3 -o "$tmp/kubectl.cert" "$base/kubectl.cert"
"$cosign" verify-blob "$tmp/kubectl" --signature "$tmp/kubectl.sig" --certificate "$tmp/kubectl.cert" \
  --certificate-identity krel-staging@k8s-releng-prod.iam.gserviceaccount.com \
  --certificate-oidc-issuer https://accounts.google.com \
  || die "signature check failed for kubectl $v linux/$arch"
dir="$RUNNER_TEMP/kubectl-$v/bin"
mkdir -p "$dir"
install -m 0755 "$tmp/kubectl" "$dir/kubectl"
rm -rf "$tmp"
echo "$dir" >> "$GITHUB_PATH"
{ echo "version=$v"; echo "path=$dir"; } >> "$GITHUB_OUTPUT"
