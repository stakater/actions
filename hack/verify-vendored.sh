#!/usr/bin/env bash
# CI gate for vendored actions (ADR-003), run by test-vendored.yaml on every PR and weekly:
#   1. every node action anywhere in the tree (nested and hidden dirs included; keys and `using`
#      compared case-insensitively, as the runner does) is in a top-level dir whose name vendor.sh
#      accepts, with an UPSTREAM;
#   2. re-vendoring each of those dirs, and every dir with an UPSTREAM (one list), reproduces the committed tree byte for byte (ignored files
#      included), and a tag that moved upstream fails;
#   3. the 7-day cooldown is re-checked against the GitHub release date, unless UPSTREAM records
#      an `allow-young: <reason>`.
# Env: VENDOR_ROOT (default: this repo; must be a git work tree). Needs gh with a token for (3).
set -euo pipefail

root="${VENDOR_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
export VENDOR_ROOT="$root"
vendor="$(cd "$(dirname "$0")" && pwd)/vendor.sh"

# Prints the vendored dirs, one per line; refuses anything vendor.sh could not have produced.
vendored="$(ruby -ryaml -rdate -e '
  root = ARGV[0]
  def get(h, key)
    return nil unless h.is_a?(Hash)
    k = h.keys.find { |x| x.to_s.casecmp?(key) }
    k.nil? ? nil : h[k]
  end
  files = Dir.glob("**/action.{yml,yaml}", File::FNM_DOTMATCH, base: root)
             .map { |f| f.sub(%r{\A(\./)+}, "") }
             .reject { |f| f.split("/").include?(".git") }.uniq.sort
  bad = []
  dirs = []
  files.each do |f|
    begin
      y = YAML.safe_load(File.read(File.join(root, f)), permitted_classes: [Date])
    rescue StandardError => e
      abort "cannot parse #{f}: #{e.message}"
    end
    runs = get(y, "runs")
    next unless get(runs, "using").to_s =~ /\Anode/i
    d = File.dirname(f)
    if d !~ /\A[a-z0-9][a-z0-9-]*\z/
      bad << "#{f} (node action not in a top-level dir vendor.sh accepts)"
    elsif !File.file?(File.join(root, d, "UPSTREAM"))
      bad << "#{f} (no UPSTREAM)"
    else
      dirs << d
    end
  end
  # Every UPSTREAM is re-vendored too, so an action rewritten to something else is still compared.
  Dir.glob("**/UPSTREAM", File::FNM_DOTMATCH, base: root).map { |f| f.sub(%r{\A(\./)+}, "") }
     .reject { |f| f.split("/").include?(".git") }.each do |f|
    d = File.dirname(f)
    if d =~ /\A[a-z0-9][a-z0-9-]*\z/ then dirs << d else bad << "#{f} (UPSTREAM not in a top-level dir vendor.sh accepts)" end
  end
  abort "node actions not vendored by hack/vendor.sh: #{bad.join("; ")}" unless bad.empty?
  puts dirs.uniq.sort
' "$root")"

while IFS= read -r d; do
  [ -n "$d" ] || continue
  f="$root/$d/UPSTREAM"
  repo="$(sed -n 's/^repo: //p' "$f")"
  tag="$(sed -n 's/^tag: //p' "$f")"
  allow="$(sed -n 's/^allow-young: //p' "$f")"
  args=()
  if [ -n "$allow" ]; then args=(--allow-young "$allow"); fi
  # </dev/null: git, gh and ruby must not eat the rest of the loop's input
  "$vendor" ${args[@]+"${args[@]}"} "$repo" "$tag" "$d" </dev/null
done <<< "$vendored"

# --ignored: a .gitignore entry must not hide an extra or missing vendored file.
changes="$(git -C "$root" status --porcelain --ignored --untracked-files=all)"
if [ -n "$changes" ]; then
  echo "verify-vendored.sh: vendored files differ from upstream:" >&2
  echo "$changes" >&2
  exit 1
fi
echo "ok: every node action is vendored and matches upstream"
