#!/usr/bin/env bash
# docker login --password-stdin. Inputs come from env: REGISTRY, USERNAME, PASSWORD.
set -euo pipefail
fail() { echo "::error::docker-login: $*"; exit 1; }
[[ -n "${USERNAME:-}" ]] || fail "username is required"
[[ -n "${PASSWORD:-}" ]] || fail "password is required"
# ::add-mask:: masks one line only, so a multi-line password would leak its other lines.
[[ "$PASSWORD" != *$'\n'* && "$PASSWORD" != *$'\r'* ]] || fail "password must be a single line (it contains a newline)"
echo "::add-mask::$PASSWORD"
args=(login "--username=$USERNAME" --password-stdin)
if [[ -n "${REGISTRY:-}" ]]; then args+=(-- "$REGISTRY"); fi
printf '%s' "$PASSWORD" | docker "${args[@]}"
