#!/usr/bin/env bash
# shellcheck disable=SC2016 # the fixtures are literal shell and YAML text; nothing should expand
# hack/shellcheck-actions.sh finds every composite action and fails on unchecked shells.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
t="$(mktemp -d)"
trap 'rm -rf "$t"' EXIT
action() { # path shell run
  mkdir -p "$t/c/$(dirname "$1")"
  printf 'runs:\n  using: composite\n  steps:\n    - shell: %s\n      run: |\n        %s\n' "$2" "$3" > "$t/c/$1"
}
expect() { # ok|bad reason
  if "$here/shellcheck-actions.sh" "$t/c" > "$t/out" 2>&1; then rc=ok; else rc=bad; fi
  [ "$rc" = "$1" ] || { echo "FAIL: expected $1 ($2), got $rc:" >&2; cat "$t/out" >&2; exit 1; }
  grep -qF "$2" "$t/out" || { echo "FAIL: missing \"$2\":" >&2; cat "$t/out" >&2; exit 1; }
  rm -rf "$t/c"
}

action a/action.yml bash 'echo "$X"'; expect ok "1 composite run blocks clean"
action a/action.yml bash 'echo $X'; expect bad "SC2086"
action a/b/action.yaml bash 'echo $X'; expect bad "SC2086"
action a/action.yml '/usr/bin/bash -e {0}' 'echo $X'; expect bad "SC2086"
action a/action.yml sh '[[ -n "$X" ]] && echo y'; expect bad "SC3010"
action a/action.yml pwsh 'Write-Host hi'; expect bad 'shell "pwsh" is not bash or sh'
action a/b/action.yml bash 'echo $X'; action a_b/action.yml bash 'echo "$X"'; expect bad "SC2086"
mkdir -p "$t/c/a" && printf 'runs: [unclosed\n' > "$t/c/a/action.yml"; expect bad "does not parse"
echo "ok: shellcheck-actions.sh checks nested, action.yaml, sh as POSIX, and fails closed"
