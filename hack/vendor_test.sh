#!/usr/bin/env bash
# Self-test for hack/vendor.sh against throwaway local upstream repos and a fake `gh` (no network).
set -euo pipefail

vendor="$(cd "$(dirname "$0")" && pwd)/vendor.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export VENDOR_GIT_BASE="file://$work/upstream"
export VENDOR_ROOT="$work/root"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
export GIT_CONFIG_GLOBAL=/dev/null
mkdir -p "$VENDOR_ROOT" "$work/bin" "$work/releases"

# Fake gh: `gh api repos/<o>/<r>/releases/tags/<t> ...` prints $work/releases/<o>_<r>_<t>, else 404.
cat > "$work/bin/gh" <<EOF
#!/usr/bin/env bash
f="$work/releases/\$(echo "\$2" | sed -E 's#^repos/##; s#/releases/tags/#_#; s#/#_#g')"
if [ -f "\$f" ]; then cat "\$f"; else echo "gh: Not Found (HTTP 404)" >&2; exit 1; fi
EOF
chmod +x "$work/bin/gh"
export PATH="$work/bin:$PATH"

pass=0
fail() { echo "FAIL: $*" >&2; exit 1; }
ok() { pass=$((pass + 1)); }

# expect_fail <stderr substring> <vendor.sh args...>
expect_fail() {
  local want="$1" err
  shift
  if err="$("$vendor" "$@" 2>&1 >/dev/null)"; then fail "accepted: $*"; fi
  [[ "$err" == *"$want"* ]] || fail "$*: stderr lacks '$want': $err"
  ok
}

NODE=$'runs:\n  using: node24\n  main: dist/index.js\n  post: dist/index.js'
OLD="2020-01-01T00:00:00Z"
NOW="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

# new_repo <name> [action.yml body] [manifest file name]: a repo with dist/, LICENSE and README.
new_repo() {
  local r="$work/upstream/o/$1.git"
  mkdir -p "$r/dist"
  git -C "$r" init -q
  printf '%s\n' "${2:-$NODE}" > "$r/${3:-action.yml}"
  echo 'console.log(1)' > "$r/dist/index.js"
  echo 'MIT' > "$r/LICENSE"
  echo 'not vendored' > "$r/README.md"
}
# publish <name> <tag> <annotated|light> [release date|none]: commit, tag, fake a GitHub release.
publish() {
  local r="$work/upstream/o/$1.git"
  git -C "$r" add -A
  git -C "$r" commit -qm "$2" --allow-empty
  if [ "$3" = annotated ]; then git -C "$r" tag -f -a "$2" -m "$2" >/dev/null; else git -C "$r" tag -f "$2" >/dev/null; fi
  if [ "${4:-$OLD}" != none ]; then echo "${4:-$OLD}" > "$work/releases/o_$1_$2"; fi
}
sha() { git -C "$work/upstream/o/$1.git" rev-parse "$2^{commit}"; }

# --- happy paths: annotated tag, lightweight tag, action.yaml --------------------------------------
new_repo node && publish node v1.0.0 annotated
"$vendor" o/node v1.0.0 node >/dev/null
for f in action.yml dist/index.js LICENSE UPSTREAM; do [ -f "$VENDOR_ROOT/node/$f" ] || fail "node/$f missing"; done
[ ! -e "$VENDOR_ROOT/node/README.md" ] || fail "README.md copied"
grep -qxF "commit: $(sha node v1.0.0)" "$VENDOR_ROOT/node/UPSTREAM" || fail "annotated: UPSTREAM commit is not the dereferenced commit"
ok

new_repo light && publish light v1.0.0 light
"$vendor" o/light v1.0.0 light >/dev/null
grep -qxF "commit: $(sha light v1.0.0)" "$VENDOR_ROOT/light/UPSTREAM" || fail "lightweight: wrong commit"
ok

new_repo yaml "$NODE" action.yaml && publish yaml v1.0.0 annotated
"$vendor" o/yaml v1.0.0 yaml >/dev/null
[ -f "$VENDOR_ROOT/yaml/action.yaml" ] || fail "action.yaml not copied"
[ ! -e "$VENDOR_ROOT/yaml/action.yml" ] || fail "action.yaml renamed"
ok

# --- idempotent; stale files removed -------------------------------------------------------------
sed -i.bak 's/^vendored: .*/vendored: 2000-01-01/' "$VENDOR_ROOT/node/UPSTREAM" && rm "$VENDOR_ROOT/node/UPSTREAM.bak"
cp -R "$VENDOR_ROOT/node" "$work/before"
"$vendor" o/node v1.0.0 node >/dev/null
diff -r "$work/before" "$VENDOR_ROOT/node" || fail "re-run changed files"
ok
echo stale > "$VENDOR_ROOT/node/dist/old.js"
"$vendor" o/node v1.0.0 node >/dev/null
[ ! -e "$VENDOR_ROOT/node/dist/old.js" ] || fail "stale dist file kept"
ok

