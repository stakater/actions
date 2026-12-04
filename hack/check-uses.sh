#!/usr/bin/env bash
# "Only our actions" guard: fail if any YAML file under DIR (default: repo root) has a `uses:` that is
# not a local `./` path. Stakater workflows may use only stakater/actions (SA-9916).
# shortcut: matches block-style `uses:` lines only, not flow style `{uses: x}`; extend if that ever appears.
set -euo pipefail
root="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
bad=$(grep -rEn --include='*.yml' --include='*.yaml' --exclude-dir=.git \
  '^[[:space:]]*(-[[:space:]]+)?uses:' "$root" \
  | grep -Ev "uses:[[:space:]]*[\"']?\./" || true)
if [ -n "$bad" ]; then
  echo "::error::uses: of something outside this repository (only ./<name> is allowed):"
  echo "$bad"
  exit 1
fi
echo "ok: every uses: is local"
