#!/usr/bin/env bash
# Runs upload-sarif.sh against the gh stub in this directory: what is posted, how processing
# status is read, and that every rejected input or failed call fails with its reason.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
export PATH="${here}:${PATH}" GITHUB_REPOSITORY=acme/app GITHUB_SHA=0123456789abcdef0123456789abcdef01234567 \
  GITHUB_REF=refs/heads/main GH_TOKEN=test-token GH_BODY UPLOAD_SARIF_POLL_SECONDS=0 UPLOAD_SARIF_POLLS=3
GH_BODY="$(mktemp)"
out="$(mktemp)"
work="$(mktemp -d)"
run() { : > "$GH_BODY"; SARIF_FILE="$1" "${here}/../upload-sarif.sh" > "$out" 2>&1; }
ok() { # name file
  run "$2" || { echo "FAIL $1: exit $?"; cat "$out"; exit 1; }
  echo "ok   $1"; sed 's/^/     /' "$out"
}
fails() { # name reason file
  if run "$3"; then echo "FAIL $1: succeeded"; cat "$out"; exit 1; fi
  grep -qF -- "$2" "$out" || { echo "FAIL $1: no '$2' in:"; cat "$out"; exit 1; }
  echo "ok   $1: $2"
}
nothing_posted() { [[ ! -s "$GH_BODY" ]] || { echo "FAIL $1: posted"; cat "$GH_BODY"; exit 1; }; }

sarif="${here}/results.sarif"
ok "uploads and waits until processing is complete" "$sarif"
jq -e --arg sha "$GITHUB_SHA" '.commit_sha == $sha and .ref == "refs/heads/main"' "$GH_BODY" >/dev/null \
  || { echo "FAIL: body lacks commit_sha/ref"; cat "$GH_BODY"; exit 1; }
jq -r .sarif "$GH_BODY" | base64 -d | gunzip | cmp - "$sarif" || { echo "FAIL: posted sarif does not decode to the file"; exit 1; }
grep -qF "SARIF upload sarif-1 processed" "$out"
echo "ok   posted body: commit_sha, ref, and a sarif that decodes back to the file"

GH_STATUS=pending ok "still pending after the last poll: warns and succeeds" "$sarif"
grep -qF "::warning::SARIF upload sarif-1 is still being processed" "$out"

GH_STATUS=failed fails "processing failed" \
  'SARIF processing failed: ["locationFromSarifResult: expected artifact location"]' "$sarif"
fails "empty input" "input sarif_file is empty" ""
nothing_posted "empty input"
fails "missing file" "sarif_file not found: ${work}/nope.sarif" "${work}/nope.sarif"
nothing_posted "missing file"
echo 'not json' > "${work}/bad.sarif"
fails "not JSON" "sarif_file is not a JSON object: ${work}/bad.sarif" "${work}/bad.sarif"
nothing_posted "not JSON"
mkdir "${work}/dir.sarif"
fails "a directory" "sarif_file not found: ${work}/dir.sarif" "${work}/dir.sarif"
GH_FAIL="--method POST" fails "upload refused by the API" "uploading ${sarif} to code scanning failed" "$sarif"
GH_FAIL="sarifs/sarif-1" fails "status unreadable" "could not read the processing status of SARIF upload sarif-1" "$sarif"
GH_TOKEN="" fails "empty token" "input token is empty" "$sarif"
echo "all upload-sarif cases passed"
