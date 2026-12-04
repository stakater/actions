#!/usr/bin/env bash
# Lists every tracked shell script, NUL-separated: files ending in .sh, and files whose
# first line is a bash or sh shebang (e.g. test fakes named gh or curl). `make lint-shell`
# runs shellcheck on this list, so a script without an extension is not skipped.
set -euo pipefail
cd "${1:-$(cd "$(dirname "$0")/.." && pwd)}"
git ls-files -z | while IFS= read -r -d '' f; do
  [ -f "$f" ] || continue
  case "$f" in
    *.sh) printf '%s\0' "$f" ;;
    *) head -n1 "$f" 2> /dev/null | grep -qE '^#!.*[/ ](ba)?sh([[:space:]]|$)' && printf '%s\0' "$f" || true ;;
  esac
done
