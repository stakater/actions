#!/usr/bin/env bash
# Deletes tagged images from one GHCR container package. Three phases, so a bad entry never
# leaves a partial deletion behind:
#   1. parse and validate every delete-tags entry (no API calls);
#   2. read the package and every manifest needed, then plan: the tagged version, its untagged
#      child manifests that no kept tagged image references, and cosign .sig/.att/.sbom versions
#      of those digests. Any failed read aborts here;
#   3. delete the plan, leaves first (or print it in dry-run).
set -euo pipefail
shopt -s inherit_errexit
export LC_ALL=C

die() { echo "::error::$*" >&2; exit 1; } # stderr: survives inside $(...)
trim() { local s="$1"; s="${s#"${s%%[![:space:]]*}"}"; printf '%s' "${s%"${s##*[![:space:]]}"}"; }

OWNER_RE='^[a-z0-9]([a-z0-9-]{0,38})$'
PACKAGE_RE='^[a-z0-9]+([._-][a-z0-9]+)*(/[a-z0-9]+([._-][a-z0-9]+)*)*$'
TAG_RE='^[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$'
COSIGN_RE='^sha256-[0-9a-f]{64}\.(sig|att|sbom)$'

[[ "$DRY_RUN" == "true" || "$DRY_RUN" == "false" ]] || die "input dry-run must be true or false, got '$DRY_RUN'"

# --- 1. validate ---------------------------------------------------------------------------
# shellcheck disable=SC2153 # OWNER and PACKAGE come from the action env
owner="${OWNER,,}" package="${PACKAGE,,}"
tags=() form=""
while IFS= read -r raw; do
  entry=$(trim "$raw")
  [[ -n "$entry" ]] || continue
  [[ "$entry" != *@* ]] || die "'$entry' is a digest reference; pass a tag"
  this=bare
  [[ "$entry" == */* ]] && this=full
  [[ -z "$form" || "$form" == "$this" ]] || die "delete-tags mixes bare tags and full image references; use one form"
  form="$this" tag="$entry"
  if [[ "$this" == full ]]; then
    ref="${entry#ghcr.io/}"
    [[ "$ref" != "$entry" ]] || die "image reference '$entry' must start with ghcr.io/"
    [[ "$ref" == */*:* ]] || die "image reference '$entry' must be ghcr.io/<owner>/<package>:<tag>"
    tag="${ref##*:}" path="${ref%:*}"
    ref_owner="${path%%/*}" ref_package="${path#*/}"
    ref_owner="${ref_owner,,}" ref_package="${ref_package,,}"
    # The owner/package inputs (or the first reference) fix the package; every entry must match.
    [[ -z "$owner" || "$owner" == "$ref_owner" ]] || die "'$entry' is owned by '$ref_owner', not '$owner'"
    [[ -z "$package" || "$package" == "$ref_package" ]] || die "'$entry' is in package '$ref_package', not '$package'"
    owner="$ref_owner" package="$ref_package"
  fi
  [[ "$tag" =~ $TAG_RE ]] || die "invalid tag '$tag' in '$entry'"
  tags+=("$tag")
done < <(tr ',' '\n' <<<"$DELETE_TAGS")
(( ${#tags[@]} > 0 )) || die "delete-tags is empty"
[[ -n "$owner" && -n "$package" ]] || die "owner and package are required with bare tags (or pass ghcr.io/<owner>/<package>:<tag> references)"
[[ "$owner" =~ $OWNER_RE ]] || die "invalid owner '$owner'"
[[ "$package" =~ $PACKAGE_RE ]] || die "invalid package '$package'"
image="ghcr.io/${owner}/${package}"
deleting=$(printf '%s\n' "${tags[@]}" | jq -R . | jq -sc .)

# --- 2. read and plan ----------------------------------------------------------------------
owner_type=$(gh api "users/${owner}" | jq -r .type)
if [[ "$owner_type" == "Organization" ]]; then scope="orgs/${owner}"; else scope="users/${owner}"; fi
api="${scope}/packages/container/${package//\//%2F}/versions"
versions=$(gh api --paginate "${api}?per_page=100" | jq -s 'add // []')

registry_token=$(printf 'user = "x:%s"\n' "$GH_TOKEN" |
  curl -sSf --retry 3 -K - "https://ghcr.io/token?scope=repository:${owner}/${package}:pull" | jq -r .token)
echo "::add-mask::${registry_token}"
# Digests a manifest references (platform images, attestations); empty for a single image.
children_of() {
  printf 'header = "Authorization: Bearer %s"\n' "$registry_token" |
    curl -sSf --retry 3 -K - \
      -H 'Accept: application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json, application/vnd.oci.image.manifest.v1+json, application/vnd.docker.distribution.manifest.v2+json' \
      "https://ghcr.io/v2/${owner}/${package}/manifests/$1" | jq -r '.manifests[]?.digest'
}
by_tag() { jq -c --arg t "$1" 'map(select(.metadata.container.tags | index($t))) | first // empty' <<<"$versions"; }

# A planned id is deleted once, even when two deleted indexes share a child or artifact.
plan_ids=() plan_text=() digests=()
plan() { # id text [digest]
  [[ " ${plan_ids[*]} " == *" $1 "* ]] && return 0
  plan_ids+=("$1") plan_text+=("$2")
  [[ -z "${3:-}" ]] || digests+=("$3")
}
# Every manifest read goes through here: a failed read aborts the run before phase 3,
# because "could not read" must never be taken as "has no children".
must_children_of() {
  local kids
  kids=$(children_of "$1") || die "could not read the manifest of ${image}@$1; nothing deleted"
  printf '%s\n' "$kids"
}

for tag in "${tags[@]}"; do
  version=$(by_tag "$tag")
  if [[ -z "$version" ]]; then
    echo "::warning::${image}:${tag} not found; nothing to delete for it"
    continue
  fi
  others=$(jq -r --argjson d "$deleting" '.metadata.container.tags - $d | join(", ")' <<<"$version")
  # Deleting the version would also delete these tags; refuse rather than surprise.
  [[ -z "$others" ]] || die "${image}:${tag} shares its version with tags [${others}] not being deleted; nothing deleted"
  name=$(jq -r .name <<<"$version")
  plan "$(jq -r .id <<<"$version")" "${tag} (${name})" "$name"
done

# Protection scan, complete before anything is deleted: every child of every tagged image
# that stays (one manifest GET per such version). Cosign artifact versions are skipped.
declare -A kept_by=()
while IFS=$'\t' read -r other_digest other_tags; do
  kids=$(must_children_of "$other_digest")
  for d in $kids; do kept_by[$d]="$other_tags"; done
done < <(jq -r --argjson d "$deleting" --arg re "$COSIGN_RE" '.[]
  | select((.metadata.container.tags | length) > 0 and (.metadata.container.tags - $d | length) > 0)
  | select(any(.metadata.container.tags[]; test($re)) | not)
  | [.name, (.metadata.container.tags | join(","))] | @tsv' <<<"$versions")

# A tagged image that is itself a platform manifest of a kept index must stay.
for d in "${digests[@]}"; do
  [[ -z "${kept_by[$d]:-}" ]] || die "${image}@${d} is a platform manifest of ${image}:${kept_by[$d]}, which is kept; nothing deleted"
done

declare -A warned=()
top=("${digests[@]}")
for index in "${top[@]}"; do
  children=$(must_children_of "$index")
  for child in $children; do
    if [[ -n "${kept_by[$child]:-}" ]]; then
      [[ -n "${warned[$child]:-}" ]] || echo "::warning::keeping ${child}: also referenced by ${image}:${kept_by[$child]}"
      warned[$child]=1
      continue
    fi
    id=$(jq -r --arg d "$child" 'map(select(.name == $d and (.metadata.container.tags | length) == 0)) | first | .id // empty' <<<"$versions")
    [[ -n "$id" ]] || continue
    plan "$id" "  child ${child}" "$child"
  done
done

# cosign stores signatures, attestations and SBOMs as tags sha256-<hex>.{sig,att,sbom}.
for d in "${digests[@]}"; do
  for kind in sig att sbom; do
    ctag="sha256-${d#sha256:}.${kind}"
    version=$(by_tag "$ctag")
    [[ -n "$version" ]] || continue
    if [[ "$(jq '.metadata.container.tags | length' <<<"$version")" != 1 ]]; then
      echo "::warning::keeping ${ctag}: its version carries other tags"
      continue
    fi
    plan "$(jq -r .id <<<"$version")" "  cosign ${ctag}"
  done
done

# --- 3. delete -----------------------------------------------------------------------------
# Leaves first (cosign artifacts, then children, then tagged indexes): if a DELETE fails midway,
# nothing left behind is orphaned and a re-run of the same input finishes the job.
for ((i = ${#plan_ids[@]} - 1; i >= 0; i--)); do
  if [[ "$DRY_RUN" == "true" ]]; then
    echo "Dry run: would delete ${image} version ${plan_ids[i]}: ${plan_text[i]}"
  elif gh api --method DELETE "${api}/${plan_ids[i]}" >/dev/null; then
    echo "Deleted ${image} version ${plan_ids[i]}: ${plan_text[i]}"
  else
    echo "::error::deleting ${image} version ${plan_ids[i]} failed; not deleted (re-run to finish):" >&2
    for ((j = i; j >= 0; j--)); do echo "  ${plan_ids[j]}: ${plan_text[j]}" >&2; done
    exit 1
  fi
done
