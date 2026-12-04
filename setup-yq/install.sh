#!/usr/bin/env bash
# Installs yq for setup-yq (see README): cosign signature on the checksums file, our pinned sha256 in its SHA-256 column, then the binary against that sha256.
# Env: VERSION, RUNNER_OS, RUNNER_ARCH, RUNNER_TEMP, GITHUB_PATH, GITHUB_OUTPUT, COSIGN_VERSION (set by the runner or the test).
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }
v="v${VERSION#v}"
case "$RUNNER_OS/$RUNNER_ARCH" in
  Linux/X64) arch=amd64 ;;
  Linux/ARM64) arch=arm64 ;;
  *) die "setup-yq: supports linux/amd64 and linux/arm64 only, not $RUNNER_OS/$RUNNER_ARCH" ;;
esac
# sha256 = SHA-256 column of the release's checksums file (column from checksums_hashes_order; see README)
case "$v/$arch" in
  v4.54.3/amd64) sha=129534601871538efe0ba4c5e62a34fb1d5f469bcb975c4fddeb467d82974973 ;;
  v4.54.3/arm64) sha=89f69310b61b68d1245065a1241d1fc843f7a36cd6103ffd77ad987613bd1b67 ;;
  *) die "no checksum for yq $v linux/$arch; add its checksum to setup-yq/install.sh" ;;
esac
tmp="$(mktemp -d)"
base="https://github.com/mikefarah/yq/releases/download/$v"
asset="yq_linux_$arch"

# cosign, installed by ../setup-cosign/install.sh (its pinned sha256) into a temp dir, not on PATH
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
: > "$tmp/cosign.out"
RUNNER_TEMP="$tmp" GITHUB_PATH=/dev/null GITHUB_OUTPUT="$tmp/cosign.out" VERSION="${COSIGN_VERSION:?COSIGN_VERSION must be set}" \
  bash "$here/../setup-cosign/install.sh" >&2
cosign="$(sed -n "s/^path=//p" "$tmp/cosign.out")/cosign"
for f in checksums checksums.bundle checksums_hashes_order; do
  curl -sSfL --retry 3 -o "$tmp/$f" "$base/$f"
done
"$cosign" verify-blob "$tmp/checksums" --bundle "$tmp/checksums.bundle" \
  --certificate-identity "https://github.com/mikefarah/yq/.github/workflows/release.yml@refs/tags/$v" \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  || die "signature check failed for yq checksums $v"
# checksums_hashes_order is not signed: a wrong column just fails the match below
n="$(grep -nx 'SHA-256' "$tmp/checksums_hashes_order" | cut -d: -f1)"
[ -n "$n" ] || die "SHA-256 not found in yq checksums_hashes_order $v"
listed="$(awk -v c=$((n + 1)) -v a="$asset" '$1 == a { print $c }' "$tmp/checksums")"
[ "$listed" = "$sha" ] || die "signed yq checksums does not list $sha for $asset (lists '$listed')"

curl -sSfL --retry 3 -o "$tmp/yq" "$base/$asset"
echo "$sha  $tmp/yq" | sha256sum -c --quiet - || die "sha256 mismatch for $asset $v (expected $sha)"
dir="$RUNNER_TEMP/yq-$v/bin"
mkdir -p "$dir"
install -m 0755 "$tmp/yq" "$dir/yq"
rm -rf "$tmp"
echo "$dir" >> "$GITHUB_PATH"
{ echo "version=$v"; echo "path=$dir"; } >> "$GITHUB_OUTPUT"
