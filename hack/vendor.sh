#!/usr/bin/env bash
# Vendor a JavaScript GitHub Action at a release tag into this repo (SA-9916, ADR-003).
#
# Usage: hack/vendor.sh [--allow-young] [--retag <reason>] <owner/repo> <tag> <dir>
#
# <dir> is a top-level directory name of this repo (^[a-z0-9][a-z0-9-]*$).
# Copies only action.yml|action.yaml, dist/ and LICENSE* from the upstream tag and writes
# <dir>/UPSTREAM. Re-running for the same tag and commit is a no-op.
#
# Refuses:
#   - a tag whose GitHub release was published less than 7 days ago, or that has no published
#     release (cooldown), unless --allow-young.
#     ⚠️ Residual trust: published_at is set by GitHub, not the tagger, but we trust GitHub's API,
#     and an existing release's tag can later be force-moved to new code. The moved-tag check
#     below only catches that for tags already vendored here; on a first vendor, review the diff.
#   - a tag that points to a different commit than the one recorded in <dir>/UPSTREAM (tag moved
#     upstream), unless --retag "<reason>", which records the reason in UPSTREAM.
#   - anything but a node action whose main/pre/post live under dist/, and any `uses` key.
#   - symlinks among the copied files.
#
# Env: VENDOR_ROOT (default: this repo), VENDOR_GIT_BASE (default: https://github.com); both are
# for hack/vendor_test.sh. Needs git, ruby, and gh (authenticated) unless --allow-young.
set -euo pipefail

COOLDOWN_DAYS=7
die() { echo "vendor.sh: $*" >&2; exit 1; }
usage() { echo "usage: $0 [--allow-young] [--retag <reason>] <owner/repo> <tag> <dir>" >&2; exit 2; }

allow_young=false
retag=""
args=()
while [ $# -gt 0 ]; do
  case "$1" in
    --allow-young) allow_young=true ;;
    --retag)
      if [ $# -lt 2 ] || [ -z "$2" ]; then usage; fi
      retag="$2"
      shift
      ;;
    -*) echo "unknown flag: $1" >&2; usage ;;
    *) args+=("$1") ;;
  esac
  shift
