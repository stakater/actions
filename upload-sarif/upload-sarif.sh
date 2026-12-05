#!/usr/bin/env bash
# Uploads one SARIF file to GitHub code scanning for GITHUB_SHA / GITHUB_REF, then waits for
# GitHub to process it (replaces github/codeql-action/upload-sarif for a single file).
# Env: SARIF_FILE, GH_TOKEN, GITHUB_REPOSITORY, GITHUB_SHA, GITHUB_REF.
# Test only: UPLOAD_SARIF_POLL_SECONDS (default 5), UPLOAD_SARIF_POLLS (default 24, about 2 minutes).
set -euo pipefail
fail() { echo "::error::$*"; exit 1; }
f="${SARIF_FILE:-}"
[ -n "$f" ] || fail "input sarif_file is empty"
[ -n "${GH_TOKEN:-}" ] || fail "input token is empty"
[ -f "$f" ] || fail "sarif_file not found: $f"
jq -e 'type == "object"' "$f" >/dev/null 2>&1 || fail "sarif_file is not a JSON object: $f"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
# The API takes the SARIF gzipped and base64-encoded; --rawfile keeps it off the command line.
gzip -c "$f" | base64 | tr -d '\n' > "$tmp/sarif.b64"
jq -n --arg sha "${GITHUB_SHA:?}" --arg ref "${GITHUB_REF:?}" --rawfile sarif "$tmp/sarif.b64" \
  '{commit_sha: $sha, ref: $ref, sarif: $sarif}' > "$tmp/body.json"
id="$(gh api --method POST "repos/${GITHUB_REPOSITORY:?}/code-scanning/sarifs" --input "$tmp/body.json" --jq .id)" \
  || fail "uploading $f to code scanning failed (the token needs security-events: write)"
echo "uploaded $f as SARIF upload $id for ${GITHUB_REF} at ${GITHUB_SHA}"

polls="${UPLOAD_SARIF_POLLS:-24}"
for ((i = 1; i <= polls; i++)); do
  st="$(gh api "repos/${GITHUB_REPOSITORY}/code-scanning/sarifs/${id}")" \
    || fail "could not read the processing status of SARIF upload $id"
  case "$(jq -r .processing_status <<<"$st")" in
    complete) echo "SARIF upload $id processed"; exit 0 ;;
    failed) fail "SARIF processing failed: $(jq -c '.errors // []' <<<"$st")" ;;
  esac
  [ "$i" -eq "$polls" ] || sleep "${UPLOAD_SARIF_POLL_SECONDS:-5}"
done
# As upstream: a slow backend is not the caller's failure.
echo "::warning::SARIF upload $id is still being processed; not waiting longer"
