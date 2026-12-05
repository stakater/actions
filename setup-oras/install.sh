#!/usr/bin/env bash
# Installs oras for setup-oras (see README): PGP signature on the checksums file (pinned key per version), our pinned sha256 listed in it, then the tarball against that sha256.
# Env: VERSION, RUNNER_OS, RUNNER_ARCH, RUNNER_TEMP, GITHUB_PATH, GITHUB_OUTPUT (set by the runner or the test).
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }
v="v${VERSION#v}"
case "$RUNNER_OS/$RUNNER_ARCH" in
  Linux/X64) arch=amd64 ;;
  Linux/ARM64) arch=arm64 ;;
  *) die "setup-oras: supports linux/amd64 and linux/arm64 only, not $RUNNER_OS/$RUNNER_ARCH" ;;
esac
# sha256 from the release's oras_<v>_checksums.txt (its signature is verified below);
# key: fingerprint of the key that signed that file, from oras-project/oras KEYS (exported to keys.asc)
release_key=C6FC42F0DE84A345FAADB742F44418110791EF37 # "ORAS Project Release Signing"
case "$v/$arch" in
  v1.4.0/amd64) sha=d8e1dce2fd8ce996f1d901845b688eb0cf505a6082897606f053825bb47935d1 key=$release_key ;;
  v1.4.0/arm64) sha=0791fc200831563e498638d30e8ee8aac20ad1da2610760120fe3f770e12a8a4 key=$release_key ;;
  v1.3.1/amd64) sha=d52c4af76ce6a3ceb8579e51fb751a43ac051cca67f965f973a0b0e897a2bb86 key=2DA461D13B0C27845EDFA77FE462A3894CBAAA47 ;;
  v1.3.1/arm64) sha=79946ad57d732836f9242f903f476b6fa484c451d659f121bce54d931ab2a044 key=2DA461D13B0C27845EDFA77FE462A3894CBAAA47 ;;
  *) die "no checksum for oras $v linux/$arch; add its checksum to setup-oras/install.sh" ;;
esac
tmp="$(mktemp -d)"
base="https://github.com/oras-project/oras/releases/download/$v"
tarball="oras_${v#v}_linux_$arch.tar.gz"
sums="oras_${v#v}_checksums.txt"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

curl -sSfL --retry 3 -o "$tmp/$sums" "$base/$sums"
curl -sSfL --retry 3 -o "$tmp/$sums.asc" "$base/$sums.asc"
GNUPGHOME="$tmp/gnupg" && export GNUPGHOME && mkdir -m 0700 "$GNUPGHOME"
gpg --batch --quiet --dearmor -o "$tmp/keyring.gpg" < "$here/keys.asc"
gpgv --status-fd 3 --keyring "$tmp/keyring.gpg" "$tmp/$sums.asc" "$tmp/$sums" 3> "$tmp/gpg.status" >&2 \
  || die "signature check failed for $sums"
signer="$(awk '$2 == "VALIDSIG" { print $NF }' "$tmp/gpg.status")"
[ "$signer" = "$key" ] || die "$sums is signed by key '$signer', not the pinned key $key"
grep -qxF "$sha  $tarball" "$tmp/$sums" || die "signed $sums does not list $sha for $tarball"

curl -sSfL --retry 3 -o "$tmp/$tarball" "$base/$tarball"
echo "$sha  $tmp/$tarball" | sha256sum -c --quiet - || die "sha256 mismatch for $tarball (expected $sha)"
tar -xzf "$tmp/$tarball" -C "$tmp" oras
dir="$RUNNER_TEMP/oras-$v/bin"
mkdir -p "$dir"
install -m 0755 "$tmp/oras" "$dir/oras"
rm -rf "$tmp"
echo "$dir" >> "$GITHUB_PATH"
{ echo "version=$v"; echo "path=$dir"; } >> "$GITHUB_OUTPUT"
