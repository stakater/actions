#!/usr/bin/env bash
# hack/check-uses.sh must accept local uses: and reject anything else (ADR-002).
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
t="$(mktemp -d)"
trap 'rm -rf "$t"' EXIT
mkdir -p "$t/good" "$t/bad"
printf 'steps:\n  - uses: ./setup-x\n  - uses: "./y"\n' > "$t/good/a.yml"
printf 'steps:\n  - uses: ./setup-x\n  - uses: actions/checkout@v5\n' > "$t/bad/a.yaml"

"$here/check-uses.sh" "$t/good" > /dev/null
if "$here/check-uses.sh" "$t/bad" > "$t/out" 2>&1; then
  echo "FAIL: check-uses.sh accepted a third-party uses:" >&2
  exit 1
fi
grep -q 'bad/a.yaml:3:.*actions/checkout@v5' "$t/out" || { echo "FAIL: wrong report:" >&2; cat "$t/out" >&2; exit 1; }
echo "ok: check-uses.sh accepts ./ and rejects third-party uses:"
