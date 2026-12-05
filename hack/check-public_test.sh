#!/usr/bin/env bash
# hack/check-public.sh fails on a tracker-key-like token and allows standard IDs.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
t="$(mktemp -d)"
trap 'rm -rf "$t"' EXIT
git init -q "$t/r"
printf 'Fixes CVE-2025-30066 and GO-2026-6859; see ADR-004 and GHSA-abcd.\n' > "$t/r/ok.md"
git -C "$t/r" add -A
"$here/check-public.sh" "$t/r" > /dev/null || { echo "FAIL: standard IDs were rejected" >&2; exit 1; }
printf 'Tracked in ABC-1234.\n' > "$t/r/bad.md"
git -C "$t/r" add -A
if "$here/check-public.sh" "$t/r" > "$t/out" 2>&1; then
  echo "FAIL: a tracker key was accepted" >&2; exit 1
fi
grep -q 'bad.md:1:ABC-1234' "$t/out" || { echo "FAIL: wrong report: $(cat "$t/out")" >&2; exit 1; }
echo "ok: check-public.sh rejects tracker keys and allows CVE/GO/GHSA/ADR IDs"
