#!/usr/bin/env bash
# Installs operator-sdk for setup-operator-sdk (see README): PGP signature on checksums.txt (pinned release key), our pinned sha256 listed in it, then the binary against that sha256.
# Env: VERSION, RUNNER_OS, RUNNER_ARCH, RUNNER_TEMP, GITHUB_PATH, GITHUB_OUTPUT (set by the runner or the test).
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }
v="v${VERSION#v}"
case "$RUNNER_OS/$RUNNER_ARCH" in
  Linux/X64) arch=amd64 ;;
  Linux/ARM64) arch=arm64 ;;
  *) die "setup-operator-sdk: supports linux/amd64 and linux/arm64 only, not $RUNNER_OS/$RUNNER_ARCH" ;;
esac
# sha256 from the release's checksums.txt (its signature is verified below)
case "$v/$arch" in
  v1.42.3/amd64) sha=887a3bb0d63ccc4ca47a522d0c8ffac56d9d5246f6a2bd886b4ed23eb2e2672f ;;
  v1.42.3/arm64) sha=6db93cd821b429f0bb514cea4bbb5553827d273fc8aa211f13e14798599d31cd ;;
  v1.41.0/amd64) sha=b31de0ee36c2bb241bf1d4b89ad15a474c7f2783c39a35834cd2d0911b0c01c8 ;;
  v1.41.0/arm64) sha=86a6c0ce621a0070873a42ae1e1377325f0f7212df4bf1036497a3f91a1a2444 ;;
  v1.26.0/amd64) sha=bdbdcb2843c7bcaa0da2bf99a9a6949711aaa9d0ac1a2085b19077d2eca157a1 ;;
  v1.26.0/arm64) sha=c5e87c3a79ed8a5959762ceb016c0d93ea4c55f1703baa245c20b0a68a20a0f7 ;;
  *) die "no checksum for operator-sdk $v linux/$arch; add its checksum to setup-operator-sdk/install.sh" ;;
esac
# primary key of "Operator SDK (release) <cncf-operator-sdk@cncf.io>" (exported to keys.asc); it signs with a subkey
key=3B2F1481D146238080B346BB052996E2A20B5C7E
tmp="$(mktemp -d)"
base="https://github.com/operator-framework/operator-sdk/releases/download/$v"
bin="operator-sdk_linux_$arch"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

curl -sSfL --retry 3 -o "$tmp/checksums.txt" "$base/checksums.txt"
curl -sSfL --retry 3 -o "$tmp/checksums.txt.asc" "$base/checksums.txt.asc"
GNUPGHOME="$tmp/gnupg" && export GNUPGHOME && mkdir -m 0700 "$GNUPGHOME"
gpg --batch --quiet --dearmor -o "$tmp/keyring.gpg" < "$here/keys.asc"
gpgv --status-fd 3 --keyring "$tmp/keyring.gpg" "$tmp/checksums.txt.asc" "$tmp/checksums.txt" 3> "$tmp/gpg.status" >&2 \
  || die "signature check failed for checksums.txt of operator-sdk $v"
# VALIDSIG's last field is the primary key's fingerprint
signer="$(awk '$2 == "VALIDSIG" { print $NF }' "$tmp/gpg.status")"
[ "$signer" = "$key" ] || die "checksums.txt is signed by key '$signer', not the pinned key $key"
grep -qxF "$sha  $bin" "$tmp/checksums.txt" || die "signed checksums.txt does not list $sha for $bin"

curl -sSfL --retry 3 -o "$tmp/$bin" "$base/$bin"
echo "$sha  $tmp/$bin" | sha256sum -c --quiet - || die "sha256 mismatch for $bin $v (expected $sha)"
dir="$RUNNER_TEMP/operator-sdk-$v/bin"
mkdir -p "$dir"
install -m 0755 "$tmp/$bin" "$dir/operator-sdk"
rm -rf "$tmp"
echo "$dir" >> "$GITHUB_PATH"
{ echo "version=$v"; echo "path=$dir"; } >> "$GITHUB_OUTPUT"
