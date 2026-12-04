#!/usr/bin/env bash
# Lists every tracked shell script, NUL-separated: files ending in .sh, and files whose
# shebang interpreter is sh, bash, dash or ksh (directly or through env, e.g. test fakes
# named gh or curl). `make lint-shell` runs shellcheck on this list, so a script without an
# extension is not skipped. Fails if git fails or the list is empty, so nothing passes
# silently.
set -euo pipefail
cd "${1:-$(cd "$(dirname "$0")/.." && pwd)}"

# is_shell <file>: its first line names a shell interpreter shellcheck understands.
is_shell() {
  local first="" i=0
  local -a words
  IFS= read -r first < "$1" || true
  first="${first%$'\r'}"
  [[ $first == '#!'* ]] || return 1
  # The interpreter is the first word after #!, or the first non-option word after env.
  read -r -a words <<< "${first#\#!}"
  [ "${#words[@]}" -gt 0 ] || return 1
  if [[ ${words[0]##*/} == env ]]; then
    i=1
    while [ "$i" -lt "${#words[@]}" ] && [[ ${words[$i]} == -* ]]; do i=$((i + 1)); done
  fi
  [ "$i" -lt "${#words[@]}" ] || return 1
  case "${words[$i]##*/}" in sh | bash | dash | ksh) return 0 ;; *) return 1 ;; esac
}

tracked="$(git ls-files -z | tr '\0' '\n')"
listed=0
while IFS= read -r f; do
  [ -n "$f" ] && [ -f "$f" ] || continue
  if [[ $f == *.sh ]] || is_shell "$f"; then
    printf '%s\0' "$f"
    listed=$((listed + 1))
  fi
done <<< "$tracked"
[ "$listed" -gt 0 ] || {
  echo "shell-files.sh: no shell scripts found" >&2
  exit 1
}
