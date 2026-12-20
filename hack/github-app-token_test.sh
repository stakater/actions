#!/usr/bin/env bash
# Unit test for github-app-token/github-app-token.sh against a local fake GitHub API
# (ADR-007: no real service). The fake verifies the JWT signature with the app's public
# key, so a wrong key is refused the way GitHub refuses it.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
script="$root/github-app-token/github-app-token.sh"
tmp="$(mktemp -d)"
fail=0

openssl genrsa -out "$tmp/app.pem" 2048 2>/dev/null
openssl rsa -in "$tmp/app.pem" -pubout -out "$tmp/app.pub" 2>/dev/null
openssl genrsa -out "$tmp/other.pem" 2048 2>/dev/null

# Fake API (github-app-token/testdata/fake-api.py): every call must carry a JWT signed by
# app.pem with iss=12345; it records each token request body for the assertions below.
python3 "$root/github-app-token/testdata/fake-api.py" "$tmp/app.pub" "$tmp/requests.log" >"$tmp/port" &
fake=$!
trap 'kill "$fake" 2>/dev/null; rm -rf "$tmp"' EXIT
for _ in $(seq 50); do [[ -s "$tmp/port" ]] && break; sleep 0.1; done
api="http://127.0.0.1:$(cat "$tmp/port")"

# run <key file> [VAR=value...]: runs the script with defaults for a repository acme/app.
run() {
  local key="$1"; shift
  : >"$tmp/out"; : >"$tmp/requests.log"
  env APP_ID=12345 PRIVATE_KEY="$(cat "$key")" OWNER="" REPOSITORIES="" PERMISSION_CONTENTS="" \
    GITHUB_REPOSITORY=acme/app GITHUB_REPOSITORY_OWNER=acme API_URL="$api" GITHUB_OUTPUT="$tmp/out" \
    "$@" bash "$script" >"$tmp/log" 2>&1
}
ok() { # description
  grep -qx 'token=ghs_FAKEtoken0123456789' "$tmp/out" || { echo "FAIL: $1: no token output: $(cat "$tmp/log")"; fail=1; }
  grep -qx '::add-mask::ghs_FAKEtoken0123456789' "$tmp/log" || { echo "FAIL: $1: token not masked"; fail=1; }
  if grep -q 'BEGIN' "$tmp/log"; then echo "FAIL: $1: private key in the log"; fail=1; fi
}
body_has() { grep -qF "$1" "$tmp/requests.log" || { echo "FAIL: request body lacks $1: $(cat "$tmp/requests.log")"; fail=1; }; }
body_lacks() { if grep -qF "$1" "$tmp/requests.log"; then echo "FAIL: request body has $1: $(cat "$tmp/requests.log")"; fail=1; fi; }
refused() { # description reason
  if [[ -s "$tmp/out" ]] && grep -q '^token=' "$tmp/out"; then echo "FAIL: $1: produced a token"; fail=1; return; fi
  grep -qF "$2" "$tmp/log" || { echo "FAIL: $1: wrong reason, want '$2': $(cat "$tmp/log")"; fail=1; }
}

# Default: the calling repository only.
if run "$tmp/app.pem"; then ok "default"; else echo "FAIL: default failed: $(cat "$tmp/log")"; fail=1; fi
body_has '"repositories":["app"]'
body_lacks '"permissions"'

# permission-contents limits the token; explicit owner + repositories (multi-line, as callers use it).
if run "$tmp/app.pem" PERMISSION_CONTENTS=write OWNER=acme REPOSITORIES=$'app\n  lib\n'; then ok "permission"; else echo "FAIL: permission failed: $(cat "$tmp/log")"; fail=1; fi
body_has '"repositories":["app","lib"]'
body_has '"permissions":{"contents":"write"}'

# Owner without repositories: every repository of the installation (upstream behaviour).
if run "$tmp/app.pem" OWNER=acme; then ok "owner only"; else echo "FAIL: owner only failed: $(cat "$tmp/log")"; fail=1; fi
body_lacks '"repositories"'

# Negative cases, each for its reason.
run "$tmp/other.pem" || true;                         refused "wrong key" "GitHub refused the app's JWT (HTTP 401)"
printf 'not a key' >"$tmp/junk.pem"
run "$tmp/junk.pem" || true;                          refused "junk key" "private-key is not a valid PEM private key"
run "$tmp/app.pem" APP_ID='12;id' || true;            refused "bad app id" "app-id must be"
run "$tmp/app.pem" REPOSITORIES='nope' || true;       refused "not installed" "is not installed on acme/nope (HTTP 404)"
run "$tmp/app.pem" REPOSITORIES='../x' || true;       refused "bad repo name" "not a repository name"
run "$tmp/app.pem" PERMISSION_CONTENTS=admin || true; refused "bad permission" "permission-contents must be read or write"
run "$tmp/app.pem" PRIVATE_KEY="" || true;            refused "no key" "private-key is required"

[[ "$fail" == 0 ]] && echo "ok: github-app-token.sh mints a masked, scoped token and refuses bad keys, ids, repositories and permissions for the stated reason"
exit "$fail"
