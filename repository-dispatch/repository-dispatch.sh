#!/usr/bin/env bash
# Validates client-payload as a JSON object, builds the dispatch body with jq and POSTs it.
set -euo pipefail

[[ "$REPOSITORY" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || { echo "::error::repository must be owner/name, got '$REPOSITORY'"; exit 1; }
[[ -n "$EVENT_TYPE" ]] || { echo "::error::event-type is required"; exit 1; }

# Payload goes through stdin, not argv: it can be large (e.g. a base64 SBOM).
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
