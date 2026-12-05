#!/usr/bin/env bash
# Runs pr-comment.sh against the gh stub in this directory: which pull request, which message,
# post or update, and that every rejected input or failed read fails with its reason and
# writes nothing.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
export PATH="${here}:${PATH}" GITHUB_REPOSITORY=acme/app GH_LOG GITHUB_EVENT_PATH GITHUB_SHA=no-pr
GH_LOG="$(mktemp)"
out="$(mktemp)"
GITHUB_EVENT_PATH="$(mktemp)"
pr_event() { echo '{"pull_request":{"number":7}}' > "$GITHUB_EVENT_PATH"; }
push_event() { echo '{"ref":"refs/heads/main"}' > "$GITHUB_EVENT_PATH"; }
run() { # STATUS ALLOW_REPEATS ISSUE MESSAGE_ID MESSAGE [MESSAGE_SUCCESS MESSAGE_FAILURE]
  : > "$GH_LOG"
  GH_TOKEN="${TOKEN-test-token}" STATUS="$1" ALLOW_REPEATS="$2" ISSUE="$3" MESSAGE_ID="$4" MESSAGE="$5" \
    MESSAGE_SUCCESS="${6:-}" MESSAGE_FAILURE="${7:-}" "${here}/../pr-comment.sh" > "$out" 2>&1
}
ok() { # name expected-log -- run args
  local name="$1" want="$2"; shift 2
  run "$@" || { echo "FAIL ${name}: exit $?"; cat "$out"; exit 1; }
  [[ "$(cat "$GH_LOG")" == "$want" ]] || { echo "FAIL ${name}: wrote"; cat "$GH_LOG"; echo "want"; echo "$want"; cat "$out"; exit 1; }
  echo "ok   ${name}"; sed 's/^/     /' "$out"
}
fails() { # name reason -- run args
  local name="$1" reason="$2"; shift 2
  if run "$@"; then echo "FAIL ${name}: succeeded"; cat "$out"; exit 1; fi
  grep -qF -- "$reason" "$out" || { echo "FAIL ${name}: no '${reason}' in:"; cat "$out"; exit 1; }
  [[ ! -s "$GH_LOG" ]] || { echo "FAIL ${name}: wrote"; cat "$GH_LOG"; exit 1; }
  echo "ok   ${name}: ${reason}"
}
M='<!-- add-pr-comment:add-pr-comment -->\n\n'
C='<!-- add-pr-comment:coverage-report -->\n\n'

pr_event
ok "success message, repeats allowed" "POST repos/acme/app/issues/7/comments \"${M}built\"" \
  success true "" add-pr-comment "" built broken
ok "failure message" "POST repos/acme/app/issues/7/comments \"${M}broken\"" \
  failure true "" add-pr-comment "" built broken
ok "message when no status-specific one" "POST repos/acme/app/issues/7/comments \"${M}plain\"" \
  success true "" add-pr-comment plain
ok "cancelled falls back to message" "POST repos/acme/app/issues/7/comments \"${M}plain\"" \
  cancelled true "" add-pr-comment plain built broken
ok "no repeats: updates the first bot comment starting with the marker (page 2), not a member's" "PATCH repos/acme/app/issues/comments/902 \"${C}new \`report\`\"" \
  success false "" coverage-report "new \`report\`"
ok "no repeats: a marker planted by an outsider is not updated" "POST repos/acme/app/issues/7/comments \"<!-- add-pr-comment:planted -->\\n\\nhi\"" \
  success false "" planted hi
ok "no repeats: a marker a bot quoted mid-body is not updated" "POST repos/acme/app/issues/7/comments \"<!-- add-pr-comment:quoted -->\\n\\nhi\"" \
  success false "" quoted hi
ok "no repeats, no marked comment yet: posts" "POST repos/acme/app/issues/7/comments \"${M}hi\"" \
  success false "" add-pr-comment hi
ok "issue input wins over the event" "POST repos/acme/app/issues/12/comments \"${M}hi\"" \
  success false 12 add-pr-comment hi
push_event
GITHUB_SHA=with-pr ok "push: pull request of the commit" "POST repos/acme/app/issues/9/comments \"${M}hi\"" \
  success true "" add-pr-comment hi
ok "push: no pull request, nothing posted" "" success true "" add-pr-comment hi
grep -q "::notice::no pull request for this event or commit no-pr; nothing posted" "$out"

pr_event
fails "allow-repeats True" "input allow-repeats must be true or false, got 'True'" success True "" add-pr-comment hi
fails "allow-repeats empty" "input allow-repeats must be true or false, got ''" success "" "" add-pr-comment hi
fails "issue not a number" "input issue must be a pull request number, got '7a'" success true 7a add-pr-comment hi
fails "marker injection" "invalid message-id 'x --> <b'" success true "" 'x --> <b' hi
fails "no message for the status" "no message for status 'cancelled'" cancelled true "" add-pr-comment "" built broken
fails "no message at all" "no message for status 'success'" success true "" add-pr-comment ""
GH_FAIL="issues/7/comments?per_page" \
  fails "failed comment listing posts nothing" "could not list the comments on #7; nothing posted" success false "" coverage-report hi
push_event
GH_FAIL="commits/" \
  fails "failed commit lookup" "could not look up the pull request of commit no-pr; nothing posted" success true "" add-pr-comment hi
pr_event
GH_FAIL="--method POST" fails "failed post" "posting a comment on #7 failed" success true "" add-pr-comment hi
GH_FAIL="--method PATCH" fails "failed update" "updating comment 902 on #7 failed" success false "" coverage-report hi
TOKEN="" fails "empty token" "input token is empty" success true "" add-pr-comment hi
echo "all pr-comment cases passed"
