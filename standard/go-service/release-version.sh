#!/usr/bin/env bash
# Validates a maintainer-dispatched release version (go-service release, ST.1b).
# In:  VERSION (X.Y.Z or X.Y.Z-pre, leading v optional); existing tags on stdin, one per
#      line (names, or `git ls-remote --tags` lines). GITHUB_OUTPUT.
# Out: tag=vX.Y.Z[-pre], version=X.Y.Z[-pre], prerelease=true|false.
# Fails unless the version is SemVer without build metadata, its tag does not exist, and
# it is greater than the highest existing release of the same major line.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
semver="$here/../../check-semver-increased/check-semver-increased.sh"

die() { echo "::error::$*" >&2; exit 1; }

# increased <a> <b>: 0 if a > b, 1 if not, 2 if either is not SemVer.
increased() {
  local out rc=0
  out="$(mktemp)"
  CURRENT="$1" PREVIOUS="$2" ALLOW_PRE=true GITHUB_OUTPUT="$out" bash "$semver" >/dev/null 2>&1 || rc=2
  if [[ "$rc" == 0 ]]; then grep -qx 'is-version-increased=true' "$out" || rc=1; fi
  rm -f "$out"
  return "$rc"
}

raw="${VERSION-}"
v="${raw#v}"
rc=0
[[ -n "$v" && "$v" != v* ]] && { increased "$v" 0.0.0 || rc=$?; } || rc=2
[[ "$rc" != 2 ]] || die "version '$raw' is not a semantic version (X.Y.Z or X.Y.Z-pre)"
[[ "$v" != *+* ]] || die "version '$raw' has build metadata (+...); release versions must not"

tag="v$v"
prerelease=false
[[ "$v" == *-* ]] && prerelease=true

existing="$(sed -E 's#^.*[[:space:]]##; s#^refs/tags/##; s#\^\{\}$##' | sort -u)"
if grep -qxF "$tag" <<<"$existing"; then die "tag $tag already exists"; fi

# Highest existing release of the same major line (other tags, e.g. chart-v*, are ignored).
major="${v%%.*}"
highest=""
while IFS= read -r t; do
  [[ "$t" =~ ^v${major}\.[0-9]+\.[0-9]+ ]] || continue
  if [[ -z "$highest" ]]; then
    increased "${t#v}" 0.0.0 || [[ $? == 1 ]] || continue # skip tags that are not SemVer
    highest="$t"
  elif increased "${t#v}" "${highest#v}"; then
    highest="$t"
  fi
done <<<"$existing"

if [[ -n "$highest" ]] && ! increased "$v" "${highest#v}"; then
  die "version $tag must be greater than $highest, the last release of the v${major} line"
fi

{
  echo "tag=$tag"
  echo "version=$v"
  echo "prerelease=$prerelease"
} >>"$GITHUB_OUTPUT"
echo "release $tag (prerelease=$prerelease; previous on this line: ${highest:-none})"
