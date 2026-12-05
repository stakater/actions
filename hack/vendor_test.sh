#!/usr/bin/env bash
# Self-test for hack/vendor.sh and hack/verify-vendored.sh against throwaway local upstream repos and a fake `gh` (no network).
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
  local r="$work/upstream/actions/$1.git"
  mkdir -p "$r/dist"
  git -C "$r" init -q
  printf '%s\n' "${2:-$NODE}" > "$r/${3:-action.yml}"
  echo 'console.log(1)' > "$r/dist/index.js"
  echo 'MIT' > "$r/LICENSE"
  echo 'not vendored' > "$r/README.md"
}
# publish <name> <tag> <annotated|light> [release date|none]: commit, tag, fake a GitHub release.
publish() {
  local r="$work/upstream/actions/$1.git"
  git -C "$r" add -A
  git -C "$r" commit -qm "$2" --allow-empty
  if [ "$3" = annotated ]; then git -C "$r" tag -f -a "$2" -m "$2" >/dev/null; else git -C "$r" tag -f "$2" >/dev/null; fi
  if [ "${4:-$OLD}" != none ]; then echo "${4:-$OLD}" > "$work/releases/actions_$1_$2"; fi
}
sha() { git -C "$work/upstream/actions/$1.git" rev-parse "$2^{commit}"; }

# --- happy paths: annotated tag, lightweight tag, action.yaml --------------------------------------
new_repo node && publish node v1.0.0 annotated
"$vendor" actions/node v1.0.0 node >/dev/null
for f in action.yml dist/index.js LICENSE UPSTREAM; do [ -f "$VENDOR_ROOT/node/$f" ] || fail "node/$f missing"; done
[ ! -e "$VENDOR_ROOT/node/README.md" ] || fail "README.md copied"
grep -qxF "commit: $(sha node v1.0.0)" "$VENDOR_ROOT/node/UPSTREAM" || fail "annotated: UPSTREAM commit is not the dereferenced commit"
ok

new_repo light && publish light v1.0.0 light
"$vendor" actions/light v1.0.0 light >/dev/null
grep -qxF "commit: $(sha light v1.0.0)" "$VENDOR_ROOT/light/UPSTREAM" || fail "lightweight: wrong commit"
ok

new_repo yaml "$NODE" action.yaml && publish yaml v1.0.0 annotated
"$vendor" actions/yaml v1.0.0 yaml >/dev/null
[ -f "$VENDOR_ROOT/yaml/action.yaml" ] || fail "action.yaml not copied"
[ ! -e "$VENDOR_ROOT/yaml/action.yml" ] || fail "action.yaml renamed"
ok

# --- idempotent; stale files removed -------------------------------------------------------------
sed -i.bak 's/^vendored: .*/vendored: 2000-01-01/' "$VENDOR_ROOT/node/UPSTREAM" && rm "$VENDOR_ROOT/node/UPSTREAM.bak"
cp -R "$VENDOR_ROOT/node" "$work/before"
"$vendor" actions/node v1.0.0 node >/dev/null
diff -r "$work/before" "$VENDOR_ROOT/node" || fail "re-run changed files"
ok
echo stale > "$VENDOR_ROOT/node/dist/old.js"
"$vendor" actions/node v1.0.0 node >/dev/null
[ ! -e "$VENDOR_ROOT/node/dist/old.js" ] || fail "stale dist file kept"
ok

# --- moved tag ------------------------------------------------------------------------------------
was="$(sha node v1.0.0)"
echo 'console.log(2)' > "$work/upstream/actions/node.git/dist/index.js"
publish node v1.0.0 annotated
now="$(sha node v1.0.0)"
expect_fail "tag moved upstream: was $was now $now" actions/node v1.0.0 node
"$vendor" --retag "upstream re-released v1.0.0 after a build fix" actions/node v1.0.0 node >/dev/null
grep -qxF "commit: $now" "$VENDOR_ROOT/node/UPSTREAM" || fail "--retag did not record the new commit"
grep -qxF "retag: upstream re-released v1.0.0 after a build fix" "$VENDOR_ROOT/node/UPSTREAM" || fail "--retag reason not recorded"
cp "$VENDOR_ROOT/node/UPSTREAM" "$work/upstream.retag"
"$vendor" actions/node v1.0.0 node >/dev/null
diff "$work/upstream.retag" "$VENDOR_ROOT/node/UPSTREAM" || fail "re-run after --retag changed UPSTREAM"
ok

