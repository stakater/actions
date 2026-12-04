#!/usr/bin/env bash
# Print the sha256 GitHub recorded for a release asset when the upstream uploaded it.
# Usage: hack/update-checksum.sh <owner/repo> <tag> <asset-name>
#   e.g. hack/update-checksum.sh rhysd/actionlint v1.7.12 actionlint_1.7.12_linux_amd64.tar.gz
# Cross-check it against the upstream's own checksums file when it publishes one.
set -euo pipefail
if [ $# -ne 3 ]; then
  sed -n '3,4p' "$0" >&2
  exit 2
fi
repo=$1 tag=$2 asset=$3
digest=$(gh api "repos/${repo}/releases/tags/${tag}" \
  | jq -r --arg a "$asset" '.assets[] | select(.name == $a) | .digest // empty')
case "$digest" in
  sha256:*) echo "${digest#sha256:}" ;;
  *) echo "no sha256 digest for ${asset} in ${repo}@${tag}" >&2; exit 1 ;;
esac