# --- moved tag ------------------------------------------------------------------------------------
was="$(sha node v1.0.0)"
echo 'console.log(2)' > "$work/upstream/o/node.git/dist/index.js"
publish node v1.0.0 annotated
now="$(sha node v1.0.0)"
expect_fail "tag moved upstream: was $was now $now" o/node v1.0.0 node
"$vendor" --retag "upstream re-released v1.0.0 after a build fix" o/node v1.0.0 node >/dev/null
grep -qxF "commit: $now" "$VENDOR_ROOT/node/UPSTREAM" || fail "--retag did not record the new commit"
grep -qxF "retag: upstream re-released v1.0.0 after a build fix" "$VENDOR_ROOT/node/UPSTREAM" || fail "--retag reason not recorded"
cp "$VENDOR_ROOT/node/UPSTREAM" "$work/upstream.retag"
"$vendor" o/node v1.0.0 node >/dev/null
diff "$work/upstream.retag" "$VENDOR_ROOT/node/UPSTREAM" || fail "re-run after --retag changed UPSTREAM"
ok

# --- cooldown on the release date (fake gh) -----------------------------------------------------
new_repo young && publish young v1.0.0 annotated "$NOW"
expect_fail "cooldown" o/young v1.0.0 young
new_repo norelease && publish norelease v1.0.0 annotated none
expect_fail "no published GitHub release" o/norelease v1.0.0 norelease
# The git tag date is old here; only the release date counts.
new_repo oldtag && publish oldtag v1.0.0 annotated "$NOW"
expect_fail "cooldown" o/oldtag v1.0.0 oldtag
"$vendor" --allow-young o/young v1.0.0 young >/dev/null || fail "--allow-young refused a young release"
"$vendor" --allow-young o/norelease v1.0.0 norelease >/dev/null || fail "--allow-young refused a tag without release"
ok

# --- action.yml shape -------------------------------------------------------------------------------
new_repo composite $'runs:\n  using: composite\n  steps:\n    - run: echo hi\n      shell: bash' && publish composite v1 annotated
expect_fail 'runs.using is "composite"' o/composite v1 composite
new_repo docker $'runs:\n  using: docker\n  image: Dockerfile' && publish docker v1 annotated
expect_fail 'runs.using is "docker"' o/docker v1 docker
new_repo outside $'runs:\n  using: node24\n  main: index.js' && publish outside v1 annotated
expect_fail 'runs.main is "index.js", want a file under dist/' o/outside v1 outside
new_repo dotdot $'runs:\n  using: node24\n  main: dist/index.js\n  post: dist/../evil.js' && publish dotdot v1 annotated
expect_fail 'runs.post is "dist/../evil.js"' o/dotdot v1 dotdot
new_repo flow '{runs: {using: node24, main: dist/index.js}, extra: [{uses: actions/cache@v4}]}' && publish flow v1 annotated
expect_fail '"uses" key' o/flow v1 flow
new_repo nodist && rm -r "$work/upstream/o/nodist.git/dist" && publish nodist v1 annotated
expect_fail "no dist/ directory" o/nodist v1 nodist

# --- symlinks ---------------------------------------------------------------------------------------
new_repo linkdist && ln -s /etc/passwd "$work/upstream/o/linkdist.git/dist/passwd" && publish linkdist v1 annotated
expect_fail "symlink among copied files" o/linkdist v1 linkdist
new_repo linklic && rm "$work/upstream/o/linklic.git/LICENSE" && ln -s /etc/passwd "$work/upstream/o/linklic.git/LICENSE" && publish linklic v1 annotated
expect_fail "symlink among copied files" o/linklic v1 linklic
new_repo linkyml && mv "$work/upstream/o/linkyml.git/action.yml" "$work/upstream/o/linkyml.git/real.yml" \
  && ln -s real.yml "$work/upstream/o/linkyml.git/action.yml" && publish linkyml v1 annotated
expect_fail "symlink among copied files" o/linkyml v1 linkyml

# --- ls-remote disagrees with the clone (fake git for ls-remote only) -------------------------------
real_git="$(command -v git)"
mkdir -p "$work/badgit"
cat > "$work/badgit/git" <<EOF
#!/usr/bin/env bash
if [ "\$1" = ls-remote ]; then printf '%s\trefs/tags/v1.0.0\n' 0123456789abcdef0123456789abcdef01234567; exit 0; fi
exec "$real_git" "\$@"
EOF
chmod +x "$work/badgit/git"
if err="$(PATH="$work/badgit:$PATH" "$vendor" o/light v1.0.0 light 2>&1 >/dev/null)"; then fail "ls-remote mismatch accepted"; fi
[[ "$err" == *"ls-remote mismatch"* ]] || fail "ls-remote mismatch: stderr: $err"
ok

# --- argument validation ----------------------------------------------------------------------------
for bad in foo a/b/c ../x o/.. 'o/x;rm'; do expect_fail "bad repo" "$bad" v1.0.0 node; done
for bad in . ../x Foo node/sub ''; do expect_fail "bad dir" o/node v1.0.0 "$bad"; done
expect_fail "usage" --retag
expect_fail "usage" o/node v1.0.0

echo "vendor.sh: all $pass tests passed"
