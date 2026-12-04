#!/usr/bin/env bash
# Claude Code PostToolUse hook (story DX.2): after an edit to a file `make verify`
# checks, run it, so a change cannot be called done unverified. Docs are skipped.
# Reads the tool-use payload (JSON) on stdin; failures go to stderr, which Claude
# Code feeds back to the agent. VERIFY_CMD overrides the command (for tests).
set -euo pipefail

payload="$(cat)"
file="$(printf '%s' "$payload" |
  sed -n 's/.*"file_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n1)"

case "$file" in
  */action.yml | */action.yaml | *.sh | */.github/workflows/* | .github/workflows/* | \
    */renovate.json | renovate.json | */Makefile | Makefile | */UPSTREAM)
    repo="$(cd "$(dirname "$file")" 2>/dev/null && git rev-parse --show-toplevel 2>/dev/null || true)"
    cd "${repo:-${CLAUDE_PROJECT_DIR:-.}}"
    echo "verify-hook: '$file' changed, running '${VERIFY_CMD:-make verify}' in $PWD" >&2
    # shellcheck disable=SC2086 # VERIFY_CMD is a command line, split on purpose
    ${VERIFY_CMD:-make verify} >&2
    ;;
  *) : ;;
esac