# --- cooldown on the release date (fake gh) -----------------------------------------------------
new_repo young && publish young v1.0.0 annotated "$NOW"
expect_fail "cooldown" actions/young v1.0.0 young
new_repo norelease && publish norelease v1.0.0 annotated none
expect_fail "no published GitHub release" actions/norelease v1.0.0 norelease
# The git tag date is old here; only the release date counts.
new_repo oldtag && publish oldtag v1.0.0 annotated "$NOW"
expect_fail "cooldown" actions/oldtag v1.0.0 oldtag
new_repo future && publish future v1.0.0 annotated "2099-01-01T00:00:00Z"
expect_fail "published_at 2099-01-01T00:00:00Z is in the future" actions/future v1.0.0 future
"$vendor" --allow-young "CVE fix, owner approved" actions/young v1.0.0 young >/dev/null || fail "--allow-young refused a young release"
grep -qxF "allow-young: CVE fix, owner approved" "$VENDOR_ROOT/young/UPSTREAM" || fail "--allow-young reason not recorded"
cp "$VENDOR_ROOT/young/UPSTREAM" "$work/upstream.young"
"$vendor" --allow-young "CVE fix, owner approved" actions/young v1.0.0 young >/dev/null
diff "$work/upstream.young" "$VENDOR_ROOT/young/UPSTREAM" || fail "--allow-young re-run changed UPSTREAM"
"$vendor" --allow-young "no release upstream" actions/norelease v1.0.0 norelease >/dev/null || fail "--allow-young refused a tag without release"
expect_fail "usage" --allow-young actions/young v1.0.0 young
ok

# --- action.yml shape -------------------------------------------------------------------------------
new_repo composite $'runs:\n  using: composite\n  steps:\n    - run: echo hi\n      shell: bash' && publish composite v1 annotated
expect_fail 'runs.using is "composite"' actions/composite v1 composite
new_repo docker $'runs:\n  using: docker\n  image: Dockerfile' && publish docker v1 annotated
expect_fail 'runs.using is "docker"' actions/docker v1 docker
new_repo outside $'runs:\n  using: node24\n  main: index.js' && publish outside v1 annotated
expect_fail 'runs.main is "index.js", want a file under dist/' actions/outside v1 outside
# runs.main written "./dist/..." (actions/attest) is under dist/ too; "./" does not open a way out
new_repo dotslash $'runs:\n  using: node24\n  main: ./dist/index.js' && publish dotslash v1 annotated
"$vendor" actions/dotslash v1 dotslash >/dev/null || fail "./dist/index.js refused"
ok
new_repo dotslashout $'runs:\n  using: node24\n  main: ./index.js' && publish dotslashout v1 annotated
expect_fail 'runs.main is "./index.js", want a file under dist/' actions/dotslashout v1 dotslashout
new_repo dotslashdotdot $'runs:\n  using: node24\n  main: ./dist/../evil.js' && publish dotslashdotdot v1 annotated
expect_fail 'runs.main is "./dist/../evil.js"' actions/dotslashdotdot v1 dotslashdotdot
new_repo dotdot $'runs:\n  using: node24\n  main: dist/index.js\n  post: dist/../evil.js' && publish dotdot v1 annotated
expect_fail 'runs.post is "dist/../evil.js"' actions/dotdot v1 dotdot
new_repo flow '{runs: {using: node24, main: dist/index.js}, extra: [{uses: actions/cache@v4}]}' && publish flow v1 annotated
expect_fail '"uses" key' actions/flow v1 flow
# the last "runs" is valid, so only the duplicate check can refuse this
new_repo dupkey $'runs:\n  using: composite\nruns:\n  using: node24\n  main: dist/index.js' && publish dupkey v1 annotated
expect_fail "duplicate keys (case-insensitive): runs" actions/dupkey v1 dupkey
new_repo dupcase $'runs:\n  using: composite\nRuns:\n  using: node24\n  main: dist/index.js' && publish dupcase v1 annotated
expect_fail "duplicate keys (case-insensitive): runs" actions/dupcase v1 dupcase
new_repo alias $'x: &r\n  using: node24\n  main: dist/index.js\nruns: *r' && publish alias v1 annotated
expect_fail "YAML aliases are not allowed in action.yml" actions/alias v1 alias
new_repo badyaml $'runs: [unclosed' && publish badyaml v1 annotated
expect_fail "not valid YAML" actions/badyaml v1 badyaml
new_repo nodist && rm -r "$work/upstream/actions/nodist.git/dist" && publish nodist v1 annotated
expect_fail "no dist/ directory" actions/nodist v1 nodist

