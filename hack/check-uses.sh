#!/usr/bin/env bash
# "Only our actions" guard (ADR-002). Parses every workflow (.github/workflows/*.y*ml) and
# every action file (**/action.y*ml) under DIR (default: repo root) and checks each `uses`
# key at any depth, whatever the YAML form (quoted keys, flow style, explicit keys, JSON):
#   - in a workflow, a `uses` value must be a local path (./...);
#   - in an action file, there must be no `uses` at all: inside a composite action, ./x
#     resolves against the CALLER's workspace, so it would run code the caller controls.
# A file that does not parse fails the check.
set -euo pipefail
root="${1:-$(cd "$(dirname "$0")/.." && pwd)}"

ruby -ryaml -rdate -e '
  root = ARGV[0]
  files = Dir.glob(File.join(root, ".github", "workflows", "*")).select { |f| File.file?(f) && f.downcase.end_with?(".yml", ".yaml") } +
          Dir.glob(File.join(root, "**", "*"), File::FNM_DOTMATCH).select { |f| File.file?(f) && %w[action.yml action.yaml].include?(File.basename(f).downcase) }
  load_one = lambda do |f|
    docs = YAML.load_stream(File.read(f)).compact
    raise "#{docs.size} YAML documents; exactly one is allowed" if docs.size > 1
    YAML.safe_load(File.read(f), permitted_classes: [Date, Time], aliases: true)
  end
  files.reject! { |f| f.split(File::SEPARATOR).include?(".git") }
  bad = []
  walk = lambda do |node, f, action|
    case node
    when Hash
      node.each do |k, v|
        if k.to_s.casecmp("uses").zero?
          if action
            bad << "#{f}: uses: #{v.inspect} (no uses: allowed inside an action)"
          elsif !v.is_a?(String) || !v.start_with?("./")
            bad << "#{f}: uses: #{v.inspect} (only ./<name> is allowed)"
          end
        end
        walk.call(v, f, action)
      end
    when Array then node.each { |v| walk.call(v, f, action) }
    end
  end
  files.sort.each do |f|
    begin
      doc = load_one.call(f)
    rescue StandardError => e
      bad << "#{f}: does not parse: #{e.message.lines.first.strip}"
      next
    end
    walk.call(doc, f.sub("#{root}/", ""), File.basename(f).downcase.start_with?("action."))
  end
  if bad.empty?
    puts "ok: every uses: is local (#{files.size} files)"
  else
    puts "::error::uses: of something outside this repository:"
    puts bad
    exit 1
  end
' "$root"
