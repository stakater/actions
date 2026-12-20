#!/usr/bin/env bash
# Mints a GitHub App installation token (replaces actions/create-github-app-token).
# In (env): APP_ID, PRIVATE_KEY, OWNER, REPOSITORIES (newline/comma separated),
#           PERMISSION_CONTENTS, GITHUB_REPOSITORY, GITHUB_REPOSITORY_OWNER,
#           API_URL, GITHUB_OUTPUT.
# Out: token (masked). The key and the JWT never reach a command line or the log.
set -euo pipefail

die() { echo "::error::$*"; exit 1; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
umask 077

[[ "$APP_ID" =~ ^[0-9]+$ || "$APP_ID" =~ ^Iv[0-9A-Za-z.]+$ ]] ||
  die "app-id must be a numeric app ID or a client ID (Iv...), got '$APP_ID'"
[[ -n "$PRIVATE_KEY" ]] || die "private-key is required"
case "$PERMISSION_CONTENTS" in "" | read | write) ;; *) die "permission-contents must be read or write, got '$PERMISSION_CONTENTS'" ;; esac

key="$work/key.pem"
# Secrets stored with literal \n (single line) are accepted, as upstream does.
if [[ "$PRIVATE_KEY" != *$'\n'* && "$PRIVATE_KEY" == *'\n'* ]]; then
  printf '%s\n' "${PRIVATE_KEY//\\n/$'\n'}" >"$key"
else
  printf '%s\n' "$PRIVATE_KEY" >"$key"
fi
openssl pkey -in "$key" -noout 2>/dev/null || die "private-key is not a valid PEM private key"

name_re='^[A-Za-z0-9._-]+$'
owner="${OWNER-}"
repos=()
while IFS= read -r r; do
  r="${r#"${r%%[![:space:]]*}"}"
  r="${r%"${r##*[![:space:]]}"}"
  [[ -z "$r" ]] && continue
  [[ "$r" =~ $name_re && "$r" != . && "$r" != .. ]] || die "'$r' is not a repository name"
  repos+=("$r")
done < <(tr ',' '\n' <<<"$REPOSITORIES")
if [[ -z "$owner" ]]; then
  owner="$GITHUB_REPOSITORY_OWNER"
  ((${#repos[@]})) || repos=("${GITHUB_REPOSITORY#*/}")
fi
[[ "$owner" =~ $name_re ]] || die "'$owner' is not an owner name"

b64url() { openssl base64 -A | tr '+/' '-_' | tr -d '='; }
now="$(date +%s)"
header="$(printf '{"alg":"RS256","typ":"JWT"}' | b64url)"
claims="$(printf '{"iat":%d,"exp":%d,"iss":"%s"}' "$((now - 60))" "$((now + 540))" "$APP_ID" | b64url)"
signature="$(printf '%s.%s' "$header" "$claims" | openssl dgst -sha256 -sign "$key" | b64url)"
printf 'Authorization: Bearer %s.%s.%s\n' "$header" "$claims" "$signature" >"$work/auth"

# api <method> <path> [body]: prints the HTTP status; the response is in $work/resp.
api() {
  local data=()
  [[ $# -ge 3 ]] && data=(--data "$3")
  curl -sS -X "$1" -H @"$work/auth" -H 'Accept: application/vnd.github+json' \
    -H 'X-GitHub-Api-Version: 2022-11-28' ${data[@]+"${data[@]}"} \
    -o "$work/resp" -w '%{http_code}' "${API_URL%/}$2"
}
message() { jq -r '.message // empty' "$work/resp" 2>/dev/null || true; }

if ((${#repos[@]})); then
  where="$owner/${repos[0]}"
  status="$(api GET "/repos/$owner/${repos[0]}/installation")"
else
  where="$owner"
  status="$(api GET "/users/$owner/installation")"
fi
case "$status" in
  200) ;;
  401) die "GitHub refused the app's JWT (HTTP 401): $(message). Check app-id and private-key." ;;
  404) die "app $APP_ID is not installed on $where (HTTP 404)" ;;
  *) die "installation lookup for $where failed (HTTP $status): $(message)" ;;
esac
installation="$(jq -er '.id' "$work/resp")" || die "installation lookup for $where returned no id"

repos_json="$(printf '%s\n' "${repos[@]+"${repos[@]}"}" | jq -R 'select(length > 0)' | jq -sc .)"
body="$(jq -nc --argjson r "$repos_json" --arg c "$PERMISSION_CONTENTS" \
  '(if ($r | length) > 0 then {repositories: $r} else {} end) + (if $c != "" then {permissions: {contents: $c}} else {} end)')"
status="$(api POST "/app/installations/$installation/access_tokens" "$body")"
[[ "$status" == 201 ]] || die "token request for installation $installation failed (HTTP $status): $(message)"
token="$(jq -r '.token // empty' "$work/resp")"
[[ -n "$token" ]] || die "token request returned no token"

echo "::add-mask::$token"
echo "token=$token" >>"$GITHUB_OUTPUT"
echo "minted an installation token for $where (installation $installation, repositories: ${repos[*]:-all}, contents: ${PERMISSION_CONTENTS:-app default})"
