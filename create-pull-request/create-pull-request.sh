#!/usr/bin/env bash
# Commits every change in the working tree to BRANCH, pushes it to origin, and opens
# (or updates) a pull request against BASE with gh.
set -euo pipefail

base="${BASE:-$(git rev-parse --abbrev-ref HEAD)}"
[[ "$base" != "HEAD" ]] || { echo "::error::detached HEAD: set the base input"; exit 1; }

git add -A
if git diff --cached --quiet; then
  echo "No changes to commit; no pull request."
  exit 0
fi

head="$BRANCH"
case "$BRANCH_SUFFIX" in
  "") ;;
  random) head="${BRANCH}-$(LC_ALL=C tr -dc 'a-z0-9' </dev/urandom | head -c 7 || true)" ;;
  *) echo "::error::branch-suffix '$BRANCH_SUFFIX' is not supported (use random or empty)"; exit 1 ;;
esac

git checkout -q -B "$head"
signoff_args=()
[[ "$SIGNOFF" == "true" ]] && signoff_args=(--signoff)
# Same identities as upstream: the actor authors, github-actions[bot] commits.
GIT_AUTHOR_NAME="$ACTOR" GIT_AUTHOR_EMAIL="${ACTOR_ID}+${ACTOR}@users.noreply.github.com" \
  GIT_COMMITTER_NAME="github-actions[bot]" GIT_COMMITTER_EMAIL="41898282+github-actions[bot]@users.noreply.github.com" \
  git commit -q "${signoff_args[@]}" -m "$COMMIT_MESSAGE"

# Authenticate the push with the token for github.com remotes. The empty value first clears
# any header actions/checkout persisted, so only one Authorization header is sent.
auth=$(printf 'x-access-token:%s' "$GH_TOKEN" | base64 | tr -d '\n')
echo "::add-mask::${auth}"
GIT_CONFIG_COUNT=2 \
  GIT_CONFIG_KEY_0="http.https://github.com/.extraheader" GIT_CONFIG_VALUE_0="" \
  GIT_CONFIG_KEY_1="http.https://github.com/.extraheader" GIT_CONFIG_VALUE_1="AUTHORIZATION: basic ${auth}" \
  git push -q --force origin "HEAD:refs/heads/${head}"
echo "pull-request-branch=${head}" >> "$GITHUB_OUTPUT"

label_args=()
while IFS= read -r label; do
  label="$(echo "$label" | xargs)"
  [[ -n "$label" ]] && label_args+=(--label "$label")
done < <(tr ',' '\n' <<<"$LABELS")

if [[ "$DRY_RUN" == "true" ]]; then
  echo "Dry run: would open a pull request ${head} -> ${base}: ${TITLE} ${label_args[*]}"
  exit 0
fi

if number=$(gh pr view "$head" --json number,state --jq 'select(.state == "OPEN") | .number' 2>/dev/null) && [[ -n "$number" ]]; then
  gh pr edit "$number" --title "$TITLE" --body "$BODY" "${label_args[@]}" >/dev/null
  echo "Updated pull request #${number}"
else
  gh pr create --base "$base" --head "$head" --title "$TITLE" --body "$BODY" "${label_args[@]}" >/dev/null
  number=$(gh pr view "$head" --json number --jq .number)
  echo "Opened pull request #${number}"
fi
echo "pull-request-number=${number}" >> "$GITHUB_OUTPUT"
echo "pull-request-url=$(gh pr view "$number" --json url --jq .url)" >> "$GITHUB_OUTPUT"
