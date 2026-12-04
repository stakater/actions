#!/usr/bin/env bash
# Test double for curl, installed as `curl` first on PATH. For a URL matching FAKE_URL_RE it
# exits FAKE_EXIT (network failure) or serves FAKE_BODY with HTTP 200; other URLs go to the real curl.
set -euo pipefail
args=("$@") out="" url=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    -o) out="$2" && shift ;;
    https://*) url="$1" ;;
  esac
  shift
done
if [[ "$url" =~ ${FAKE_URL_RE:?} ]]; then
  if [[ -n "${FAKE_EXIT:-}" ]]; then
    printf 000
    exit "$FAKE_EXIT"
  fi
  cp "${FAKE_BODY:?}" "$out"
  printf 200
  exit 0
fi
exec /usr/bin/curl "${args[@]}"
