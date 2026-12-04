#!/usr/bin/env bash
# Runs ghcr-cleanup.sh against the gh/curl stubs in this directory: what gets deleted, what is
# kept, and that every rejected input fails with its reason and deletes nothing.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
export PATH="${here}:${PATH}" GH_TOKEN=test-token DELETED_LOG
DELETED_LOG="$(mktemp)"
out="$(mktemp)"
run() { # OWNER PACKAGE DRY_RUN DELETE_TAGS
  : > "$DELETED_LOG"
  OWNER="$1" PACKAGE="$2" DRY_RUN="$3" DELETE_TAGS="$4" "${here}/../ghcr-cleanup.sh" > "$out" 2>&1
}
deleted() { tr '\n' ' ' < "$DELETED_LOG"; }
ok() { # name expected-deleted -- run args
  local name="$1" want="$2"; shift 2
  run "$@" || { echo "FAIL ${name}: exit $?"; cat "$out"; exit 1; }
  [[ "$(deleted)" == "$want" ]] || { echo "FAIL ${name}: deleted '$(deleted)', want '${want}'"; cat "$out"; exit 1; }
  echo "ok   ${name}"; sed 's/^/     /' "$out"
}
fails() { # name reason -- run args
  local name="$1" reason="$2"; shift 2
  if run "$@"; then echo "FAIL ${name}: succeeded"; cat "$out"; exit 1; fi
  grep -qF -- "$reason" "$out" || { echo "FAIL ${name}: no '${reason}' in:"; cat "$out"; exit 1; }
  [[ -z "$(deleted)" ]] || { echo "FAIL ${name}: deleted $(deleted)"; exit 1; }
  echo "ok   ${name}: ${reason}"
}
I1=1111111111111111111111111111111111111111111111111111111111111111

# Multi-arch v1.0.0: index 101 + child 102 + its cosign .sig 104. Child 103 is shared with
# v1.1.0 and kept; 105 (.att of 102) carries another tag and is kept. Fixtures span 2 pages.
ok "full reference, multi-arch, leaves first" "104 102 101 " "" "" false "ghcr.io/acme/app:v1.0.0"
test "$(grep -c "keeping sha256:bbbb.*also referenced by ghcr.io/acme/app:v1.1.0" "$out")" = 1
grep -q "keeping sha256-aaaa.*\.att: its version carries other tags" "$out"
ok "dry run deletes nothing" "" acme app true "v1.0.0"
grep -q "Dry run: would delete ghcr.io/acme/app version 104:   cosign sha256-${I1}.sig" "$out"
ok "bare tags, missing tag warns" "201 " acme app false $'  v1.0.0-ubi \n does-not-exist'
grep -q "::warning::ghcr.io/acme/app:does-not-exist not found" "$out"
ok "all tags of a version together" "301 " acme app false "v2.0.0,latest"
ok "matching owner/package inputs with references" "201 " ACME app false "ghcr.io/acme/app:v1.0.0-ubi"

# Two deleted indexes sharing child 103: each id is planned, and deleted, once.
ok "two deleted indexes share a child" "104 107 103 102 106 101 " acme app false "v1.0.0,v1.1.0"
# A failed DELETE stops the run and lists what is left (leaves went first, nothing orphaned).
: > "$DELETED_LOG"
if GH_FAIL_DELETE=102 OWNER=acme PACKAGE=app DRY_RUN=false DELETE_TAGS=v1.0.0 "${here}/../ghcr-cleanup.sh" > "$out" 2>&1; then
  echo "FAIL failed delete: succeeded"; cat "$out"; exit 1
fi
[[ "$(deleted)" == "104 " ]] || { echo "FAIL failed delete: deleted '$(deleted)'"; cat "$out"; exit 1; }
grep -q "deleting ghcr.io/acme/app version 102 failed; not deleted (re-run to finish)" "$out"
grep -qxE "  102:   child sha256:a{64}" "$out" && grep -qxE "  101: v1\.0\.0 \(sha256:1{64}\)" "$out"
echo "ok   failed delete lists the remaining plan"
# A failed manifest read of a kept index aborts before any deletion.
CURL_FAIL_DIGEST="sha256:2222222222222222222222222222222222222222222222222222222222222222" \
  fails "failed manifest read of a kept index" "could not read the manifest of ghcr.io/acme/app@sha256:2222" acme app false "v1.0.0"
CURL_FAIL_DIGEST="sha256:${I1}" \
  fails "failed manifest read of the deleted index" "could not read the manifest of ghcr.io/acme/app@sha256:1111" acme app false "v1.0.0"
fails "tagged platform manifest of a kept index" "is a platform manifest of ghcr.io/acme/app:v1.1.0, which is kept" acme app false "amd64-only"
fails "shared tag" "shares its version with tags [latest]" acme app false "v2.0.0"
fails "bad entry after a good one" "invalid tag 'bad\"tag'" acme app false 'v1.0.0-ubi, bad"tag'
fails "shared tag after a good one" "shares its version" acme app false "v1.0.0-ubi,v2.0.0"
fails "mixed forms" "mixes bare tags and full image references" "" "" false "ghcr.io/acme/app:v1.0.0, v1.1.0"
fails "owner mismatch" "is owned by 'acme', not 'other'" other "" false "ghcr.io/acme/app:v1.0.0"
fails "package mismatch" "is in package 'app', not 'web'" "" web false "ghcr.io/acme/app:v1.0.0"
fails "references disagree" "is in package 'web', not 'app'" "" "" false "ghcr.io/acme/app:v1.0.0,ghcr.io/acme/web:v1"
fails "digest reference" "is a digest reference" "" "" false "ghcr.io/acme/app@sha256:${I1}"
fails "no registry" "must start with ghcr.io/" "" "" false "acme/app:v1"
fails "no tag" "must be ghcr.io/<owner>/<package>:<tag>" "" "" false "ghcr.io/acme/app"
fails "bare tag without owner" "owner and package are required" "" app false "v1.0.0"
fails "invalid owner" "invalid owner 'a_b'" a_b app false "v1.0.0"
fails "empty delete-tags" "delete-tags is empty" acme app false " , "
fails "dry-run True" "input dry-run must be true or false, got 'True'" acme app True "v1.0.0"
fails "dry-run yes" "input dry-run must be true or false, got 'yes'" acme app yes "v1.0.0"
fails "dry-run empty" "input dry-run must be true or false, got ''" acme app "" "v1.0.0"
echo "all ghcr-cleanup cases passed"
