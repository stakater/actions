#!/usr/bin/env bash
# shellcheck disable=SC2016 # the fixtures are literal shell and YAML text; nothing should expand
# hack/check-strict-mode.sh requires set -euo pipefail first in every bash run block.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
t="$(mktemp -d)"
trap 'rm -rf "$t"' EXIT
expect() { # ok|bad reason
  if "$here/check-strict-mode.sh" "$t/c" > "$t/out" 2>&1; then rc=ok; else rc=bad; fi
  [ "$rc" = "$1" ] || { echo "FAIL: expected $1 ($2), got $rc:" >&2; cat "$t/out" >&2; exit 1; }
  grep -qF "$2" "$t/out" || { echo "FAIL: missing \"$2\":" >&2; cat "$t/out" >&2; exit 1; }
  rm -rf "$t/c"
}
wf() { mkdir -p "$t/c/.github/workflows" && printf '%s\n' "$1" > "$t/c/.github/workflows/w.yaml"; }
act() { mkdir -p "$t/c/a" && printf '%s\n' "$1" > "$t/c/a/action.yml"; }

wf $'jobs:\n  j:\n    steps:\n      - run: |\n          # comment first is fine\n          set -euo pipefail\n          make verify'; expect ok "1 bash run blocks"
wf $'jobs:\n  j:\n    steps:\n      - name: verify\n        run: make verify'; expect bad 'step 1 (verify): first command is "make verify"'
wf $'jobs:\n  j:\n    steps:\n      - shell: python\n        run: print(1)'; expect ok "0 bash run blocks"
act $'runs:\n  using: composite\n  steps:\n    - shell: bash\n      run: echo hi'; expect bad 'a/action.yml step 1'
act $'runs:\n  using: composite\n  steps:\n    - shell: sh\n      run: echo hi'; expect ok "0 bash run blocks"
echo "ok: check-strict-mode.sh enforces set -euo pipefail in workflows and actions"
