#!/usr/bin/env bash
# hack/verify-hook.sh runs verify for checked files of this repo, skips docs and other
# repositories, and exits 2 on failure (DX.2).
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
hook="$here/verify-hook.sh"
t="$(mktemp -d)"
trap 'rm -rf "$t"' EXIT
payload() { printf '{"tool_input":{"file_path":"%s"},"tool_response":{"file_path":"/elsewhere/x.md"}}' "$1"; }

payload "$here/check-uses.sh" | VERIFY_CMD=true "$hook" 2> /dev/null
payload "$here/../README.md" | VERIFY_CMD=false "$hook" 2> /dev/null

rc=0
payload "$here/../Makefile" | VERIFY_CMD=false "$hook" 2> /dev/null || rc=$?
[ "$rc" -eq 2 ] || { echo "FAIL: a failing verify must exit 2, got $rc" >&2; exit 1; }

git init -q "$t/other"
touch "$t/other/x.sh" "$t/marker-absent"
payload "$t/other/x.sh" | VERIFY_CMD="touch $t/ran" "$hook" 2> /dev/null
[ ! -e "$t/ran" ] || { echo "FAIL: the hook ran verify in another repository" >&2; exit 1; }
mkdir -p "$t/norepo" && touch "$t/norepo/y.sh"
payload "$t/norepo/y.sh" | VERIFY_CMD="touch $t/ran2" "$hook" 2> /dev/null
payload "/nonexistent/z.sh" | VERIFY_CMD="touch $t/ran2" "$hook" 2> /dev/null
[ ! -e "$t/ran2" ] || { echo "FAIL: the hook ran verify for a file outside any repository" >&2; exit 1; }
mkdir -p "$here/../.hooktest"
printf '#!/usr/bin/env bash\necho hi\n' > "$here/../.hooktest/gh"
printf 'plain text\n' > "$here/../.hooktest/notes"
payload "$here/../.hooktest/gh" | VERIFY_CMD="touch $t/ran3" "$hook" 2> /dev/null
payload "$here/../.hooktest/notes" | VERIFY_CMD="touch $t/ran4" "$hook" 2> /dev/null
rm -f "$here/../.hooktest/gh" "$here/../.hooktest/notes" && rmdir "$here/../.hooktest"
[ -e "$t/ran3" ] || { echo "FAIL: the hook skipped an extensionless shell script" >&2; exit 1; }
[ ! -e "$t/ran4" ] || { echo "FAIL: the hook ran for a non-script file" >&2; exit 1; }
echo "ok: verify-hook.sh runs for this repo's checked files, skips docs and other repos, covers extensionless scripts, exits 2 on failure"
