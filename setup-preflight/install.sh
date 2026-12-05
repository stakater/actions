#!/usr/bin/env bash
# Installs preflight for setup-preflight (see README): pinned sha256 (upstream publishes no checksums file or binary signature).
# Env: VERSION, RUNNER_OS, RUNNER_ARCH, RUNNER_TEMP, GITHUB_PATH, GITHUB_OUTPUT (set by the runner or the test).
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }
v="${VERSION#v}" # upstream tags have no leading v; callers often pass one
case "$RUNNER_OS/$RUNNER_ARCH" in
  Linux/X64) arch=amd64 ;;
  Linux/ARM64) arch=arm64 ;;
  *) die "setup-preflight: supports linux/amd64 and linux/arm64 only, not $RUNNER_OS/$RUNNER_ARCH" ;;
esac
# sha256: the binary inside the cosign-signed quay.io/opdev/preflight:<v> image the release asset
# is extracted from, equal to GitHub's recorded asset digest where one exists (README)
case "$v/$arch" in
  1.23.0/amd64) sha=f90880b27b586529acab8b950b65bd2793557e4a679672cfc2376b9aeaeee138 ;;
  1.23.0/arm64) sha=f6af4e62e46e34e121128a6d98705e7cf7575dd10083eb828dc6ad518754e0b3 ;;
  1.21.0/amd64) sha=5e653135503c72f8702bbe31d7643197d12937c68086879133dd6b9650a9a449 ;;
  1.21.0/arm64) sha=05a687697a57b746e36cecfea9585b38863449f8853861d9269649eb9cb046c5 ;;
  1.19.1/amd64) sha=e8d80effa42b802a88ce90002fb74449a672fd53b9a0addc8c32caa0f6937d58 ;;
  1.19.1/arm64) sha=027ecfa68e87831ed5a25720730134d38b584e23d6ad43727c1d44164cac65e7 ;;
  1.19.0/amd64) sha=1d7a845c4528f9476c8ef9a551b4da5c06d62de558e56a37054c6fa737d583e5 ;;
  1.19.0/arm64) sha=09e59f31c1d13e30381260ddf64d9f46120131e490e94bd0e7a958ba1af0d6cb ;;
  1.11.1/amd64) sha=ec4abfa6afd8952027cf15a4b05b80317edb18572184c33018769d6f39443af5 ;;
  1.11.1/arm64) sha=07e10e30b824ee14b57925315fbe0fa6df90e84a1c3df1fd15546cc14382b135 ;;
  *) die "no checksum for preflight $v linux/$arch; add its checksum to setup-preflight/install.sh" ;;
esac
tmp="$(mktemp -d)"
bin="preflight-linux-$arch"
curl -sSfL --retry 3 -o "$tmp/$bin" "https://github.com/redhat-openshift-ecosystem/openshift-preflight/releases/download/$v/$bin"
echo "$sha  $tmp/$bin" | sha256sum -c --quiet - || die "sha256 mismatch for $bin $v (expected $sha)"
dir="$RUNNER_TEMP/preflight-$v/bin"
mkdir -p "$dir"
install -m 0755 "$tmp/$bin" "$dir/preflight"
rm -rf "$tmp"
echo "$dir" >> "$GITHUB_PATH"
{ echo "version=$v"; echo "path=$dir"; } >> "$GITHUB_OUTPUT"
