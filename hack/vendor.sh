#!/usr/bin/env bash
# Vendor a JavaScript GitHub Action at a release tag into this repo (SA-9916).
#
# Usage: hack/vendor.sh [--allow-young] <owner/repo> <tag> <dir>
#
# Copies only action.yml|action.yaml, dist/ and LICENSE* from the upstream tag and
# writes <dir>/UPSTREAM. Refuses tags younger than 7 days unless --allow-young.
# Re-running for the same tag is a no-op (the vendored date is kept).
# VENDOR_GIT_BASE overrides https://github.com (used by hack/vendor_test.sh).
set -euo pipefail

COOLDOWN_DAYS=7
allow_young=false
args=()
for a in "$@"; do
  case "$a" in
    --allow-young) allow_young=true ;;
    -*) echo "unknown flag: $a" >&2; exit 2 ;;
    *) args+=("$a") ;;
  esac
done
if [ "${#args[@]}" -ne 3 ]; then
  echo "usage: $0 [--allow-young] <owner/repo> <tag> <dir>" >&2
  exit 2
fi
repo="${args[0]}" tag="${args[1]}" dir="${args[2]}"
[[ "$repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || { echo "bad repo: $repo" >&2; exit 2; }
url="${VENDOR_GIT_BASE:-https://github.com}/${repo}.git"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

git -c advice.detachedHead=false clone -q --depth 1 --branch "$tag" "$url" "$tmp/src"
commit="$(git -C "$tmp/src" rev-parse "refs/tags/${tag}^{commit}")"
# Cross-check the clone against the remote's peeled tag (annotated: "^{}" line wins).
remote="$(git ls-remote "$url" "refs/tags/${tag}" "refs/tags/${tag}^{}" | sort -k2 | tail -n1 | cut -f1)"
if [ "$commit" != "$remote" ]; then
  echo "tag $tag resolves to $commit in clone but $remote on remote" >&2
  exit 1
fi

# creatordate = tagger date for annotated tags, commit date for lightweight ones.
created="$(git -C "$tmp/src" for-each-ref --format='%(creatordate:unix)' "refs/tags/${tag}")"
age_days=$(( ($(date +%s) - created) / 86400 ))
if [ "$age_days" -lt "$COOLDOWN_DAYS" ] && [ "$allow_young" != true ]; then
  echo "tag $tag is ${age_days}d old (< ${COOLDOWN_DAYS}d cooldown); pass --allow-young to override" >&2
  exit 1
fi

src="$tmp/src"
manifest=""
for f in action.yml action.yaml; do
  [ -f "$src/$f" ] && manifest="$f" && break
done
[ -n "$manifest" ] || { echo "$repo@$tag has no action.yml/action.yaml" >&2; exit 1; }
if grep -qE '^[[:space:]-]*uses:' "$src/$manifest"; then
  echo "$repo@$tag $manifest calls other actions (uses:); rewire to this repo by hand" >&2
  exit 1
fi
[ -d "$src/dist" ] || { echo "$repo@$tag has no dist/" >&2; exit 1; }
if [ -n "$(find "$src/dist" -type l)" ]; then
  echo "$repo@$tag dist/ contains symlinks; refusing" >&2
  exit 1
fi

vendored="$(date -u +%Y-%m-%d)"
if [ -f "$dir/UPSTREAM" ] \
  && grep -qxF "repo: $repo" "$dir/UPSTREAM" \
  && grep -qxF "tag: $tag" "$dir/UPSTREAM" \
  && grep -qxF "commit: $commit" "$dir/UPSTREAM"; then
  vendored="$(sed -n 's/^vendored: //p' "$dir/UPSTREAM")"
fi

mkdir -p "$dir"
rm -rf "$dir/dist" "$dir/action.yml" "$dir/action.yaml" "$dir"/LICENSE*
cp "$src/$manifest" "$dir/"
cp -R "$src/dist" "$dir/dist"
for f in "$src"/LICENSE*; do
  [ -e "$f" ] && cp "$f" "$dir/"
done
printf 'repo: %s\ntag: %s\ncommit: %s\nvendored: %s\n' "$repo" "$tag" "$commit" "$vendored" > "$dir/UPSTREAM"
echo "vendored $repo@$tag ($commit) into $dir"
