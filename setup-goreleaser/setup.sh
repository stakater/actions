#!/usr/bin/env bash
# Install GoReleaser: pinned cosign verifies the signature on checksums.txt, whose entry must equal the
# pinned sha256, then sha256 of the tarball. Trust model: see README.md.
# Env (from action.yml): INPUT_VERSION, GORELEASER_SHA256, COSIGN_VERSION, COSIGN_SHA256.
set -euo pipefail

die() {
  local m="${*//[$'\r\n']/ }"
  echo "::error title=setup-goreleaser::${m//%/%25}"
  exit 1
}
trap 'echo "::error title=setup-goreleaser::unexpected failure at setup-goreleaser/setup.sh line $LINENO"' ERR

# fetch URL FILE: 0 on success, 4 on HTTP 404; dies on any other HTTP or network error.
fetch() {
  local code rc=0
  code=$(curl -sSL --retry 3 --proto '=https' --tlsv1.2 -w '%{http_code}' -o "$2" "$1") || rc=$?
  [[ "$code" == 404 ]] && return 4
  [[ $rc -eq 0 && "$code" == 2* ]] && return 0
  [[ "$code" =~ ^[1-9] ]] && die "download of $1 failed: HTTP $code"
  die "download of $1 failed: network error (curl exit $rc)"
}

# lookup KEY TABLE: the sha256 for KEY in "<key>=<sha256>" lines, or empty.
lookup() { awk -F= -v k="$1" '{ gsub(/[ \t]/, "") } $1 == k { print $2 }' <<<"$2"; }

version="${INPUT_VERSION#v}"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] ||
  die "version must be X.Y.Z (got '${INPUT_VERSION:0:40}'); latest and ranges are not supported"
cosign_version="${COSIGN_VERSION:-}"
cosign_version="v${cosign_version#v}"

case "${RUNNER_OS:-}/${RUNNER_ARCH:-}" in
  Linux/X64) arch=amd64 asset=goreleaser_Linux_x86_64.tar.gz ;;
  Linux/ARM64) arch=arm64 asset=goreleaser_Linux_arm64.tar.gz ;;
  *) die "unsupported runner ${RUNNER_OS:-?}/${RUNNER_ARCH:-?}: only Linux X64 and ARM64" ;;
esac

pinned=$(lookup "$version/$asset" "${GORELEASER_SHA256:-}")
[[ "$pinned" =~ ^[0-9a-f]{64}$ ]] ||
  die "GoReleaser $version ($asset) is not pinned: add its checksum to setup-goreleaser/action.yml"
cosign_sha=$(lookup "$cosign_version/cosign-linux-$arch" "${COSIGN_SHA256:-}")
[[ "$cosign_sha" =~ ^[0-9a-f]{64}$ ]] ||
  die "cosign $cosign_version (linux-$arch) is not pinned: add its checksum to setup-goreleaser/action.yml"

work=$(mktemp -d "$RUNNER_TEMP/setup-goreleaser.XXXXXX")
trap 'rm -rf "$work"' EXIT

fetch "https://github.com/sigstore/cosign/releases/download/$cosign_version/cosign-linux-$arch" "$work/cosign" ||
  die "cosign $cosign_version not found (HTTP 404)"
echo "$cosign_sha  $work/cosign" | sha256sum -c --quiet >/dev/null 2>&1 || die "sha256 mismatch for downloaded cosign $cosign_version"
chmod +x "$work/cosign"

base="https://github.com/goreleaser/goreleaser/releases/download/v$version"
fetch "$base/checksums.txt" "$work/checksums.txt" || die "GoReleaser v$version not found (HTTP 404 for checksums.txt)"
fetch "$base/checksums.txt.sigstore.json" "$work/checksums.txt.sigstore.json" ||
  die "GoReleaser v$version has no checksums.txt.sigstore.json (HTTP 404); only sigstore-bundle releases are supported"
"$work/cosign" verify-blob \
  --bundle "$work/checksums.txt.sigstore.json" \
  --certificate-identity "https://github.com/goreleaser/goreleaser/.github/workflows/release.yml@refs/tags/v$version" \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  "$work/checksums.txt" || die "cosign signature on checksums.txt of GoReleaser v$version did not verify"

sha=$(awk -v f="$asset" '$2 == f { print $1 }' "$work/checksums.txt")
[[ "$sha" == "$pinned" ]] ||
  die "checksum for $asset v$version in the signed checksums.txt (${sha:-none}) does not match the pinned one ($pinned) in setup-goreleaser/action.yml"

fetch "$base/$asset" "$work/$asset" || die "$asset of v$version not found (HTTP 404)"
echo "$sha  $work/$asset" | sha256sum -c --quiet >/dev/null 2>&1 || die "sha256 mismatch for downloaded $asset"

bin="$RUNNER_TEMP/goreleaser-$version/bin"
mkdir -p "$bin"
tar -xzf "$work/$asset" -C "$bin" goreleaser || die "could not extract goreleaser from $asset"
echo "$bin" >>"$GITHUB_PATH"
echo "version=$version" >>"$GITHUB_OUTPUT"
"$bin/goreleaser" --version
