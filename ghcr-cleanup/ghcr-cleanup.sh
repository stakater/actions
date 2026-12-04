#!/usr/bin/env bash
# For each tag: find the GHCR package version carrying it, delete that version and, for a
# multi-arch index, the untagged platform/attestation manifests it references.
set -euo pipefail
shopt -s inherit_errexit

manifest_accept='application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json, application/vnd.oci.image.manifest.v1+json, application/vnd.docker.distribution.manifest.v2+json'

# Prints the digests a manifest references (empty for a single-platform image).
child_digests() { # owner package digest
  local token
  token=$(printf 'user = "x:%s"\n' "$GH_TOKEN" |
    curl -sSf --retry 3 -K - "https://ghcr.io/token?scope=repository:${1}/${2}:pull" | jq -r .token)
  echo "::add-mask::${token}"
  printf 'header = "Authorization: Bearer %s"\n' "$token" |
    curl -sSf --retry 3 -K - -H "Accept: ${manifest_accept}" "https://ghcr.io/v2/${1}/${2}/manifests/${3}" |
    jq -r '.manifests[]?.digest'
}

rc=0
while IFS= read -r entry; do
  entry="$(echo "$entry" | xargs)"
  [[ -n "$entry" ]] || continue
  # shellcheck disable=SC2153 # OWNER and PACKAGE come from the action env
  owner="$OWNER" package="$PACKAGE" tag="$entry"
  # Full reference ([ghcr.io/]owner/package[/sub]:tag): take owner and package from it.
  if [[ "$entry" == */* ]]; then
    ref="${entry#ghcr.io/}"
    [[ "$ref" == *:* ]] || { echo "::error::image reference '$entry' has no tag"; rc=1; continue; }
    tag="${ref##*:}" path="${ref%:*}"
    owner="${path%%/*}" package="${path#*/}"
  fi
  owner="${owner,,}" package="${package,,}"
  [[ "$tag" =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$ ]] || { echo "::error::invalid tag '$tag' in '$entry'"; rc=1; continue; }

  owner_type=$(gh api "users/${owner}" | jq -r .type)
  if [[ "$owner_type" == "Organization" ]]; then scope="orgs/${owner}"; else scope="users/${owner}"; fi
  api="${scope}/packages/container/${package//\//%2F}/versions"
  versions=$(gh api --paginate "${api}?per_page=100" | jq -s 'add // []')

  version=$(jq -c --arg t "$tag" 'map(select(.metadata.container.tags | index($t))) | first // empty' <<<"$versions")
  if [[ -z "$version" ]]; then
    echo "::warning::tag ${tag} not found in ghcr.io/${owner}/${package}; nothing to delete"
    continue
  fi
  others=$(jq -r --arg t "$tag" '.metadata.container.tags - [$t] | join(", ")' <<<"$version")
  if [[ -n "$others" ]]; then
    # Deleting the version would also delete these tags; refuse rather than surprise.
    echo "::error::ghcr.io/${owner}/${package}:${tag} shares its version with tags [${others}]; not deleting"
    rc=1
    continue
  fi

  digest=$(jq -r .name <<<"$version")
  ids=("$(jq -r .id <<<"$version")")
  descr=("${tag} (${digest})")
  children=$(child_digests "$owner" "$package" "$digest")
  for child in $children; do
    child_id=$(jq -r --arg d "$child" 'map(select(.name == $d and (.metadata.container.tags | length) == 0)) | first | .id // empty' <<<"$versions")
    if [[ -n "$child_id" ]]; then ids+=("$child_id"); descr+=("  child ${child}"); fi
  done

  for i in "${!ids[@]}"; do
    if [[ "$DRY_RUN" == "true" ]]; then
      echo "Dry run: would delete ghcr.io/${owner}/${package} version ${ids[i]}: ${descr[i]}"
    else
      gh api --method DELETE "${api}/${ids[i]}" >/dev/null
      echo "Deleted ghcr.io/${owner}/${package} version ${ids[i]}: ${descr[i]}"
    fi
  done
done < <(tr ',' '\n' <<<"$DELETE_TAGS")
exit "$rc"