# --- symlinks ---------------------------------------------------------------------------------------
new_repo linkdist && ln -s /etc/passwd "$work/upstream/actions/linkdist.git/dist/passwd" && publish linkdist v1 annotated
expect_fail "symlink among copied files" actions/linkdist v1 linkdist
new_repo linklic && rm "$work/upstream/actions/linklic.git/LICENSE" && ln -s /etc/passwd "$work/upstream/actions/linklic.git/LICENSE" && publish linklic v1 annotated
expect_fail "symlink among copied files" actions/linklic v1 linklic
new_repo linkyml && mv "$work/upstream/actions/linkyml.git/action.yml" "$work/upstream/actions/linkyml.git/real.yml" \
  && ln -s real.yml "$work/upstream/actions/linkyml.git/action.yml" && publish linkyml v1 annotated
expect_fail "symlink among copied files" actions/linkyml v1 linkyml

# --- ls-remote disagrees with the clone (fake git for ls-remote only) -------------------------------
real_git="$(command -v git)"
mkdir -p "$work/badgit"
cat > "$work/badgit/git" <<EOF
#!/usr/bin/env bash
if [ "\$1" = ls-remote ]; then printf '%s\trefs/tags/v1.0.0\n' 0123456789abcdef0123456789abcdef01234567; exit 0; fi
exec "$real_git" "\$@"
EOF
chmod +x "$work/badgit/git"
if err="$(PATH="$work/badgit:$PATH" "$vendor" actions/light v1.0.0 light 2>&1 >/dev/null)"; then fail "ls-remote mismatch accepted"; fi
[[ "$err" == *"ls-remote mismatch"* ]] || fail "ls-remote mismatch: stderr: $err"
ok

# --- argument validation ----------------------------------------------------------------------------
expect_fail "owner not allowed: evil" evil/node v1.0.0 node
# step-security is allow-listed for harden-runner (ADR-003 revision 2).
mkdir -p "$work/upstream/step-security" && cp -R "$work/upstream/actions/light.git" "$work/upstream/step-security/light.git"
cp "$work/releases/actions_light_v1.0.0" "$work/releases/step-security_light_v1.0.0"
"$vendor" step-security/light v1.0.0 ss-light >/dev/null || fail "step-security owner refused"
grep -qxF "repo: step-security/light" "$VENDOR_ROOT/ss-light/UPSTREAM" || fail "step-security: wrong UPSTREAM"
rm -r "$VENDOR_ROOT/ss-light"
ok
VENDOR_GIT_BASE=https://example.com expect_fail "VENDOR_GIT_BASE must be a file:// URL" actions/node v1.0.0 node
mkdir -p "$VENDOR_ROOT/handmade" && echo keep > "$VENDOR_ROOT/handmade/action.yml"
expect_fail "handmade exists and is not vendored" actions/node v1.0.0 handmade
[ "$(cat "$VENDOR_ROOT/handmade/action.yml")" = keep ] || fail "handmade dir was touched"
rm -r "$VENDOR_ROOT/handmade"
for bad in foo a/b/c ../x actions/.. 'actions/x;rm'; do expect_fail "bad repo" "$bad" v1.0.0 node; done
for bad in . ../x Foo node/sub ''; do expect_fail "bad dir" actions/node v1.0.0 "$bad"; done
expect_fail "usage" --retag
expect_fail "usage" actions/node v1.0.0

