#!/usr/bin/env bash
# This repository is public (CLAUDE.md): fail on anything that looks like an internal
# tracker key (LETTERS-1234) in tracked files. Standard public identifiers are allowed.
# A private repository name cannot be checked here without listing it, so that stays a
# review rule.
set -euo pipefail
root="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
cd "$root"
allowed='^(CVE|GHSA|GO|KSV|AVD|ADR|RFC|SLSA|ISO|SC|CWE|OSV|UTF|SHA|X86|ARM)-'
hits="$(git ls-files -z -- . ':!*/dist/*' ':!hack/check-public*.sh' \
  | xargs -0 grep -HnoE '\b[A-Z][A-Z0-9]{1,9}-[0-9]{2,6}\b' 2> /dev/null \
  | awk -F: -v re="$allowed" '{ if ($3 !~ re) print }' || true)"
if [ -n "$hits" ]; then
  echo "::error::possible internal tracker keys in a public repository:"
  printf '%s\n' "$hits"
  exit 1
fi
echo "ok: no internal tracker keys"
