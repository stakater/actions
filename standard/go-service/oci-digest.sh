#!/usr/bin/env bash
# Prints the digest of the single top-level manifest of an OCI image archive (.tar) or
# layout directory (go-service release, ST.1b). verify reports it; publish recomputes it
# and pushes exactly that digest (threat model P1).
set -euo pipefail

die() { echo "::error::$*" >&2; exit 1; }

p="${1:-}"
[[ -n "$p" ]] || die "usage: oci-digest.sh <archive.tar|layout-dir>"
if [[ -d "$p" ]]; then
  [[ -f "$p/index.json" ]] || die "no index.json in $p"
  index="$(cat "$p/index.json")"
elif [[ -f "$p" ]]; then
  index="$(tar -xOf "$p" index.json 2>/dev/null)" || die "no index.json in $p"
else
  die "no such archive or layout: $p"
fi

n="$(jq -er '(.manifests // []) | length' <<<"$index" 2>/dev/null)" || die "index.json is not valid JSON in $p"
[[ "$n" == 1 ]] || die "expected exactly one top-level manifest, found $n in $p"
digest="$(jq -r '.manifests[0].digest' <<<"$index")"
[[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]] || die "top-level manifest in $p is not a sha256 digest: $digest"
echo "$digest"