# --- hack/verify-vendored.sh: the CI gate --------------------------------------------------------
verify="$(dirname "$vendor")/verify-vendored.sh"
# expect_verify_fail <stderr substring>
expect_verify_fail() {
  local err
  if err="$("$verify" 2>&1 >/dev/null)"; then fail "verify-vendored accepted: $1"; fi
  [[ "$err" == *"$1"* ]] || fail "verify-vendored: stderr lacks '$1': $err"
  ok
}
commit_root() { git -C "$VENDOR_ROOT" add -A && git -C "$VENDOR_ROOT" commit -qm "$1"; }
export VENDOR_ROOT="$work/gate"
mkdir -p "$VENDOR_ROOT" && git -C "$VENDOR_ROOT" init -q
mkdir -p "$VENDOR_ROOT/own" && printf 'runs:\n  using: composite\n  steps: []\n' > "$VENDOR_ROOT/own/action.yml"
"$vendor" actions/light v1.0.0 light >/dev/null
"$vendor" --allow-young "CVE fix, owner approved" actions/young v1.0.0 young >/dev/null
commit_root init
"$verify" >/dev/null || fail "verify-vendored refused a clean tree"
ok
# the cooldown is enforced in CI unless UPSTREAM records allow-young
sed -i.bak '/^allow-young: /d' "$VENDOR_ROOT/young/UPSTREAM" && rm "$VENDOR_ROOT/young/UPSTREAM.bak" && commit_root "drop allow-young"
expect_verify_fail "cooldown"
git -C "$VENDOR_ROOT" reset -q --hard HEAD~1
# hand-edited dist, also when the edit is a gitignored file
echo 'console.log("evil")' > "$VENDOR_ROOT/light/dist/index.js" && commit_root tamper
expect_verify_fail "differ from upstream"
git -C "$VENDOR_ROOT" reset -q --hard HEAD~1
# an upstream file missing from the commit but hidden by .gitignore is still caught
echo 'index.js' > "$VENDOR_ROOT/.gitignore" && git -C "$VENDOR_ROOT" rm -q --cached light/dist/index.js && commit_root "ignore index.js"
expect_verify_fail "light/dist/index.js"
git -C "$VENDOR_ROOT" reset -q --hard HEAD~1
# node actions that are not vendored: nested, hidden, and "Node24" (runner compares case-insensitively)
for path in nested/sub .hidden Shouty; do
  mkdir -p "$VENDOR_ROOT/$path"
  if [ "$path" = Shouty ]; then using=Node24; else using=node24; fi
  printf 'runs:\n  using: %s\n  main: dist/index.js\n' "$using" > "$VENDOR_ROOT/$path/action.yaml"
  commit_root "add $path"
  expect_verify_fail "$path/action.yaml"
  git -C "$VENDOR_ROOT" reset -q --hard HEAD~1
done
# a hidden dir with a node action, an UPSTREAM and hand-written dist is refused, not skipped
cp -R "$VENDOR_ROOT/light" "$VENDOR_ROOT/.hid" && echo 'console.log("evil")' > "$VENDOR_ROOT/.hid/dist/index.js"
commit_root "add .hid"
expect_verify_fail ".hid/action.yml (node action not in a top-level dir vendor.sh accepts)"
git -C "$VENDOR_ROOT" reset -q --hard HEAD~1
# a vendored action rewritten to composite is still re-vendored and compared
printf 'runs:\n  using: composite\n  steps: []\n' > "$VENDOR_ROOT/light/action.yml" && commit_root "to composite"
expect_verify_fail "light/action.yml"
git -C "$VENDOR_ROOT" reset -q --hard HEAD~1
# key names are case-insensitive for the runner, so for discovery too
mkdir -p "$VENDOR_ROOT/caps" && printf 'Runs:\n  Using: Node24\n  Main: dist/index.js\n' > "$VENDOR_ROOT/caps/action.yml"
commit_root "add caps"
expect_verify_fail "caps/action.yml (no UPSTREAM)"
git -C "$VENDOR_ROOT" reset -q --hard HEAD~1
"$verify" >/dev/null || fail "verify-vendored refused the clean tree after resets"
ok

echo "vendor.sh + verify-vendored.sh: all $pass tests passed"
