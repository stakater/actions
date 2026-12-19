#!/usr/bin/env bash
# Runs check.sh against the fixtures in this directory: the good files pass, each rule fails
# shellcheck disable=SC2016 # expected output lines contain literal ${ARG} text; nothing should expand
# on its own bad fixture with the expected line, the baseline turns findings into KNOWN,
# reports FIXED and BAD entries, and every refusal fails for its stated reason.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
check="${here}/../check.sh"
cd "$here"
out="$(mktemp)"
export GITHUB_OUTPUT
GITHUB_OUTPUT="$(mktemp)"
trap 'rm -f "$out" "$GITHUB_OUTPUT"' EXIT
APPROVED=$'ghcr.io/stakater/ubi\nregistry.redhat.io\n\n  docker.io/library/debian  '

run() { # GLOB BASELINE [APPROVED]
  : > "$GITHUB_OUTPUT"
  IN_GLOB="$1" IN_BASELINE="$2" IN_APPROVED_REGISTRIES="${3-$APPROVED}" "$check" > "$out" 2>&1
}
findings() { sed -n 's/^findings=//p' "$GITHUB_OUTPUT"; }
has() { grep -qxF -- "$1" "$out" || { echo "FAIL: missing line '$1' in:"; cat "$out"; exit 1; }; }
hasnt() { ! grep -qF -- "$1" "$out" || { echo "FAIL: unexpected '$1' in:"; cat "$out"; exit 1; }; }
count() { # PREFIX WANT
  local got; got="$(grep -c "^$1 " "$out" || true)"
  [[ "$got" == "$2" ]] || { echo "FAIL: $got '$1' lines, want $2:"; cat "$out"; exit 1; }
}
ok() { # name -- run args
  local name="$1"; shift
  run "$@" || { echo "FAIL ${name}: exit $?"; cat "$out"; exit 1; }
  echo "ok   ${name}"; sed 's/^/     /' "$out"
}
fails() { # name exit reason -- run args
  local name="$1" want_rc="$2" reason="$3" rc=0; shift 3
  run "$@" || rc=$?
  [[ "$rc" == "$want_rc" ]] || { echo "FAIL ${name}: exit $rc, want $want_rc"; cat "$out"; exit 1; }
  grep -qF -- "$reason" "$out" || { echo "FAIL ${name}: no '${reason}' in:"; cat "$out"; exit 1; }
  echo "ok   ${name}: ${reason}"
}
D=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa

# --- good ---------------------------------------------------------------------------------
ok "good files pass" 'good/Dockerfile*' ""
count NEW 0; count KNOWN 0; count FIXED 0
has "check-dockerfile: 2 files checked, 0 new, 0 known, 0 fixed, 0 bad baseline entries"
[[ "$(findings)" == 0 ]] || { echo "FAIL: findings output '$(findings)'"; exit 1; }

