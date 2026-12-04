#!/usr/bin/env bash
# Installs helm for setup-helm (see README).
# Env: VERSION, RUNNER_OS, RUNNER_ARCH, RUNNER_TEMP, GITHUB_PATH, GITHUB_OUTPUT (set by the runner or the test).
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }
v="v${VERSION#v}"
case "$RUNNER_OS/$RUNNER_ARCH" in
  Linux/X64) arch=amd64 ;;
  Linux/ARM64) arch=arm64 ;;
  *) die "setup-helm: supports linux/amd64 and linux/arm64 only, not $RUNNER_OS/$RUNNER_ARCH" ;;
esac
# sha256 from get.helm.sh/helm-<v>-linux-<arch>.tar.gz.sha256sum
case "$v/$arch" in
  v4.3.2/amd64) sha=d1c0278d46beab79582d7e50f5b3dc206944ba8e577cde618513fd07daa53983 ;;
  v4.3.2/arm64) sha=df31cb61680ef728f82c770e5280dd565617bee6b039d37e85c677288be4bbb0 ;;
  v3.22.1/amd64) sha=896cf63684a42a723d61c980369d6e588330927deb13676ca0d85006dd6da0ea ;;
  v3.22.1/arm64) sha=4c29e286b279d170fa048ddfc3e4e83dcd069ca9c52102766ba672d7149e694d ;;
  v3.20.2/amd64) sha=258e830a9e613c8a7a302d6059b4bb3b9758f2f3e1bb8ea0d707ce10a9a72fea ;;
  v3.20.2/arm64) sha=5ea2d6bc2cda3f8edf985e028809f5a9278f404fb8ab24044de9b7cb9b79a691 ;;
  *) die "no checksum for helm $v linux/$arch; add its checksum to setup-helm/install.sh" ;;
esac
tmp="$(mktemp -d)"
curl -sSfL --retry 3 -o "$tmp/helm.tar.gz" "https://get.helm.sh/helm-$v-linux-$arch.tar.gz"
echo "$sha  $tmp/helm.tar.gz" | sha256sum -c --quiet - || die "sha256 mismatch for helm-$v-linux-$arch.tar.gz (expected $sha)"
tar -xzf "$tmp/helm.tar.gz" -C "$tmp" --strip-components=1 "linux-$arch/helm"
dir="$RUNNER_TEMP/helm-$v/bin"
mkdir -p "$dir"
install -m 0755 "$tmp/helm" "$dir/helm"
rm -rf "$tmp"
echo "$dir" >> "$GITHUB_PATH"
{ echo "version=$v"; echo "path=$dir"; } >> "$GITHUB_OUTPUT"
