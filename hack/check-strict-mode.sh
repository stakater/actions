#!/usr/bin/env bash
# Every bash run block, in workflows and in composite actions under DIR (default: repo
# root), starts with `set -euo pipefail` (CLAUDE.md invariant 5). A workflow step with no
# shell runs bash on Linux runners, so it counts as bash. A file that does not parse fails.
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
  n = 0
  check = lambda do |steps, where, default_bash|
    (steps || []).each_with_index do |s, i|
      next unless s.is_a?(Hash) && s.key?("run")
      shell = s["shell"].to_s
      bash = shell.empty? ? default_bash : shell =~ /(\A|\/)bash(\s|\z)/
      next unless bash
      n += 1
      first = s["run"].to_s.lines.map(&:strip).find { |l| !l.empty? && !l.start_with?("#") }
      bad << "#{where} step #{i + 1} (#{s["name"] || "unnamed"}): first command is #{first.inspect}, not \"set -euo pipefail\"" unless first == "set -euo pipefail"
    end
  end
  files.sort.each do |f|
    rel = f.sub("#{root}/", "")
    begin
      doc = load_one.call(f) || {}
    rescue StandardError => e
      bad << "#{rel}: does not parse: #{e.message.lines.first.strip}"
      next
    end
    next unless doc.is_a?(Hash)
    if File.basename(f).downcase.start_with?("action.")
      check.call(doc.dig("runs", "steps"), rel, false)
    else
      (doc["jobs"] || {}).each { |name, job| check.call(job.is_a?(Hash) ? job["steps"] : nil, "#{rel} job #{name}", true) }
    end
  end
  if bad.empty?
    puts "ok: #{n} bash run blocks start with set -euo pipefail"
  else
    puts "::error::bash run blocks must start with set -euo pipefail:"
    puts bad
    exit 1
  end
' "$root"