# --- each rule on its own fixture ---------------------------------------------------------
fails "bad files fail" 1 "check-dockerfile: 8 files checked, 20 new, 0 known, 0 fixed, 0 bad baseline entries" 'bad/*.Dockerfile' ""
[[ "$(findings)" == 20 ]] || { echo "FAIL: findings output '$(findings)', want 20"; cat "$out"; exit 1; }
count NEW 20; count KNOWN 0; count FIXED 0
sed 's/^/     /' "$out"
# from-digest: Docker Hub implicit names
has "NEW bad/digest.Dockerfile: from-digest: FROM debian:bookworm-slim: not pinned by digest (image@sha256:...) (line 2)"
has "NEW bad/digest.Dockerfile: from-digest: FROM curlimages/curl:8.23.0: not pinned by digest (image@sha256:...) (line 3)"
has "NEW bad/digest.Dockerfile: from-registry: FROM curlimages/curl:8.23.0: docker.io/curlimages/curl is not under an approved registry (line 3)"
hasnt "docker.io/library/debian is not under"
# from-registry: a prefix is not a substring match
has "NEW bad/registry.Dockerfile: from-registry: FROM ghcr.io/stakater/other/app:1.0@sha256:$D: ghcr.io/stakater/other/app is not under an approved registry (line 2)"
has "NEW bad/registry.Dockerfile: from-registry: FROM quay.io/example/app:1.0@sha256:$D: quay.io/example/app is not under an approved registry (line 3)"
hasnt "bad/registry.Dockerfile: from-digest"
# no-latest
has "NEW bad/latest.Dockerfile: no-latest: FROM ghcr.io/stakater/ubi/base:latest@sha256:$D: tag latest (line 1)"
hasnt "bad/latest.Dockerfile: from-digest: FROM ghcr.io/stakater/ubi/base:latest@"
has "NEW bad/latest.Dockerfile: from-digest: FROM ghcr.io/stakater/ubi/base: not pinned by digest (image@sha256:...) (line 2)"
has "NEW bad/latest.Dockerfile: no-latest: FROM ghcr.io/stakater/ubi/base: no tag and no digest (line 2)"
has "NEW bad/latest.Dockerfile: from-digest: FROM ghcr.io/stakater/ubi/base:latest: not pinned by digest (image@sha256:...) (line 3)"
has "NEW bad/latest.Dockerfile: no-latest: FROM ghcr.io/stakater/ubi/base:latest: tag latest (line 3)"
# ARG without a default
has 'NEW bad/arg.Dockerfile: from-digest: FROM ghcr.io/stakater/ubi/app:${APP_VERSION}: ARG APP_VERSION has no default in this file, so the image cannot be checked; pin it by digest (line 4)'
has "NEW bad/arg.Dockerfile: from-registry: FROM \$REGISTRY/ubi/base:9.4@sha256:$D: the registry cannot be resolved: ARG REGISTRY has no default in this file (line 5)"
hasnt 'bad/arg.Dockerfile: from-digest: FROM $REGISTRY'
# user
has "NEW bad/user.Dockerfile: user: the final stage sets no USER, so it runs as root (line 4)"
has "NEW bad/user-root.Dockerfile: user: the final stage runs as root (USER root) (line 3)"
has "NEW bad/user-zero.Dockerfile: user: the final stage runs as root (USER 0:0, inherited from stage base) (line 2)"
# no-pipe-to-shell: plain, continuation, sudo, exec form, heredoc; 'echo | sh -c' is not a download
has "NEW bad/pipe.Dockerfile: no-pipe-to-shell: RUN pipes a download into a shell: curl -sSL https://get.example.com/install.sh | sh (line 2)"
has "NEW bad/pipe.Dockerfile: no-pipe-to-shell: RUN pipes a download into a shell: wget -qO- https://example.com/setup | bash (line 3)"
has "NEW bad/pipe.Dockerfile: no-pipe-to-shell: RUN pipes a download into a shell: curl -fsSL https://example.com/x | sudo -E sh (line 5)"
has "NEW bad/pipe.Dockerfile: no-pipe-to-shell: RUN pipes a download into a shell: wget -O- https://example.com/y | sh (line 6)"
has "NEW bad/pipe.Dockerfile: no-pipe-to-shell: RUN pipes a download into a shell: curl https://example.com/z | zsh (line 7)"
hasnt "echo ok"
# annotations point at the file and line
has "::error file=bad/user.Dockerfile,line=4,title=check-dockerfile user::the final stage sets no USER, so it runs as root"

# --- from-registry is off with an empty list -----------------------------------------------
fails "empty approved-registries turns from-registry off" 1 "8 files checked, 16 new" 'bad/*.Dockerfile' "" ""
count NEW 16
hasnt "from-registry"

# --- baseline -----------------------------------------------------------------------------
fails "baseline: listed file is KNOWN" 1 "8 files checked, 19 new, 1 known, 0 fixed, 0 bad baseline entries" 'bad/*.Dockerfile' baselines/known.txt
has "KNOWN bad/user.Dockerfile: user: the final stage sets no USER, so it runs as root (line 4)"
hasnt "NEW bad/user.Dockerfile"
hasnt "::error file=bad/user.Dockerfile"
[[ "$(findings)" == 19 ]] || { echo "FAIL: findings output '$(findings)', want 19"; exit 1; }
ok "baseline: only the listed file, nothing new" 'bad/user.Dockerfile' baselines/known.txt
has "check-dockerfile: 1 files checked, 0 new, 1 known, 0 fixed, 0 bad baseline entries"
[[ "$(findings)" == 0 ]]
fails "baseline: a listed file without findings is FIXED" 1 "FIXED good/Dockerfile: no findings; delete its baseline entry so the list only shrinks" 'good/Dockerfile*' baselines/fixed.txt
has "check-dockerfile: 2 files checked, 0 new, 0 known, 1 fixed, 0 bad baseline entries"
fails "baseline: a listed file the globs did not match is FIXED" 1 "FIXED bad/user.Dockerfile: not matched by the glob; delete its baseline entry" 'good/Dockerfile*' baselines/known.txt
fails "baseline: an entry without a reason is BAD" 1 "BAD baseline baselines/no-reason.txt:1: 'bad/user.Dockerfile' has no reason; write '<path> # <why, and the story that removes it>'" 'bad/user.Dockerfile' baselines/no-reason.txt
has "check-dockerfile: 1 files checked, 1 new, 0 known, 0 fixed, 1 bad baseline entries"
fails "baseline: a duplicate path is BAD" 1 "BAD baseline baselines/duplicate.txt:2: 'bad/user.Dockerfile' is listed twice" 'bad/user.Dockerfile' baselines/duplicate.txt
has "KNOWN bad/user.Dockerfile: user: the final stage sets no USER, so it runs as root (line 4)"
fails "baseline: a missing file fails" 2 "baseline file 'baselines/missing.txt' not found" 'good/Dockerfile*' baselines/missing.txt

# --- refusals -----------------------------------------------------------------------------
fails "no match" 2 "no Dockerfile matched the glob(s): nothing/Dockerfile*" 'nothing/Dockerfile*' ""
fails "empty glob" 2 "input glob is empty" '  ' ""
echo "all check-dockerfile cases passed"
