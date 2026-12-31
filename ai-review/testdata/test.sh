#!/usr/bin/env bash
# Runs ai-review.sh against the docker stub in this directory: what reaches the container and how,
# and that every rejected input fails with its reason before a container starts.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export PATH="${here}:${PATH}" DOCKER_LOG="$tmp/args" DOCKER_ENV="$tmp/env" GITHUB_EVENT_PATH="$tmp/event.json"
export GITHUB_ACTIONS=true GITHUB_REPOSITORY=acme/app GITHUB_RUN_ID=42
echo '{"action":"labeled","pull_request":{"number":7}}' > "$GITHUB_EVENT_PATH"
out="$tmp/out"
instructions=$'Report bugs first.\nSay "why", not $HOME.'

run() { # [NAME=value ...] overrides of the valid inputs
  rm -f "$DOCKER_LOG" "$DOCKER_ENV"
  env GITHUB_EVENT_NAME=pull_request_target TOKEN=test-token API_KEY=test-key MODEL=openrouter/a/b:free \
    FALLBACK_MODELS=$'openrouter/c/d:free\n\nopenrouter/e/f' MAX_MODEL_TOKENS=200000 MAX_FINDINGS=10 \
    INSTRUCTIONS="$instructions" "$@" "${here}/../ai-review.sh" > "$out" 2>&1
}
fail() { echo "FAIL $1"; cat "$out"; exit 1; }
has() { grep -qxF -- "$2" "$1" || { echo "FAIL no line '$2' in:"; cat "$1"; exit 1; }; }
fails() { # name reason overrides...
  local name="$1" reason="$2"; shift 2
  if run "$@"; then fail "${name}: succeeded"; fi
  grep -qF -- "$reason" "$out" || fail "${name}: no '${reason}'"
  [[ ! -e "$DOCKER_LOG" ]] || fail "${name}: started a container"
  echo "ok   ${name}: ${reason}"
}

run || fail "valid run"
grep -qxE 'docker\.io/pragent/pr-agent@sha256:[0-9a-f]{64}' "$DOCKER_LOG" || fail "image not pinned by digest"
has "$DOCKER_ENV" 'GITHUB_ACTION_CONFIG__PR_ACTIONS=["labeled"]'
has "$DOCKER_ENV" 'CONFIG__MODEL=openrouter/a/b:free'
has "$DOCKER_ENV" 'CONFIG__FALLBACK_MODELS=["openrouter/c/d:free","openrouter/e/f"]'
has "$DOCKER_ENV" 'GITHUB_ACTION_CONFIG__AUTO_DESCRIBE=false'
[[ "$(cat "$DOCKER_ENV")" == *"PR_REVIEWER__EXTRA_INSTRUCTIONS=${instructions}"* ]] || fail "instructions changed"
if grep -q '<unset>' "$DOCKER_ENV"; then cat "$DOCKER_ENV"; fail "a variable was passed but not exported"; fi
echo "ok   settings reach the container unchanged, image by digest"

has "$DOCKER_ENV" 'GITHUB_TOKEN=test-token'
has "$DOCKER_ENV" 'OPENROUTER__KEY=test-key'
if grep -qE 'test-token|test-key' "$DOCKER_LOG"; then fail "a secret is on the command line"; fi
has "$out" '::add-mask::test-token'
has "$out" '::add-mask::test-key'
echo "ok   secrets are masked, passed by name, never on the command line"

[[ "$(grep -cE '^(-v|--volume|--mount)$' "$DOCKER_LOG")" == 1 ]] || fail "expected exactly one mount"
has "$DOCKER_LOG" "type=bind,source=${GITHUB_EVENT_PATH},target=/event.json,readonly"
echo "ok   only the event payload is mounted, read-only"

run FALLBACK_MODELS= || fail "no fallback models"
has "$DOCKER_ENV" 'CONFIG__FALLBACK_MODELS=[]'
echo "ok   no fallback models"

if run DOCKER_EXIT=3; then fail "a failing container passed"; fi
[[ -e "$DOCKER_LOG" ]] || fail "container not started"
echo "ok   a failing container fails the action"

fails "empty key" "input api-key is empty" API_KEY=
fails "empty token" "input token is empty" TOKEN=
fails "push event" "runs on pull_request or pull_request_target events, not 'push'" GITHUB_EVENT_NAME=push
fails "limit not a number" "input max-model-tokens must be a positive integer, got '200k'" MAX_MODEL_TOKENS=200k
fails "zero findings" "input max-findings must be a positive integer, got '0'" MAX_FINDINGS=0
fails "other gateway" "model must start with openrouter/, got 'gpt-4o'" MODEL=gpt-4o
fails "other gateway as a fallback" "model must start with openrouter/, got 'gpt-4o'" FALLBACK_MODELS=$'openrouter/c/d\ngpt-4o'
echo '{"pull_request":{"number":7}}' > "$GITHUB_EVENT_PATH"
fails "payload without an action" "the event payload has no action"
