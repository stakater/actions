#!/usr/bin/env bash
# hack/verify-hook.sh runs verify for checked files, skips docs, and passes a
# failure back (DX.2).
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
hook="$here/verify-hook.sh"
payload() { printf '{"tool_input":{"file_path":"%s"}}' "$1"; }

payload "$here/check-uses.sh" | VERIFY_CMD=true "$hook" 2> /dev/null
payload "$here/../README.md" | VERIFY_CMD=false "$hook" 2> /dev/null
if payload "$here/../Makefile" | VERIFY_CMD=false "$hook" 2> /dev/null; then
  echo "FAIL: a failing verify did not fail the hook" >&2
  exit 1
fi
echo "ok: verify-hook.sh runs for checked files, skips docs, propagates failure"
