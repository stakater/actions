#!/usr/bin/env bash
# docker buildx build with --metadata-file; writes digest, imageid, metadata to $GITHUB_OUTPUT.
# Inputs come from env IN_* (see action.yml). Every value becomes one array element passed as
# --flag=value: no word-splitting, no globbing, no eval, and a value starting with -- stays a value.
set -euo pipefail
fail() { echo "::error::docker-build-push: $*"; exit 1; }

# Print the non-empty, whitespace-trimmed lines of $1, one per line.
lines() {
  local l
  while IFS= read -r l; do
    l="${l#"${l%%[![:space:]]*}"}"; l="${l%"${l##*[![:space:]]}"}"
    if [[ -n "$l" ]]; then printf '%s\n' "$l"; fi
  done <<< "$1"
}
bool() {
  case "$2" in
    true|false) ;;
    *) fail "input $1 must be true or false, got '$2'" ;;
  esac
}
IN_PULL="${IN_PULL:-false}"; IN_PUSH="${IN_PUSH:-false}"; IN_LOAD="${IN_LOAD:-false}"
bool pull "$IN_PULL"; bool push "$IN_PUSH"; bool load "$IN_LOAD"

work="$(mktemp -d "${RUNNER_TEMP:-/tmp}/docker-build-push.XXXXXX")"
trap 'rm -rf "$work"' EXIT
meta="$work/metadata.json"

args=(buildx build "--metadata-file=$meta")
if [[ -n "${IN_FILE:-}" ]]; then args+=("--file=$IN_FILE"); fi
if [[ -n "${IN_PLATFORMS:-}" ]]; then args+=("--platform=$IN_PLATFORMS"); fi
if [[ -n "${IN_TARGET:-}" ]]; then args+=("--target=$IN_TARGET"); fi
if [[ "$IN_PULL" == true ]]; then args+=(--pull); fi
if [[ "$IN_PUSH" == true ]]; then args+=(--push); fi
if [[ "$IN_LOAD" == true ]]; then args+=(--load); fi
tags="${IN_TAGS:-}"
while IFS= read -r v; do args+=("--tag=$v"); done < <(lines "${tags//,/$'\n'}")
while IFS= read -r v; do
  [[ "$v" == ?*=* ]] || fail "each labels line must be key=value, got '$v'"
  args+=("--label=$v")
done < <(lines "${IN_LABELS:-}")
while IFS= read -r v; do args+=("--build-arg=$v"); done < <(lines "${IN_BUILD_ARGS:-}")
while IFS= read -r v; do args+=("--build-context=$v"); done < <(lines "${IN_BUILD_CONTEXTS:-}")

# Secrets: one id=value per line, value taken verbatim (no trimming), like upstream's
# trimWhitespace:false. Upstream also parses CSV quotes; we refuse any '"' instead of guessing.
n=0
while IFS= read -r v || [[ -n "$v" ]]; do
  v="${v%$'\r'}"  # CRLF input
  [[ -z "$v" ]] && continue
  if [[ -z "${v//[[:space:]]/}" ]]; then
    echo "::warning::docker-build-push: secrets: skipping a whitespace-only line"
    continue
  fi
  [[ "$v" != *'"'* ]] || fail "secrets: CSV quoting is not supported; remove the '\"' characters from the secrets line"
  id="${v%%=*}"; val="${v#*=}"
  if [[ "$v" != *=* || ! "$id" =~ ^[A-Za-z0-9_.-]+$ ]]; then
    fail "secrets: each line must be id=value with id matching [A-Za-z0-9_.-]+"
  fi
  [[ -n "$val" ]] || fail "secrets: secret '$id' has an empty value"
  echo "::add-mask::$val"
  n=$((n + 1))
  (umask 077; printf '%s' "$val" > "$work/secret-$n")
  args+=("--secret=id=$id,src=$work/secret-$n")
done <<< "${IN_SECRETS:-}"

# Default provenance, as docker/build-push-action does when provenance/attests are unset
# (src/context.ts getAttestArgs): none when loading into docker or BUILDX_NO_DEFAULT_ATTESTATIONS
# is true; otherwise mode=max for public repos, mode=min,inline-only=true for private ones.
# Upstream treats unknown visibility as public; we treat it as private (min) so nothing leaks.
case "${BUILDX_NO_DEFAULT_ATTESTATIONS:-}" in
  1|t|T|true|TRUE|True) no_default=true ;;
  *) no_default=false ;;
esac
if [[ "$no_default" == false && "$IN_LOAD" != true ]]; then
  private="$(jq -r '.repository.private | tostring' "${GITHUB_EVENT_PATH:-/dev/null}" 2>/dev/null || true)"
  if [[ "$private" == false ]]; then mode="mode=max"; else mode="mode=min,inline-only=true"; fi
  builder_id="${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-}/actions/runs/${GITHUB_RUN_ID:-}/attempts/${GITHUB_RUN_ATTEMPT:-1}"
  args+=("--attest=type=provenance,$mode,builder-id=$builder_id")
fi

args+=(-- "${IN_CONTEXT:-.}")
docker "${args[@]}"

{
  echo "digest=$(jq -r '."containerimage.digest" // empty' "$meta")"
  echo "imageid=$(jq -r '."containerimage.config.digest" // ."containerimage.digest" // empty' "$meta")"
  echo "metadata=$(jq -c . "$meta")"
} >> "$GITHUB_OUTPUT"
