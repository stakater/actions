#!/usr/bin/env bash
# Posts a comment on a pull request, or (allow-repeats false) updates the comment that carries
# the hidden marker <!-- add-pr-comment:<message-id> -->. Every read happens before any write,
# and a failed read fails the run: "could not list" is never taken as "no comment yet".
set -euo pipefail
shopt -s inherit_errexit

die() { echo "::error::$*" >&2; exit 1; } # stderr: survives inside $(...)

[[ -n "$GH_TOKEN" ]] || die "input token is empty"
echo "::add-mask::${GH_TOKEN}"
[[ "$ALLOW_REPEATS" == "true" || "$ALLOW_REPEATS" == "false" ]] || die "input allow-repeats must be true or false, got '$ALLOW_REPEATS'"
[[ "$MESSAGE_ID" =~ ^[A-Za-z0-9._:-]+$ ]] || die "invalid message-id '$MESSAGE_ID' (letters, digits, . _ : - only)"
[[ -z "$ISSUE" || "$ISSUE" =~ ^[1-9][0-9]*$ ]] || die "input issue must be a pull request number, got '$ISSUE'"

case "$STATUS" in
  success) message="${MESSAGE_SUCCESS:-$MESSAGE}" ;;
  failure) message="${MESSAGE_FAILURE:-$MESSAGE}" ;;
  *) message="$MESSAGE" ;;
esac
[[ -n "$message" ]] || die "no message for status '$STATUS': set message, or message-success / message-failure"

repo="${GITHUB_REPOSITORY:?}"
number="$ISSUE"
if [[ -z "$number" && -f "${GITHUB_EVENT_PATH:-}" ]]; then
  number=$(jq -r '.pull_request.number // .issue.number // empty' "$GITHUB_EVENT_PATH")
fi
if [[ -z "$number" ]]; then
  sha="${GITHUB_SHA:?}"
  pulls=$(gh api "repos/${repo}/commits/${sha}/pulls") || die "could not look up the pull request of commit ${sha}; nothing posted"
  number=$(jq -r '.[0].number // empty' <<<"$pulls")
  if [[ -z "$number" ]]; then
    echo "::notice::no pull request for this event or commit ${sha}; nothing posted"
    exit 0
  fi
fi

marker="<!-- add-pr-comment:${MESSAGE_ID} -->"
existing=""
if [[ "$ALLOW_REPEATS" == "false" ]]; then
  comments=$(gh api --paginate "repos/${repo}/issues/${number}/comments?per_page=100") ||
    die "could not list the comments on #${number}; nothing posted"
  # Only a bot's or a repository member's comment is updated: a marker planted by an outsider
  # is ignored (a new comment is posted instead).
  existing=$(jq -rs --arg m "$marker" '[add // [] | .[]
    | select(.user.type == "Bot" or (.author_association | IN("OWNER", "MEMBER", "COLLABORATOR")))
    | select(.body // "" | contains($m)) | .id] | first // empty' <<<"$comments")
fi

# The body goes on stdin, not argv: a long report must not hit the argument size limit.
body() { printf '%s\n\n%s' "$marker" "$message" | jq -Rs '{body: .}'; }
if [[ -n "$existing" ]]; then
  body | gh api --method PATCH "repos/${repo}/issues/comments/${existing}" --input - >/dev/null ||
    die "updating comment ${existing} on #${number} failed"
  echo "Updated comment ${existing} on #${number}"
else
  body | gh api --method POST "repos/${repo}/issues/${number}/comments" --input - >/dev/null ||
    die "posting a comment on #${number} failed"
  echo "Posted a comment on #${number}"
fi
