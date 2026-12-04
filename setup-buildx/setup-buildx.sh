#!/usr/bin/env bash
# Create, bootstrap and select a docker-container buildx builder.
# Inputs come from env: IMAGE, DRIVER_OPTS (one key=value per line), BUILDKITD_FLAGS.
set -euo pipefail
fail() { echo "::error::setup-buildx: $*"; exit 1; }
pinned() { [[ "$1" =~ @sha256:[0-9a-f]{64}$ ]]; }

trim() { local v="$1"; v="${v#"${v%%[![:space:]]*}"}"; printf '%s' "${v%"${v##*[![:space:]]}"}"; }

# buildx reads each --driver-opt as a CSV record and a later image= wins, so check every field the
# way buildx will see it: no quoting at all, split on ',', key compared trimmed and case-insensitive.
image=""; images=0
opts=()
while IFS= read -r opt; do
  opt="$(trim "$opt")"
  [[ -z "$opt" ]] && continue
  [[ "$opt" != *[\"\']* ]] || fail "driver-opts: quotes are not supported, got '$opt'"
  IFS=, read -r -a fields <<< "$opt"
  for f in "${fields[@]}"; do
    key="$(trim "${f%%=*}")"
    if [[ "$(tr "[:upper:]" "[:lower:]" <<< "$key")" == image ]]; then
      images=$((images + 1))
      image="$(trim "${f#*=}")"
      [[ "$f" == *=* ]] || image=""
    fi
  done
  opts+=("--driver-opt=$opt")
done <<< "${DRIVER_OPTS:-}"
(( images <= 1 )) || fail "driver-opts: more than one image= given"
if (( images == 0 )); then
  image="${IMAGE:-}"
  [[ -z "$image" ]] || opts=("--driver-opt=image=$image" "${opts[@]}")
fi

[[ -n "$image" ]] || fail "no BuildKit image given"
pinned "$image" || fail "BuildKit image must be pinned by digest (<image>@sha256:<64 hex>), got '$image'"

name="builder-$(cat /proc/sys/kernel/random/uuid)"
args=(buildx create "--name=$name" --driver=docker-container --use "${opts[@]}")
if [[ -n "${BUILDKITD_FLAGS:-}" ]]; then args+=("--buildkitd-flags=$BUILDKITD_FLAGS"); fi
docker "${args[@]}"
docker buildx inspect --bootstrap "$name"
echo "name=$name" >> "$GITHUB_OUTPUT"
