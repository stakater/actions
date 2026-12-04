#!/usr/bin/env bash
# Self-test for hack/vendor.sh against throwaway local upstream repos (no network).
set -euo pipefail

vendor="$(cd "$(dirname "$0")" && pwd)/vendor.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export VENDOR_GIT_BASE="file://$work/upstream"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

fail() { echo "FAIL: $*" >&2; exit 1; }

# make_repo <name> <action.yml body> <tag> <tag date>
make_repo() {
  local r="$work/upstream/o/$1.git"
  mkdir -p "$r/dist"
  git -C "$r" init -q
  printf '%s\n' "$2" > "$r/action.yml"
  echo 'console.log(1)' > "$r/dist/index.js"
  echo 'MIT' > "$r/LICENSE"
  echo 'not vendored' > "$r/README.md"
  git -C "$r" add -A
  GIT_COMMITTER_DATE="$4" git -C "$r" commit -qm init
  GIT_COMMITTER_DATE="$4" git -C "$r" tag -a "$3" -m "$3"
}

old="2020-01-01T00:00:00Z"
make_repo node $'runs:\n  using: node24\n  main: dist/index.js' v1.0.0 "$old"
make_repo composite $'runs:\n  using: composite\n  steps:\n    - uses: actions/cache@v4' v1.0.0 "$old"
make_repo young $'runs:\n  using: node24\n  main: dist/index.js' v1.0.0 "$(date -u +%Y-%m-%dT%H:%M:%SZ)"

out="$work/out"

# happy path: only allowed files, UPSTREAM points at the dereferenced commit
"$vendor" o/node v1.0.0 "$out/node" >/dev/null
[ -f "$out/node/action.yml" ] && [ -f "$out/node/dist/index.js" ] && [ -f "$out/node/LICENSE" ] || fail "files missing"
[ ! -e "$out/node/README.md" ] || fail "README.md copied"
want="$(git -C "$work/upstream/o/node.git" rev-parse 'v1.0.0^{commit}')"
grep -qxF "commit: $want" "$out/node/UPSTREAM" || fail "UPSTREAM commit wrong"

# idempotent: same tag keeps the vendored date and bytes
sed -i.bak 's/^vendored: .*/vendored: 2000-01-01/' "$out/node/UPSTREAM" && rm "$out/node/UPSTREAM.bak"
cp -R "$out/node" "$work/before"
"$vendor" o/node v1.0.0 "$out/node" >/dev/null
diff -r "$work/before" "$out/node" || fail "re-run changed files"

# stale files from an older vendoring are removed
echo stale > "$out/node/dist/old.js"
"$vendor" o/node v1.0.0 "$out/node" >/dev/null
[ ! -e "$out/node/dist/old.js" ] || fail "stale dist file kept"

# composite actions calling other actions are rejected
if "$vendor" o/composite v1.0.0 "$out/composite" 2>/dev/null; then fail "uses: accepted"; fi

# cooldown, and its override
if "$vendor" o/young v1.0.0 "$out/young" 2>/dev/null; then fail "young tag accepted"; fi
"$vendor" --allow-young o/young v1.0.0 "$out/young" >/dev/null || fail "--allow-young refused"

echo "vendor.sh: all tests passed"