done
[ "${#args[@]}" -eq 3 ] || usage
repo="${args[0]}" tag="${args[1]}" name="${args[2]}"
if ! [[ "$repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || [[ "$repo" == *..* ]]; then die "bad repo: $repo (want owner/name)"; fi
[[ "$tag" =~ ^[A-Za-z0-9_.+-]+$ ]] || die "bad tag: $tag"
[[ "$name" =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "bad dir: $name (want a top-level name matching ^[a-z0-9][a-z0-9-]*\$)"
[[ "$retag" != *$'\n'* ]] || die "--retag reason must be one line"

root="${VENDOR_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
dir="$root/$name"
url="${VENDOR_GIT_BASE:-https://github.com}/${repo}.git"

# Moved tag: same repo+tag recorded with another commit needs --retag.
old_commit="" old_vendored="" old_retag=""
if [ -f "$dir/UPSTREAM" ] && grep -qxF "repo: $repo" "$dir/UPSTREAM" && grep -qxF "tag: $tag" "$dir/UPSTREAM"; then
  old_commit="$(sed -n 's/^commit: //p' "$dir/UPSTREAM")"
  old_vendored="$(sed -n 's/^vendored: //p' "$dir/UPSTREAM")"
  old_retag="$(sed -n 's/^retag: //p' "$dir/UPSTREAM")"
fi

# Cooldown on the GitHub release date, which the tagger cannot set.
if [ "$allow_young" != true ]; then
  published="$(gh api "repos/${repo}/releases/tags/${tag}" --jq '.published_at // empty' 2>/dev/null)" \
    || die "no published GitHub release for $repo@$tag (or gh api failed); cannot prove its age, pass --allow-young to override"
  [ -n "$published" ] || die "no published GitHub release for $repo@$tag (draft?); cannot prove its age, pass --allow-young to override"
  age_days="$(ruby -rtime -e 'puts ((Time.now - Time.iso8601(ARGV[0])) / 86400).floor' "$published")" \
    || die "cannot parse release published_at: $published"
  if [ "$age_days" -lt "$COOLDOWN_DAYS" ]; then
    die "release $repo@$tag was published ${age_days}d ago (< ${COOLDOWN_DAYS}d cooldown); pass --allow-young to override"
  fi
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
src="$tmp/src"

# Remote's view of the tag; for an annotated tag the peeled "^{}" line sorts last and wins.
remote="$(git ls-remote "$url" "refs/tags/${tag}" "refs/tags/${tag}^{}" | sort -k2 | tail -n1 | cut -f1)"
[ -n "$remote" ] || die "tag $tag not found on $url"
git -c advice.detachedHead=false clone -q --depth 1 --branch "$tag" "$url" "$src" 2>"$tmp/clone.err" \
  || { cat "$tmp/clone.err" >&2; die "clone of $repo@$tag failed"; }
commit="$(git -C "$src" rev-parse "refs/tags/${tag}^{commit}")"
[ "$commit" = "$remote" ] || die "ls-remote mismatch: tag $tag is $commit in the clone but $remote on the remote"

if [ -n "$old_commit" ] && [ "$old_commit" != "$commit" ]; then
  [ -n "$retag" ] || die "tag moved upstream: was $old_commit now $commit; review the diff and pass --retag \"<reason>\""
fi

manifest=""
for f in action.yml action.yaml; do
  if [ -e "$src/$f" ] || [ -L "$src/$f" ]; then manifest="$f"; break; fi
done
[ -n "$manifest" ] || die "$repo@$tag has no action.yml/action.yaml"
if [ ! -d "$src/dist" ] || [ -L "$src/dist" ]; then die "$repo@$tag has no dist/ directory"; fi

# Symlinks could make a copied path point outside the vendored tree.
links="$(find "$src/$manifest" "$src/dist" "$src"/LICENSE* -type l 2>/dev/null || true)"
[ -z "$links" ] || die "symlink among copied files, refusing: ${links//$src\//}"

# A node action whose code is all under dist/, and no `uses` anywhere (it would resolve
# against the caller's workspace or pull a third-party action).
ruby -ryaml -e '
  y = YAML.safe_load(File.read(ARGV[0])) || {}
  def uses?(n)
    return n.key?("uses") || n.values.any? { |v| uses?(v) } if n.is_a?(Hash)
    n.is_a?(Array) && n.any? { |v| uses?(v) }
  end
  abort "action has a \"uses\" key; nested actions need manual rewiring" if uses?(y)
  r = y["runs"]
  abort "runs is missing" unless r.is_a?(Hash)
  abort "runs.using is #{r["using"].inspect}, want node<N> (docker/composite are not vendored)" unless r["using"].to_s =~ /\Anode\d+\z/
  abort "runs.main is missing" unless r["main"]
  %w[main pre post].each do |k|
    next unless r.key?(k)
    p = r[k].to_s
    abort "runs.#{k} is #{p.inspect}, want a file under dist/" unless p.start_with?("dist/") && !p.split("/").include?("..")
    abort "runs.#{k} #{p} does not exist" unless File.file?(File.join(ARGV[1], p))
  end
' "$src/$manifest" "$src" 2>"$tmp/yaml.err" || die "$repo@$tag $manifest refused: $(cat "$tmp/yaml.err")"

vendored="$(date -u +%Y-%m-%d)"
record_retag=""
if [ -n "$old_commit" ] && [ "$old_commit" = "$commit" ]; then
  vendored="$old_vendored"
  record_retag="$old_retag"
fi
[ -z "$retag" ] || record_retag="$retag"

mkdir -p "$dir"
rm -rf "$dir/dist" "$dir/action.yml" "$dir/action.yaml" "$dir"/LICENSE*
cp "$src/$manifest" "$dir/"
cp -R "$src/dist" "$dir/dist"
for f in "$src"/LICENSE*; do
  if [ -f "$f" ]; then cp "$f" "$dir/"; fi
done
{
  printf 'repo: %s\ntag: %s\ncommit: %s\nvendored: %s\n' "$repo" "$tag" "$commit" "$vendored"
  if [ -n "$record_retag" ]; then printf 'retag: %s\n' "$record_retag"; fi
} > "$dir/UPSTREAM"
echo "vendored $repo@$tag ($commit) into $name"
