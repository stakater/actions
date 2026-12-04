#!/usr/bin/env bash
# Runs shellcheck on every `run:` block of every composite action (**/action.y*ml) under DIR
# (default: repo root). actionlint checks workflow files only. bash blocks are checked as
# bash, sh blocks as POSIX sh. Any other shell, or a run step without a shell, fails:
# composite actions here are bash or sh only, and a block that cannot be checked must not
# pass silently (ADR-007). A file that does not parse fails.
set -euo pipefail
root="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

ruby -ryaml -rdate -e '
  root, out = ARGV
  files = Dir.glob(File.join(root, "**", "*"), File::FNM_DOTMATCH).select { |f| File.file?(f) && %w[action.yml action.yaml].include?(File.basename(f).downcase) }
  load_one = lambda do |f|
    docs = YAML.load_stream(File.read(f)).compact
    raise "#{docs.size} YAML documents; exactly one is allowed" if docs.size > 1
    YAML.safe_load(File.read(f), permitted_classes: [Date, Time], aliases: true)
  end
  files.reject! { |f| f.split(File::SEPARATOR).include?(".git") }
  errors = []
  n = 0
  files.sort.each do |f|
    rel = f.sub("#{root}/", "")
    begin
      doc = load_one.call(f) || {}
    rescue StandardError => e
      errors << "#{rel}: does not parse: #{e.message.lines.first.strip}"
      next
    end
    steps = doc.is_a?(Hash) ? (doc.dig("runs", "steps") || []) : []
    steps.each_with_index do |s, i|
      next unless s.is_a?(Hash) && s.key?("run")
      shell = s["shell"].to_s
      kind = if shell =~ /(\A|\/)bash(\s|\z)/ then "bash"
             elsif shell =~ /(\A|\/)sh(\s|\z)/ then "sh"
             end
      if kind.nil?
        errors << "#{rel} step #{i + 1}: shell #{shell.inspect} is not bash or sh"
        next
      end
      n += 1
      name = "#{n}.#{kind}" # counter, not the path: two paths must never share a file
      File.write(File.join(out, name), "#!/bin/#{kind}\n# #{rel} step #{i + 1}\n" + s["run"].to_s)
    end
  end
  File.write(File.join(out, ".count"), n.to_s)
  unless errors.empty?
    warn errors
    exit 1
  end
' "$root" "$tmp"

shopt -s nullglob
scripts=("$tmp"/*.bash "$tmp"/*.sh)
if [ ${#scripts[@]} -eq 0 ]; then
  echo "ok: no composite run blocks under $root"
  exit 0
fi
cd "$tmp"
for f in "${scripts[@]}"; do
  case "$f" in
    *.bash) shellcheck -s bash "$f" ;;
    *.sh) shellcheck -s sh "$f" ;;
  esac
done
echo "ok: $(cat .count) composite run blocks clean"
