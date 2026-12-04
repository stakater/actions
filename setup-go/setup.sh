#!/usr/bin/env bash
# Install a Go toolchain from go.dev, verified by sha256. Trust model: see README.md.
set -euo pipefail

# Pinned sha256 for the versions Stakater uses today. Values from https://go.dev/dl/?mode=json&include=all,
# cross-checked against https://dl.google.com/go/<file>.sha256 on 2026-12-04. A listed file must also match go.dev.
declare -A PINNED=(
  [go1.26.11.linux-amd64.tar.gz]=9849f4e04ee35303714e34fbc3ac8ab44ea3e448a95aa182f91e3b9b79c710ec
  [go1.26.11.linux-arm64.tar.gz]=6c2f29b458b5add0835f18b776f69c8881a6d88428f1484a6da55755e620757e
  [go1.26.10.linux-amd64.tar.gz]=ccfe7ae822d2c2f41f4fe7c956199967a4dac22d0ee0d2b2bfdb440aab3b20c5
  [go1.26.10.linux-arm64.tar.gz]=3f4227ce7b206a513e794f1393adb473a07b46e94d18bd15d1c684bbb7319797
  [go1.25.14.linux-amd64.tar.gz]=a21ae5633a269bcd7e90cf767e48225633795e99d831742cbf3397064fee7712
  [go1.25.14.linux-arm64.tar.gz]=9bf234ea70ffec9347fdf6b22ce4add51717d3386a38a441e8c8743fceb5eaee
)

die() {
  echo "::error title=setup-go::$*"
  exit 1
}

version="${INPUT_GO_VERSION:-}"
if [[ -z "$version" ]]; then
  file="${INPUT_GO_VERSION_FILE:-}"
  [[ -n "$file" ]] || die "set go-version or go-version-file"
  [[ -f "$file" ]] || die "go-version-file not found: $file"
  version=$(tr -d '\r' <"$file" | awk '$1 == "toolchain" && $2 != "default" { print $2; exit }')
  [[ -n "$version" ]] || version=$(tr -d '\r' <"$file" | awk '$1 == "go" { print $2; exit }')
  [[ -n "$version" ]] || die "no toolchain or go directive in $file"
fi
version="${version#go}"
[[ "$version" =~ ^[0-9]+\.[0-9]+(\.[0-9]+|(rc|beta)[0-9]+)?$ ]] || die "invalid Go version: $version"

case "${RUNNER_OS:-}/${RUNNER_ARCH:-}" in
  Linux/X64) platform=linux-amd64 ;;
  Linux/ARM64) platform=linux-arm64 ;;
  *) die "unsupported runner ${RUNNER_OS:-?}/${RUNNER_ARCH:-?}: only Linux X64 and ARM64" ;;
esac

work=$(mktemp -d "$RUNNER_TEMP/setup-go.XXXXXX")
trap 'rm -rf "$work"' EXIT
curl -sSfL --retry 3 --proto '=https' --tlsv1.2 -o "$work/dl.json" 'https://go.dev/dl/?mode=json&include=all'

# A bare minor (go 1.26 in go.mod, or go-version 1.26) means the latest stable patch of it.
if [[ "$version" =~ ^[0-9]+\.[0-9]+$ ]]; then
  latest=$(jq -r --arg p "go$version." \
    '[.[] | select(.stable and (.version | startswith($p)))] | max_by(.version | ltrimstr($p) | tonumber) | .version // empty' \
    "$work/dl.json")
  [[ -n "$latest" ]] || die "no stable Go $version.x release on go.dev"
  version="${latest#go}"
fi

filename="go$version.$platform.tar.gz"
sha=$(jq -r --arg f "$filename" '[.[].files[] | select(.filename == $f) | .sha256][0] // empty' "$work/dl.json")
[[ -n "$sha" ]] || die "Go $version ($filename) is not a release listed on go.dev"
if [[ -n "${PINNED[$filename]:-}" && "${PINNED[$filename]}" != "$sha" ]]; then
  die "checksum for $filename from go.dev ($sha) does not match the pinned one (${PINNED[$filename]}) in setup-go/setup.sh"
fi

echo "Downloading $filename (sha256 $sha)"
curl -sSfL --retry 3 --proto '=https' --tlsv1.2 -o "$work/$filename" "https://go.dev/dl/$filename"
echo "$sha  $work/$filename" | sha256sum -c --quiet || die "sha256 mismatch for downloaded $filename"

dest="$RUNNER_TEMP/go-$version"
rm -rf "$dest"
mkdir -p "$dest"
tar -xzf "$work/$filename" -C "$dest"
goroot="$dest/go"

# GITHUB_PATH prepends, so GOROOT/bin (added last) wins over any preinstalled Go.
"$goroot/bin/go" env GOPATH | sed 's|$|/bin|' >>"$GITHUB_PATH"
echo "$goroot/bin" >>"$GITHUB_PATH"
{
  echo "GOROOT=$goroot"
  echo "GOTOOLCHAIN=local"
} >>"$GITHUB_ENV"
echo "go-version=$version" >>"$GITHUB_OUTPUT"
GOTOOLCHAIN=local "$goroot/bin/go" version
