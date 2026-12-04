#!/usr/bin/env bash
# Lists every tracked shell script, NUL-separated: files ending in .sh, and files whose
# shebang interpreter is sh, bash, dash or ksh (directly or through env, e.g. test fakes
# named gh or curl). `make lint-shell` runs shellcheck on this list, so a script without an
# extension is not skipped. Fails if git fails or the list is empty, so nothing passes
# silently.
#
#   hack/shell-files.sh [DIR]          list the scripts tracked in DIR (default: repo root)
#   hack/shell-files.sh --is-shell F   exit 0 if F is a shell script by the same rule
#                                      (used by hack/verify-hook.sh, so both agree)
set -euo pipefail

# is_shell <file>: its first line names a shell interpreter shellcheck understands.
is_shell() {
  local first="" i=0
  local -a words
  # Bounded read: a huge first line must not stall the check.
  first="$(head -c 512 -- "$1" 2> /dev/null || true)"
  first="${first%%$'\n'*}"
  first="${first%$'\r'}"
  [[ $first == '#!'* ]] || return 1
  # The interpreter is the first word after #!, or, after env, the first word that is
  # neither an option (-S, -i) nor an assignment (PATH=/bin).
  read -r -a words <<< "${first#\#!}"
  [ "${#words[@]}" -gt 0 ] || return 1
  if [[ ${words[0]##*/} == env ]]; then
    i=1
    while [ "$i" -lt "${#words[@]}" ] && [[ ${words[$i]} == -* || ${words[$i]} == *=* ]]; do
      i=$((i + 1))
    done
  fi
  [ "$i" -lt "${#words[@]}" ] || return 1
  case "${words[$i]##*/}" in sh | bash | dash | ksh) return 0 ;; *) return 1 ;; esac
}

if [ "${1:-}" = "--is-shell" ]; then
  [ -n "${2:-}" ] && [ -f "$2" ] || exit 1
  [[ $2 == *.sh ]] && exit 0
  is_shell "$2"
  exit
fi

cd "${1:-$(cd "$(dirname "$0")/.." && pwd)}"
tracked="$(mktemp)"
trap 'rm -f "$tracked"' EXIT
git ls-files -z > "$tracked"
listed=0
while IFS= read -r -d '' f; do
  [ -f "$f" ] || continue
  if [[ $f == *.sh ]] || is_shell "$f"; then
    printf '%s\0' "$f"
    listed=$((listed + 1))
  fi
done < "$tracked"
[ "$listed" -gt 0 ] || {
  echo "shell-files.sh: no shell scripts found" >&2
  exit 1
}
