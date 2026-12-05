#!/usr/bin/env bash
# Vendor a JavaScript GitHub Action at a release tag into this repo (ADR-003).
#
# Usage: hack/vendor.sh [--allow-young <reason>] [--retag <reason>] <owner/repo> <tag> <dir>
#
# <owner/repo>: owner must be in ALLOWED_OWNERS (actions, and step-security for harden-runner; ADR-003 rev 2).
# <dir> is a top-level directory name of this repo (^[a-z0-9][a-z0-9-]*$), new or already vendored.
# Copies only action.yml|action.yaml, dist/ and LICENSE* from the upstream tag and writes
# <dir>/UPSTREAM. Re-running for the same tag and commit is a no-op.
#
# Refuses:
#   - a tag whose GitHub release was published less than 7 days ago, or that has no published
#     release (cooldown), unless --allow-young "<reason>", which records the reason in UPSTREAM
#     (hack/verify-vendored.sh skips the age check in CI only for an UPSTREAM that carries it).
#     ⚠️ Residual trust: published_at is set by GitHub, not the tagger, but we trust GitHub's API,
#     and an existing release's tag can later be force-moved to new code. The moved-tag check
#     below only catches that for tags already vendored here; on a first vendor, review the diff.
#   - a tag that points to a different commit than the one recorded in <dir>/UPSTREAM (tag moved
#     upstream), unless --retag "<reason>", which records the reason in UPSTREAM.
#   - anything but a node action whose main/pre/post live under dist/ (a leading ./ is allowed), any `uses` key, and
#     duplicate keys in action.yml (YAML parsers disagree on which one wins).
#   - symlinks among the copied files.
#
# Env, for hack/vendor_test.sh only: VENDOR_ROOT (default: this repo), VENDOR_GIT_BASE (a file://
# URL; default https://github.com). Needs git, ruby, and gh (authenticated) unless --allow-young.
set -euo pipefail

COOLDOWN_DAYS=7
ALLOWED_OWNERS="actions step-security"
die() { echo "vendor.sh: $*" >&2; exit 1; }
usage() { echo "usage: $0 [--allow-young <reason>] [--retag <reason>] <owner/repo> <tag> <dir>" >&2; exit 2; }

allow_young=""
retag=""
args=()
while [ $# -gt 0 ]; do
  case "$1" in
    --allow-young | --retag)
      if [ $# -lt 2 ] || [ -z "$2" ] || [[ "$2" == -* ]]; then usage; fi
      [[ "$2" != *$'\n'* ]] || die "$1 reason must be one line"
      if [ "$1" = --retag ]; then retag="$2"; else allow_young="$2"; fi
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
owner="${repo%%/*}"
[[ " $ALLOWED_OWNERS " == *" $owner "* ]] || die "owner not allowed: $owner (allowed: $ALLOWED_OWNERS); widening this is an ADR-003 change"
if [ -n "${VENDOR_GIT_BASE:-}" ] && [[ "$VENDOR_GIT_BASE" != file://* ]]; then
  die "VENDOR_GIT_BASE must be a file:// URL (tests only), got: $VENDOR_GIT_BASE"
fi

root="${VENDOR_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
dir="$root/$name"
url="${VENDOR_GIT_BASE:-https://github.com}/${repo}.git"
if [ -e "$dir" ] && [ ! -f "$dir/UPSTREAM" ]; then
  die "$name exists and is not vendored (no $name/UPSTREAM); refusing to overwrite it"
fi

# Moved tag: same repo+tag recorded with another commit needs --retag.
old_commit="" old_vendored="" old_retag=""
if [ -f "$dir/UPSTREAM" ] && grep -qxF "repo: $repo" "$dir/UPSTREAM" && grep -qxF "tag: $tag" "$dir/UPSTREAM"; then
  old_commit="$(sed -n 's/^commit: //p' "$dir/UPSTREAM")"
  old_vendored="$(sed -n 's/^vendored: //p' "$dir/UPSTREAM")"
  old_retag="$(sed -n 's/^retag: //p' "$dir/UPSTREAM")"
fi

# Cooldown on the GitHub release date, which the tagger cannot set.
if [ -z "$allow_young" ]; then
  published="$(gh api "repos/${repo}/releases/tags/${tag}" --jq '.published_at // empty' 2>/dev/null)" \
    || die "no published GitHub release for $repo@$tag (or gh api failed); cannot prove its age, pass --allow-young \"<reason>\" to override"
  [ -n "$published" ] || die "no published GitHub release for $repo@$tag (draft?); cannot prove its age, pass --allow-young \"<reason>\" to override"
  age_days="$(ruby -rtime -e 'puts ((Time.now - Time.iso8601(ARGV[0])) / 86400).floor' "$published")" \
    || die "cannot parse release published_at: $published"
  if [ "$age_days" -lt 0 ]; then
    die "release $repo@$tag published_at $published is in the future; refusing (clock skew or bad data)"
  fi
  if [ "$age_days" -lt "$COOLDOWN_DAYS" ]; then
    die "release $repo@$tag was published ${age_days}d ago (< ${COOLDOWN_DAYS}d cooldown); pass --allow-young \"<reason>\" to override"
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
  text = File.read(ARGV[0])
  # Keys compared case-insensitively: the runner reads action.yml keys that way.
  def check_ast(n, dups = [])
    abort "YAML aliases are not allowed in action.yml" if n.is_a?(Psych::Nodes::Alias)
    if n.is_a?(Psych::Nodes::Mapping)
      keys = n.children.each_slice(2).map { |k, _| (k.respond_to?(:value) ? k.value : k.to_s).downcase }
      dups.concat(keys.select { |k| keys.count(k) > 1 }.uniq)
    end
    (n.children || []).each { |c| check_ast(c, dups) }
    dups
  end
  begin
    d = check_ast(Psych.parse_stream(text))
    y = YAML.safe_load(text) || {}
  rescue Psych::Exception => e
    abort "not valid YAML: #{e.message}"
  end
  abort "duplicate keys (case-insensitive): #{d.uniq.join(", ")}" unless d.empty?
  def uses?(n)
    return n.keys.any? { |k| k.to_s.casecmp?("uses") } || n.values.any? { |v| uses?(v) } if n.is_a?(Hash)
    n.is_a?(Array) && n.any? { |v| uses?(v) }
  end
  abort "action has a \"uses\" key; nested actions need manual rewiring" if uses?(y)
  r = y["runs"]
  abort "runs is missing" unless r.is_a?(Hash)
  abort "runs.using is #{r["using"].inspect}, want node<N> (docker/composite are not vendored)" unless r["using"].to_s =~ /\Anode\d+\z/
  abort "runs.main is missing" unless r["main"]
  %w[main pre post].each do |k|
    next unless r.key?(k)
    p = r[k].to_s.sub(%r{\A(\./)+}, "") # "./dist/x" is "dist/x" to the runner
    abort "runs.#{k} is #{r[k].to_s.inspect}, want a file under dist/" unless p.start_with?("dist/") && !p.split("/").include?("..")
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
  if [ -n "$allow_young" ]; then printf 'allow-young: %s\n' "$allow_young"; fi
} > "$dir/UPSTREAM"
echo "vendored $repo@$tag ($commit) into $name"
