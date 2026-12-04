#!/usr/bin/env bash
# Builds an action-slack compatible message from the run context and posts it to WEBHOOK_URL.
set -euo pipefail

: "${WEBHOOK_URL:?webhook-url is required}"
echo "::add-mask::${WEBHOOK_URL}"

if [[ "$STATUS" == "custom" ]]; then
  [[ -n "${CUSTOM_PAYLOAD:-}" ]] || { echo "::error::status is custom but custom-payload is empty"; exit 1; }
  payload=$(printf '%s' "$CUSTOM_PAYLOAD" | jq -ce 'if type == "object" then . else error("custom-payload must be a JSON object") end') ||
    { echo "::error::custom-payload is not a strict JSON object (JavaScript object literals are not supported)"; exit 1; }
else
  case "$STATUS" in
    success) color=good; text=':white_check_mark: Succeeded GitHub Actions' ;;
    failure) color=danger; text=':no_entry: Failed GitHub Actions' ;;
    cancelled) color=warning; text=':warning: Canceled GitHub Actions' ;;
    *) echo "::error::unknown status '$STATUS' (want success, failure, cancelled or custom)"; exit 1 ;;
  esac

  repo_url="${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY}"
  run_url="${repo_url}/actions/runs/${GITHUB_RUN_ID}"
  sha="${GITHUB_SHA}"

  # Commit message and author: API when a token is given, else the event payload.
  message="" author=""
  if [[ -n "${GH_TOKEN:-}" ]] && commit_json=$(gh api "repos/${GITHUB_REPOSITORY}/commits/${sha}" 2>/dev/null); then
    message=$(jq -r '.commit.message' <<<"$commit_json")
    author=$(jq -r '"\(.commit.author.name)<\(.commit.author.email)>"' <<<"$commit_json")
  elif [[ -f "${GITHUB_EVENT_PATH:-}" ]]; then
    message=$(jq -r '.head_commit.message // .pull_request.title // ""' "$GITHUB_EVENT_PATH")
    author=$(jq -r '(.head_commit.author | select(. != null) | "\(.name)<\(.email)>") // .sender.login // ""' "$GITHUB_EVENT_PATH")
  fi
  message="${message%%$'\n'*}"

  [[ "$FIELDS" == "all" ]] && FIELDS="repo,message,commit,author,action,eventName,ref,workflow"
  fields_json='[]'
  IFS=',' read -ra names <<<"$FIELDS"
  for name in "${names[@]}"; do
    name="${name// /}"
    case "$name" in
      repo) value="<${repo_url}|${GITHUB_REPOSITORY}>" ;;
      message) value="<${repo_url}/commit/${sha}|${message}>" ;;
      commit) value="<${repo_url}/commit/${sha}|${sha:0:8}>" ;;
      author) value="$author" ;;
      action) value="<${repo_url}/commit/${sha}/checks|action>" ;;
      eventName) value="$GITHUB_EVENT_NAME" ;;
      ref) value="$GITHUB_REF" ;;
      workflow) value="<${run_url}|${GITHUB_WORKFLOW}>" ;;
      "") continue ;;
      *) echo "::warning::unsupported field '$name' ignored"; continue ;;
    esac
    fields_json=$(jq -c --arg t "$name" --arg v "$value" '. + [{title: $t, value: $v, short: true}]' <<<"$fields_json")
  done

  payload=$(jq -cn --arg text "$text" --arg color "$color" --argjson fields "$fields_json" \
    '{text: $text, attachments: [{color: $color, author_name: "GitHub Actions", fields: $fields}]}')
fi

# The URL goes to curl on stdin (config), never on the command line.
printf 'url = "%s"\n' "$WEBHOOK_URL" |
  curl -sS --fail-with-body --retry 3 -X POST -H 'Content-Type: application/json' --data-binary "$payload" -K -; echo
echo "Slack notification sent (status: ${STATUS})"
