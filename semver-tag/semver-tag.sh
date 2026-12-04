#!/usr/bin/env bash
# Mirrors anothrNick/github-tag-action 1.75.0 for the options Stakater uses
# (DEFAULT_BUMP, WITH_V, CUSTOM_TAG, DRY_RUN; repo tag context, "compare" history, API tagging).
set -euo pipefail

for pair in "with-v=$WITH_V" "dry-run=$DRY_RUN"; do
  [[ "${pair#*=}" == "true" || "${pair#*=}" == "false" ]] ||
    { echo "::error::input ${pair%%=*} must be true or false, got '${pair#*=}'"; exit 1; }
done
# custom-tag is any safe tag name, not only semver: callers create merge-<n> and chart-v<x.y.z>.
if [[ -n "$CUSTOM_TAG" ]] && ! { [[ "$CUSTOM_TAG" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$ ]] && git check-ref-format "refs/tags/${CUSTOM_TAG}"; }; then
  echo "::error::input custom-tag '$CUSTOM_TAG' is not a valid tag name (letters, digits, . _ -)"
  exit 1
fi
case "$DEFAULT_BUMP" in major | minor | patch | none) ;; *)
  echo "::error::default-bump must be major, minor, patch or none, got '$DEFAULT_BUMP'"; exit 1 ;;
esac
prefix=""
[[ "$WITH_V" == "true" ]] && prefix="v"

if git remote get-url origin >/dev/null 2>&1; then
  git fetch --tags --quiet origin
fi

# Latest tag by version order that is exactly X.Y.Z (with-v: vX.Y.Z or X.Y.Z, as upstream).
tag_re='^[0-9]+\.[0-9]+\.[0-9]+$'
[[ -n "$prefix" ]] && tag_re='^v?[0-9]+\.[0-9]+\.[0-9]+$'
tag=$(git tag --list --sort=-v:refname | grep -E "$tag_re" | head -n 1 || true)
[[ -n "$tag" ]] || tag="${prefix}0.0.0"
tag_commit=$(git rev-list -n 1 "$tag" 2>/dev/null || true)
commit=$(git rev-parse HEAD)
echo "old_tag=${tag}" >> "$GITHUB_OUTPUT"

if [[ "$tag_commit" == "$commit" && -z "$CUSTOM_TAG" ]]; then
  echo "No new commits since ${tag}; not tagging."
  echo "new_tag=${tag}" >> "$GITHUB_OUTPUT"
  exit 0
fi

log=""
[[ -n "$tag_commit" ]] && log=$(git log "${tag_commit}..${commit}" --format=%B)
case "$log" in
  *"#major"*) part="major" ;;
  *"#minor"*) part="minor" ;;
  *"#patch"*) part="patch" ;;
  *"#none"*) part="none" ;;
  *) part="$DEFAULT_BUMP" ;;
esac

IFS=. read -r major minor patch <<<"${tag#"$prefix"}"
case "$part" in
  major) new="${prefix}$((major + 1)).0.0" ;;
  minor) new="${prefix}${major}.$((minor + 1)).0" ;;
  patch) new="${prefix}${major}.${minor}.$((patch + 1))" ;;
  none) new="$tag" ;;
esac
[[ -n "$CUSTOM_TAG" ]] && new="$CUSTOM_TAG"
echo "Bump ${part}: ${tag} -> ${new}"
echo "new_tag=${new}" >> "$GITHUB_OUTPUT"

if [[ "$DRY_RUN" == "true" || ( "$part" == "none" && -z "$CUSTOM_TAG" ) ]]; then
  exit 0
fi

gh api --method POST "repos/${GITHUB_REPOSITORY}/git/refs" -f "ref=refs/tags/${new}" -f "sha=${commit}" >/dev/null
echo "Created tag ${new} at ${commit}"
