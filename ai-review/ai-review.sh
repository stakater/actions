#!/usr/bin/env bash
# Runs PR-Agent on the event's pull request. The container gets the event payload and nothing else
# from the runner: no workspace, so no pull-request code. Secrets are passed by name, never on the
# command line.
set -euo pipefail

# pragent/pr-agent:0.51.0-github_action (released 2026-11-30), index digest.
image=docker.io/pragent/pr-agent@sha256:94c7134dc1d6addde4e3d62738d6076996e3cf0ef561fc5e15eb72d46667e2dd

die() { echo "::error::$*" >&2; exit 1; }
positive() { [[ "$2" =~ ^[1-9][0-9]*$ ]] || die "input $1 must be a positive integer, got '$2'"; }

[[ -n "$API_KEY" ]] || die "input api-key is empty (is the secret set, and does this event get secrets?)"
[[ -n "$TOKEN" ]] || die "input token is empty"
echo "::add-mask::${API_KEY}"
echo "::add-mask::${TOKEN}"
[[ "$GITHUB_EVENT_NAME" == pull_request || "$GITHUB_EVENT_NAME" == pull_request_target ]] \
  || die "ai-review runs on pull_request or pull_request_target events, not '$GITHUB_EVENT_NAME'"
positive max-model-tokens "$MAX_MODEL_TOKENS"
positive max-findings "$MAX_FINDINGS"

fallbacks=()
while IFS= read -r m; do [[ -z "$m" ]] || fallbacks+=("$m"); done <<<"$FALLBACK_MODELS"
for m in "$MODEL" "${fallbacks[@]}"; do
  [[ "$m" == openrouter/* ]] || die "model must start with openrouter/, got '$m'"
done
action="$(jq -r '.action // empty' "$GITHUB_EVENT_PATH")"
[[ -n "$action" ]] || die "the event payload has no action"

export OPENROUTER__KEY="$API_KEY" GITHUB_TOKEN="$TOKEN"
export CONFIG__MODEL="$MODEL" CONFIG__CUSTOM_MODEL_MAX_TOKENS="$MAX_MODEL_TOKENS"
CONFIG__FALLBACK_MODELS="$(jq -cn '$ARGS.positional' --args "${fallbacks[@]}")"
# PR-Agent skips an event action that is not listed, and still succeeds.
GITHUB_ACTION_CONFIG__PR_ACTIONS="$(jq -cn --arg a "$action" '[$a]')"
export CONFIG__FALLBACK_MODELS GITHUB_ACTION_CONFIG__PR_ACTIONS
export GITHUB_ACTION_CONFIG__AUTO_REVIEW=true GITHUB_ACTION_CONFIG__AUTO_IMPROVE=false
export GITHUB_ACTION_CONFIG__AUTO_DESCRIBE=false GITHUB_ACTION_CONFIG__ENABLE_OUTPUT=false
export PR_REVIEWER__ENABLE_REVIEW_LABELS_EFFORT=false PR_REVIEWER__ENABLE_REVIEW_LABELS_SECURITY=false
export PR_REVIEWER__NUM_MAX_FINDINGS="$MAX_FINDINGS" PR_REVIEWER__EXTRA_INSTRUCTIONS="$INSTRUCTIONS"

args=(run --rm --mount "type=bind,source=${GITHUB_EVENT_PATH},target=/event.json,readonly" -e GITHUB_EVENT_PATH=/event.json)
for name in GITHUB_ACTIONS GITHUB_EVENT_NAME GITHUB_REPOSITORY GITHUB_RUN_ID GITHUB_TOKEN OPENROUTER__KEY \
  CONFIG__MODEL CONFIG__FALLBACK_MODELS CONFIG__CUSTOM_MODEL_MAX_TOKENS \
  GITHUB_ACTION_CONFIG__PR_ACTIONS GITHUB_ACTION_CONFIG__AUTO_REVIEW GITHUB_ACTION_CONFIG__AUTO_IMPROVE \
  GITHUB_ACTION_CONFIG__AUTO_DESCRIBE GITHUB_ACTION_CONFIG__ENABLE_OUTPUT \
  PR_REVIEWER__ENABLE_REVIEW_LABELS_EFFORT PR_REVIEWER__ENABLE_REVIEW_LABELS_SECURITY \
  PR_REVIEWER__NUM_MAX_FINDINGS PR_REVIEWER__EXTRA_INSTRUCTIONS; do
  args+=(-e "$name")
done
docker "${args[@]}" "$image"
