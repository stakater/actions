#!/usr/bin/env bash
# Create, bootstrap and select a docker-container buildx builder.
# Inputs come from env: IMAGE, DRIVER_OPTS (one key=value per line), BUILDKITD_FLAGS.
set -euo pipefail
fail() { echo "::error::setup-buildx: $*"; exit 1; }
pinned() { [[ "$1" =~ @sha256:[0-9a-f]{64}$ ]]; }

image="${IMAGE:-}"
opts=()
while IFS= read -r opt; do
  opt="${opt#"${opt%%[![:space:]]*}"}"; opt="${opt%"${opt##*[![:space:]]}"}"
  [[ -z "$opt" ]] && continue
  if [[ "$opt" == image=* ]]; then image="${opt#image=}"; continue; fi
  opts+=("--driver-opt=$opt")
done <<< "${DRIVER_OPTS:-}"

[[ -n "$image" ]] || fail "no BuildKit image given"
pinned "$image" || fail "BuildKit image must be pinned by digest (<image>@sha256:<64 hex>), got '$image'"

name="builder-$(cat /proc/sys/kernel/random/uuid)"
args=(buildx create "--name=$name" --driver=docker-container --use "--driver-opt=image=$image" "${opts[@]}")
if [[ -n "${BUILDKITD_FLAGS:-}" ]]; then args+=("--buildkitd-flags=$BUILDKITD_FLAGS"); fi
docker "${args[@]}"
docker buildx inspect --bootstrap "$name"
echo "name=$name" >> "$GITHUB_OUTPUT"
