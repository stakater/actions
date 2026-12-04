#!/usr/bin/env bash
# Claude Code PostToolUse hook (story DX.2): after an edit to a file `make verify` checks,
# run it, so a change cannot be called done unverified. Docs are skipped, and so is any
# file outside this repository (or a git worktree of it): the hook never runs another
# repository's make. Reads the tool-use payload (JSON) on stdin. On failure it exits 2,
# the code Claude Code feeds back to the agent. VERIFY_CMD overrides the command (tests).
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
file="$(ruby -rjson -e 'p = JSON.parse(STDIN.read) rescue {}; print((p["tool_input"] || {})["file_path"].to_s)')"
[ -n "$file" ] || exit 0

case "$file" in
  */action.yml | */action.yaml | *.sh | */.github/workflows/* | */renovate.json | */Makefile | */UPSTREAM) ;;
  *)
    # an extensionless shell script (e.g. a test fake named gh) is checked too
    first=""
    IFS= read -r first < "$file" 2> /dev/null || true
    [[ $first =~ ^\#!.*(/|env\ +)(ba|da|k)?sh(\ |$) ]] || exit 0
    ;;
esac

dir="$(dirname "$file")"
[ -d "$dir" ] || exit 0
repo="$(cd "$dir" && git rev-parse --show-toplevel 2> /dev/null || true)"
[ -n "$repo" ] || exit 0 # not in any git repository
# Only this repository or one of its worktrees: they share the same common git dir.
common() { (cd "$1" && cd "$(git rev-parse --git-common-dir)" && pwd); }
[ "$(common "$repo")" = "$(common "$here")" ] || exit 0

cd "$repo"
echo "verify-hook: '$file' changed, running '${VERIFY_CMD:-make verify}' in $PWD" >&2
# shellcheck disable=SC2086 # VERIFY_CMD is a command line, split on purpose
if ! ${VERIFY_CMD:-make verify} >&2; then
  exit 2
fi
