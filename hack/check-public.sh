#!/usr/bin/env bash
# This repository is public (CLAUDE.md): fail on anything that looks like an internal
# tracker key in tracked text files. A key is matched in its canonical form: upper-case
# letters, a dash, 2-6 digits (a project key and an issue number). Lower-case forms, keys glued to a
# preceding `_`, vendored dist/ bundles, and keys whose prefix is on the allow-list of
# standard public identifiers below are not reported. Private repository names cannot be
# checked here without listing them, so that stays a review rule. Fails closed: any error
# (not a git repository, git or grep failing) is a failure, never "ok".
set -euo pipefail
root="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
allowed='^(CVE|GHSA|GO|KSV|AVD|ADR|RFC|SLSA|ISO|SC|CWE|OSV|UTF|SHA|X86|ARM)-'
re='\b[A-Z][A-Z0-9]{1,9}-[0-9]{2,6}\b'

fail() {
  echo "::error::check-public could not scan $root: $1" >&2
  exit 2
}

files="$(mktemp)"
trap 'rm -f "$files"' EXIT
git -C "$root" ls-files -z -- . ':!*/dist/*' ':!hack/check-public_test.sh' > "$files" ||
  fail "git ls-files failed"
cd "$root"

# grep exits 0 (match), 1 (no match) or 2 (error). Map 2 to 255 so xargs stops and
# reports 124, distinguishable from 123 (some file had no match).
rc=0
# shellcheck disable=SC2016 # $0/$@/$? belong to the inner sh -c script, not this shell
out="$(xargs -0 sh -c 'grep -HnoIE "$0" "$@"; s=$?; [ "$s" -le 1 ] || exit 255; exit "$s"' \
  "$re" < "$files")" || rc=$?
case "$rc" in
  0 | 123) ;;
  *) fail "grep failed (xargs exit $rc)" ;;
esac

hits="$(printf '%s\n' "$out" | awk -F: -v re="$allowed" 'NF >= 3 && $NF !~ re' || true)"
if [ -n "$hits" ]; then
  echo "::error::possible internal tracker keys in a public repository:"
  printf '%s\n' "$hits"
  exit 1
fi
echo "ok: no internal tracker keys"
