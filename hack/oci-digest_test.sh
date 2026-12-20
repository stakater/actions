#!/usr/bin/env bash
# Unit test for standard/go-service/oci-digest.sh (ST.1b): the digest that verify reports
# and publish re-checks (threat model P1) is the archive's single top-level manifest.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
script="$root/standard/go-service/oci-digest.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fail=0
d1="sha256:$(printf 'a%.0s' {1..64})"
d2="sha256:$(printf 'b%.0s' {1..64})"

# layout <dir> <index.json content>: a minimal OCI layout, and <dir>.tar of it.
layout() {
  mkdir -p "$1/blobs/sha256"
  printf '{"imageLayoutVersion":"1.0.0"}' >"$1/oci-layout"
  printf '%s' "$2" >"$1/index.json"
  tar -cf "$1.tar" -C "$1" oci-layout index.json blobs
}
idx() { printf '{"schemaVersion":2,"manifests":[%s]}' "$1"; }
m() { printf '{"mediaType":"application/vnd.oci.image.index.v1+json","digest":"%s","size":1}' "$1"; }

accept() { # path want
  local got
  if ! got="$(bash "$script" "$1" 2>"$tmp/err")"; then echo "FAIL: $1 rejected: $(cat "$tmp/err")"; fail=1; return; fi
  [[ "$got" == "$2" ]] || { echo "FAIL: $1: got '$got', want '$2'"; fail=1; }
}
reject() { # path reason
  if bash "$script" "$1" >/dev/null 2>"$tmp/err"; then echo "FAIL: $1 accepted"; fail=1; return; fi
  grep -qF "$2" "$tmp/err" || { echo "FAIL: $1 rejected for the wrong reason, want '$2': $(cat "$tmp/err")"; fail=1; }
}

layout "$tmp/good" "$(idx "$(m "$d1")")"
accept "$tmp/good" "$d1"
accept "$tmp/good.tar" "$d1"

layout "$tmp/two" "$(idx "$(m "$d1"),$(m "$d2")")"
reject "$tmp/two.tar" "exactly one top-level manifest, found 2"
layout "$tmp/none" "$(idx "")"
reject "$tmp/none.tar" "exactly one top-level manifest, found 0"
layout "$tmp/bad" "$(idx "$(m "sha256:XYZ")")"
reject "$tmp/bad.tar" "not a sha256 digest"
layout "$tmp/notjson" "not json"
reject "$tmp/notjson.tar" "index.json is not valid JSON"
mkdir -p "$tmp/empty"
tar -cf "$tmp/empty.tar" -C "$tmp/empty" .
reject "$tmp/empty.tar" "no index.json"
reject "$tmp/missing.tar" "no such archive or layout"

[[ "$fail" == 0 ]] && echo "ok: oci-digest.sh reports the single top-level manifest digest, rejects the rest for the stated reason"
exit "$fail"
