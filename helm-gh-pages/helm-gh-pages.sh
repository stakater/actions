#!/usr/bin/env bash
# Same flow as stefanprodan/helm-gh-pages v1.7.0: find charts, update dependencies, lint,
# package, then merge them into index.yaml on the pages branch and push.
set -euo pipefail

[[ "$LINTING" == "on" || "$LINTING" == "off" ]] || { echo "::error::input linting must be on or off, got '$LINTING'"; exit 1; }
# target_dir is a path inside the pages checkout: relative, and never climbing out of it.
if [[ -z "$TARGET_DIR" || "$TARGET_DIR" == /* || "/${TARGET_DIR}/" == */../* ]]; then
  echo "::error::input target_dir must be a relative path without '..', got '$TARGET_DIR'"
  exit 1
fi
if [[ -z "$BRANCH" ]] || ! git check-ref-format --branch "$BRANCH" >/dev/null 2>&1; then
  echo "::error::input branch '$BRANCH' is not a valid branch name"
  exit 1
fi
command -v helm >/dev/null || { echo "::error::helm not found on PATH; install it first (e.g. stakater/actions setup-helm)"; exit 1; }
[[ "$OWNER/$REPOSITORY" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || { echo "::error::invalid owner/repository '$OWNER/$REPOSITORY'"; exit 1; }

charts_url="${CHARTS_URL:-https://${OWNER}.github.io/${REPOSITORY}}"
[[ "$TARGET_DIR" == "." || "$TARGET_DIR" == "docs" ]] || charts_url="${charts_url}/${TARGET_DIR}"

charts=()
for dir in "${CHARTS_DIR%/}"/*/; do
  dir="${dir%/}"
  if [[ -f "${dir}/Chart.yaml" ]]; then charts+=("$dir"); echo "Found chart ${dir}"; fi
done
(( ${#charts[@]} > 0 )) || { echo "::error::no chart directories found in ${CHARTS_DIR}"; exit 1; }

packaged=$(mktemp -d)
for chart in "${charts[@]}"; do
  helm dependency update "$chart"
done
[[ "$LINTING" == "off" ]] || helm lint "${charts[@]}"
helm package "${charts[@]}" --destination "$packaged"
names=$(cd "$packaged" && echo *.tgz)

auth=$(printf 'x-access-token:%s' "$TOKEN" | base64 | tr -d '\n')
echo "::add-mask::${auth}"
export GIT_CONFIG_COUNT=2 \
  GIT_CONFIG_KEY_0="http.https://github.com/.extraheader" GIT_CONFIG_VALUE_0="" \
  GIT_CONFIG_KEY_1="http.https://github.com/.extraheader" GIT_CONFIG_VALUE_1="AUTHORIZATION: basic ${auth}"

site=$(mktemp -d)
git clone -q --branch "$BRANCH" "https://github.com/${OWNER}/${REPOSITORY}.git" "$site"
mkdir -p "${site}/${TARGET_DIR}"
if [[ -f "${site}/${TARGET_DIR}/index.yaml" ]]; then
  echo "Found index, merging changes"
  helm repo index "$packaged" --url "$charts_url" --merge "${site}/${TARGET_DIR}/index.yaml"
  mv -f "$packaged"/*.tgz "${site}/${TARGET_DIR}/"
  mv -f "${packaged}/index.yaml" "${site}/${TARGET_DIR}/index.yaml"
else
  echo "No index found, generating a new one"
  mv -f "$packaged"/*.tgz "${site}/${TARGET_DIR}/"
  helm repo index "${site}/${TARGET_DIR}" --url "$charts_url"
fi

git -C "$site" add "$TARGET_DIR"
git -C "$site" -c user.name="$COMMIT_USERNAME" -c user.email="$COMMIT_EMAIL" commit -q -m "Publish ${names}"
git -C "$site" push -q origin "$BRANCH"
echo "Published ${names} to ${OWNER}/${REPOSITORY}@${BRANCH}:${TARGET_DIR}"
