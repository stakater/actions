#!/usr/bin/env bash
# Validates client-payload as a JSON object, builds the dispatch body with jq and POSTs it.
set -euo pipefail

[[ "$DRY_RUN" == "true" || "$DRY_RUN" == "false" ]] ||
  { echo "::error::input dry-run must be true or false, got '$DRY_RUN'"; exit 1; }

[[ "$REPOSITORY" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || { echo "::error::repository must be owner/name, got '$REPOSITORY'"; exit 1; }
[[ -n "$EVENT_TYPE" ]] || { echo "::error::event-type is required"; exit 1; }

# jq reads the payload from stdin rather than argv. The input itself still reaches this step
# through an environment variable, which Linux caps at 128 KiB per variable.
body=$(printf '%s' "$CLIENT_PAYLOAD" | jq -ce --arg e "$EVENT_TYPE" \
  'if type == "object" then {event_type: $e, client_payload: .} else error("client-payload must be a JSON object") end') ||
  { echo "::error::client-payload is not a valid JSON object"; exit 1; }

if [[ "$DRY_RUN" == "true" ]]; then
  echo "Dry run: would POST to repos/${REPOSITORY}/dispatches:"
  printf '%s\n' "$body"
  exit 0
fi

printf '%s' "$body" | gh api --method POST "repos/${REPOSITORY}/dispatches" --input - >/dev/null
echo "Dispatched '${EVENT_TYPE}' to ${REPOSITORY}"
