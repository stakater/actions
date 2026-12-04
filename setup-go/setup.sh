#!/usr/bin/env bash
# Install a Go toolchain from go.dev, verified by sha256. Trust model: see README.md.
# Env: INPUT_GO_VERSION, INPUT_GO_VERSION_FILE, GO_SHA256 ("<file>=<sha256>" lines, from action.yml).
set -euo pipefail
# No go command run here may switch to (download) another toolchain, whatever go.mod is in $PWD.
export GOTOOLCHAIN=local

die() {
  local m="${*//[$'\r\n']/ }"
  echo "::error title=setup-go::${m//%/%25}"
  exit 1
}
trap 'echo "::error title=setup-go::unexpected failure at setup-go/setup.sh line $LINENO"' ERR

# fetch URL FILE: 0 on success, 4 on HTTP 404; dies on any other HTTP or network error.
fetch() {
  local code rc=0
  code=$(curl -sSL --retry 3 --proto '=https' --tlsv1.2 -w '%{http_code}' -o "$2" "$1") || rc=$?
  [[ "$code" == 404 ]] && return 4
  [[ $rc -eq 0 && "$code" == 2* ]] && return 0
  [[ "$code" =~ ^[1-9] ]] && die "download of $1 failed: HTTP $code"
  die "download of $1 failed: network error (curl exit $rc)"
}

directive() { awk -v d="$1" '{ sub(/\r$/, "") } $1 == d { print $2; exit }' "$2"; }

version="${INPUT_GO_VERSION:-}"
if [[ -z "$version" ]]; then
  file="${INPUT_GO_VERSION_FILE:-}"
  [[ -n "$file" ]] || die "set go-version or go-version-file"
  [[ -f "$file" ]] || die "go-version-file not found: $file"
  go_line=$(directive go "$file")
  toolchain=$(directive toolchain "$file")
  [[ "$toolchain" == default ]] && toolchain=""
  toolchain="${toolchain#go}"
  [[ -n "$go_line$toolchain" ]] || die "no toolchain or go directive in $file"
  # Like Go: the toolchain directive only counts when it is newer than the go directive.
  mapfile -t sorted < <(printf '%s\n' "$go_line" "$toolchain" | sort -V)
  version="${sorted[-1]}"
fi
version="${version#go}"
[[ "$version" =~ ^[0-9]+\.[0-9]+(\.[0-9]+|(rc|beta)[0-9]+)?$ ]] ||
  die "invalid Go version '${version:0:40}': use 1.26.11 or 1.26 (ranges such as ~1.26, ^1.26, 1.x are not supported)"
[[ "$version" =~ (rc|beta) ]] && echo "::warning title=setup-go::installing Go prerelease $version"

case "${RUNNER_OS:-}/${RUNNER_ARCH:-}" in
  Linux/X64) platform=linux-amd64 ;;
  Linux/ARM64) platform=linux-arm64 ;;
  *) die "unsupported runner ${RUNNER_OS:-?}/${RUNNER_ARCH:-?}: only Linux X64 and ARM64" ;;
esac

work=$(mktemp -d "$RUNNER_TEMP/setup-go.XXXXXX")
trap 'rm -rf "$work"' EXIT
fetch 'https://go.dev/dl/?mode=json&include=all' "$work/dl.json" || die "go.dev download list not found (HTTP 404)"

# A bare minor (go 1.26 in go.mod, or go-version 1.26) means the latest stable patch of it.
if [[ "$version" =~ ^[0-9]+\.[0-9]+$ ]]; then
  latest=$(jq -r --arg p "go$version." \
    '[.[] | select(.stable and (.version | startswith($p)))] | max_by(.version | ltrimstr($p) | tonumber) | .version // empty' \
    "$work/dl.json") || die "could not parse the go.dev download list"
  [[ -n "$latest" ]] || die "no stable Go $version.x release on go.dev"
  version="${latest#go}"
fi

filename="go$version.$platform.tar.gz"
sha=$(jq -r --arg f "$filename" '[.[].files[] | select(.filename == $f) | .sha256][0] // empty' "$work/dl.json") ||
  die "could not parse the go.dev download list"
[[ "$sha" =~ ^[0-9a-f]{64}$ ]] || die "Go $version ($filename) is not a Go release listed on go.dev"
pinned=$(awk -F= -v f="$filename" '{ gsub(/[ \t]/, "") } $1 == f { print $2 }' <<<"${GO_SHA256:-}")
if [[ -n "$pinned" && "$pinned" != "$sha" ]]; then
  die "checksum for $filename from go.dev ($sha) does not match the pinned one ($pinned) in setup-go/action.yml"
fi

echo "Downloading $filename (sha256 $sha${pinned:+, pinned})"
fetch "https://go.dev/dl/$filename" "$work/$filename" || die "$filename not found on go.dev (HTTP 404)"
echo "$sha  $work/$filename" | sha256sum -c --quiet >/dev/null 2>&1 || die "sha256 mismatch for downloaded $filename"

dest="$RUNNER_TEMP/go-$version"
rm -rf "$dest"
mkdir -p "$dest"
tar -xzf "$work/$filename" -C "$dest" || die "could not extract $filename"
goroot="$dest/go"
gopath=$("$goroot/bin/go" env GOPATH) || die "go env GOPATH failed"

# GITHUB_PATH prepends, so GOROOT/bin (added last) wins over any preinstalled Go.
echo "$gopath/bin" >>"$GITHUB_PATH"
echo "$goroot/bin" >>"$GITHUB_PATH"
{
  echo "GOROOT=$goroot"
  echo "GOTOOLCHAIN=local"
} >>"$GITHUB_ENV"
echo "go-version=$version" >>"$GITHUB_OUTPUT"
"$goroot/bin/go" version
