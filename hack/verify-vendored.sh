#!/usr/bin/env bash
# CI gate for vendored actions (ADR-003), run by test-vendored.yaml on every PR and weekly:
#   1. every node action anywhere in the tree (nested and hidden dirs included; `using` compared
#      case-insensitively, as the runner does) is a top-level dir with an UPSTREAM;
#   2. re-vendoring every UPSTREAM reproduces the committed tree byte for byte (ignored files
#      included), and a tag that moved upstream fails;
#   3. the 7-day cooldown is re-checked against the GitHub release date, unless UPSTREAM records
#      an `allow-young: <reason>`.
# Env: VENDOR_ROOT (default: this repo; must be a git work tree). Needs gh with a token for (3).
set -euo pipefail

root="${VENDOR_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
export VENDOR_ROOT="$root"
vendor="$(cd "$(dirname "$0")" && pwd)/vendor.sh"

ruby -ryaml -rdate -e '
  root = ARGV[0]
  files = Dir.glob("**/action.{yml,yaml}", File::FNM_DOTMATCH, base: root)
             .map { |f| f.sub(%r{\A(\./)+}, "") }
             .reject { |f| f.split("/").include?(".git") }.uniq.sort
  bad = []
  files.each do |f|
    begin
      y = YAML.safe_load(File.read(File.join(root, f)), permitted_classes: [Date])
    rescue StandardError => e
      abort "cannot parse #{f}: #{e.message}"
    end
    using = y.is_a?(Hash) && y["runs"].is_a?(Hash) ? y["runs"]["using"].to_s : ""
    next unless using =~ /\Anode/i
    d = File.dirname(f)
    if d == "." || d.include?("/")
      bad << "#{f} (node action not in a top-level dir)"
    elsif !File.file?(File.join(root, d, "UPSTREAM"))
      bad << "#{f} (no UPSTREAM)"
    end
  end
  abort "node actions not vendored by hack/vendor.sh: #{bad.join("; ")}" unless bad.empty?
' "$root"

shopt -s nullglob
for f in "$root"/*/UPSTREAM; do
  d="$(basename "$(dirname "$f")")"
  repo="$(sed -n 's/^repo: //p' "$f")"
  tag="$(sed -n 's/^tag: //p' "$f")"
  allow="$(sed -n 's/^allow-young: //p' "$f")"
  args=()
  if [ -n "$allow" ]; then args=(--allow-young "$allow"); fi
  "$vendor" ${args[@]+"${args[@]}"} "$repo" "$tag" "$d"
done

# --ignored: a .gitignore entry must not hide an extra or missing vendored file.
changes="$(git -C "$root" status --porcelain --ignored --untracked-files=all)"
if [ -n "$changes" ]; then
  echo "verify-vendored.sh: vendored files differ from upstream:" >&2
  echo "$changes" >&2
  exit 1
fi
echo "ok: every node action is vendored and matches upstream"
