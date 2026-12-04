#!/usr/bin/env bash
# hack/shell-files.sh lists .sh files and scripts whose shebang interpreter is a shell,
# skips everything else, and fails on an empty list.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
t="$(mktemp -d)"
trap 'rm -rf "$t"' EXIT

git init -q "$t/repo"
r="$t/repo"
mkdir -p "$r/a/testdata"
printf '#!/usr/bin/env bash\necho hi\n' > "$r/a/testdata/gh"
printf '#!/bin/sh\necho hi\n' > "$r/a/testdata/curl"
printf '#!/usr/bin/env -S bash -e\necho hi\n' > "$r/a/envs"
printf '#! /bin/dash\necho hi\n' > "$r/a/dashy"
printf '#!/bin/bash -x\r\necho hi\n' > "$r/a/crlf"
printf '#!/bin/sh\necho hi\n' > "$r/a/-dash"
printf 'echo hi\n' > "$r/a/x.sh"
printf '#!/usr/bin/env python3 # bash\nprint(1)\n' > "$r/a/tool"
printf '#!/bin/zsh\necho hi\n' > "$r/a/zshy"
printf 'not a script\n' > "$r/a/README"
: > "$r/a/empty"
printf '#!/usr/bin/env -i PATH=/bin bash\necho hi\n' > "$r/a/envassign"
printf '#!/bin/sh\necho hi\n' > "$r/a/new
line"
git -C "$r" add -A

got="$("$here/shell-files.sh" "$r" | tr '\n\0' '?\n' | sort | tr '\n' ' ')"
want="a/-dash a/crlf a/dashy a/envassign a/envs a/new?line a/testdata/curl a/testdata/gh a/x.sh "
[ "$got" = "$want" ] || {
  echo "FAIL: got '$got', want '$want'" >&2
  exit 1
}

"$here/shell-files.sh" --is-shell "$r/a/envs" || { echo "FAIL: --is-shell rejected env -S bash" >&2; exit 1; }
if "$here/shell-files.sh" --is-shell "$r/a/tool"; then echo "FAIL: --is-shell accepted python" >&2; exit 1; fi
head -c 3000000 /dev/zero | tr '\0' 'x' > "$r/a/huge"
SECONDS=0
"$here/shell-files.sh" --is-shell "$r/a/huge" && { echo "FAIL: huge line accepted" >&2; exit 1; }
[ "$SECONDS" -le 2 ] || { echo "FAIL: a huge first line took ${SECONDS}s" >&2; exit 1; }

git init -q "$t/none"
printf 'text\n' > "$t/none/README"
git -C "$t/none" add -A
if "$here/shell-files.sh" "$t/none" > /dev/null 2> "$t/err"; then
  echo "FAIL: an empty list must fail" >&2
  exit 1
fi
grep -q "no shell scripts found" "$t/err" || {
  echo "FAIL: wrong reason: $(cat "$t/err")" >&2
  exit 1
}
echo "ok: shell-files.sh finds .sh and shell-shebang scripts (env -S, env VAR=, dash, CRLF, -name, newline in name, huge line), skips others, fails when empty"
