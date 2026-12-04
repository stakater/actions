#!/usr/bin/env bash
# Commits every change in the working tree to a head branch, pushes it to origin, and opens
# (or updates) a pull request against the base branch with gh. Every check runs before
# anything is committed or pushed; dry-run stops after the checks.
set -euo pipefail

die() { echo "::error::$*"; exit 1; }
for pair in "signoff=$SIGNOFF" "dry-run=$DRY_RUN"; do
  [[ "${pair#*=}" == "true" || "${pair#*=}" == "false" ]] || die "input ${pair%%=*} must be true or false, got '${pair#*=}'"
done

# The guards below check GH_REPO, so origin must be GH_REPO for both the read (ls-remote) and the
# push. `get-url --all` / `--push --all` apply insteadOf, pushInsteadOf and pushurl, i.e. they
# give the URLs git will really use. Credentials are stripped before a URL is printed.
redact() { sed -E 's#://[^/@]*@#://#'; }
check_urls() { # what, urls
  local n
  n=$(grep -c . <<<"$2" || true)
  (( n == 1 )) || die "origin has ${n} ${1} URLs ($(redact <<<"$2" | paste -sd' ' -)); want exactly https://github.com/${GH_REPO}"
  [[ "${2,,}" == "https://github.com/${GH_REPO,,}" || "${2,,}" == "https://github.com/${GH_REPO,,}.git" ]] ||
    die "origin ${1} URL is '$(redact <<<"$2")', not https://github.com/${GH_REPO}; refusing to push elsewhere"
}
check_urls fetch "$(git remote get-url --all origin 2>/dev/null || true)"
check_urls push "$(git remote get-url --push --all origin 2>/dev/null || true)"

head="$BRANCH"
case "$BRANCH_SUFFIX" in
  "") ;;
  random) head="${BRANCH}-$(LC_ALL=C tr -dc 'a-z0-9' </dev/urandom | head -c 7 || true)" ;;
  *) die "branch-suffix '$BRANCH_SUFFIX' is not supported (use random or empty)" ;;
esac
git check-ref-format --branch "$head" >/dev/null 2>&1 || die "branch '$head' is not a valid branch name"

base="${BASE:-$(git rev-parse --abbrev-ref HEAD)}"
[[ "$base" != "HEAD" ]] || die "detached HEAD: set the base input"

# Never force-push over the base, the default branch, or a protected branch.
[[ "$head" != "$base" ]] || die "branch '$head' is the base branch; refusing to push to it"
default_branch=$(gh api "repos/${GH_REPO}" --jq .default_branch)
[[ "$head" != "$default_branch" ]] || die "branch '$head' is the default branch of ${GH_REPO}; refusing to push to it"
if protected=$(gh api "repos/${GH_REPO}/branches/${head}" --jq .protected 2>"${RUNNER_TEMP:-/tmp}/cpr-branch.err"); then
  [[ "$protected" == "false" ]] || die "branch '$head' is protected in ${GH_REPO}; refusing to push to it"
elif ! grep -q 'HTTP 404' "${RUNNER_TEMP:-/tmp}/cpr-branch.err"; then
  die "could not verify that branch '$head' is unprotected: $(cat "${RUNNER_TEMP:-/tmp}/cpr-branch.err")"
fi # 404: the branch does not exist yet

changes=$(git status --porcelain)
if [[ -z "$changes" ]]; then
  echo "No changes to commit; no pull request."
  exit 0
fi

label_args=()
while IFS= read -r label; do
  label="${label#"${label%%[![:space:]]*}"}" label="${label%"${label##*[![:space:]]}"}"
  [[ -n "$label" ]] && label_args+=(--label "$label")
done < <(tr ',' '\n' <<<"$LABELS")

if [[ "$DRY_RUN" == "true" ]]; then
  echo "Dry run: nothing committed, pushed or opened. Would commit these changes:"
  printf '%s\n' "$changes"
  echo "to branch ${head} (force-with-lease push to origin), then open or update a pull request ${head} -> ${base}: ${TITLE} ${label_args[*]}"
  exit 0
fi

git checkout -q -B "$head"
git add -A
signoff_args=()
[[ "$SIGNOFF" == "true" ]] && signoff_args=(--signoff)
# Same identities as upstream: the actor authors, github-actions[bot] commits.
GIT_AUTHOR_NAME="$ACTOR" GIT_AUTHOR_EMAIL="${ACTOR_ID}+${ACTOR}@users.noreply.github.com" \
  GIT_COMMITTER_NAME="github-actions[bot]" GIT_COMMITTER_EMAIL="41898282+github-actions[bot]@users.noreply.github.com" \
  git commit -q "${signoff_args[@]}" -m "$COMMIT_MESSAGE"

# Authenticate with the token for github.com remotes. The empty value first clears any
# header actions/checkout persisted, so only one Authorization header is sent.
auth=$(printf 'x-access-token:%s' "$GH_TOKEN" | base64 | tr -d '\n')
echo "::add-mask::${auth}"
export GIT_CONFIG_COUNT=2 \
  GIT_CONFIG_KEY_0="http.https://github.com/.extraheader" GIT_CONFIG_VALUE_0="" \
  GIT_CONFIG_KEY_1="http.https://github.com/.extraheader" GIT_CONFIG_VALUE_1="AUTHORIZATION: basic ${auth}"
# Overwrite the head branch only if it is still where we just saw it (or still absent).
seen=$(git ls-remote origin "refs/heads/${head}" | cut -f1)
git push -q --force-with-lease="refs/heads/${head}:${seen}" origin "HEAD:refs/heads/${head}"
echo "pull-request-branch=${head}" >> "$GITHUB_OUTPUT"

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
