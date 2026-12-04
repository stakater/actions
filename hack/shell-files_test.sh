#!/usr/bin/env bash
# hack/shell-files.sh lists .sh files and extensionless scripts with a bash/sh shebang.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
t="$(mktemp -d)"
trap 'rm -rf "$t"' EXIT
git init -q "$t"
mkdir -p "$t/a/testdata"
printf '#!/usr/bin/env bash\necho hi\n' > "$t/a/testdata/gh"
printf '#!/bin/sh\necho hi\n' > "$t/a/testdata/curl"
printf 'echo hi\n' > "$t/a/x.sh"
printf '#!/usr/bin/env python3\nprint(1)\n' > "$t/a/tool"
printf 'not a script\n' > "$t/a/README"
git -C "$t" add -A
got="$("$here/shell-files.sh" "$t" | tr '\0' '\n' | sort | tr '\n' ' ')"
want="a/testdata/curl a/testdata/gh a/x.sh "
[ "$got" = "$want" ] || { echo "FAIL: got '$got', want '$want'" >&2; exit 1; }
echo "ok: shell-files.sh finds .sh files and extensionless bash/sh scripts only"
