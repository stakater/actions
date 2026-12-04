#!/usr/bin/env bash
# Shellcheck every bash/sh `run:` block in */action.yml. actionlint runs shellcheck on workflow files
# only, so composite action steps need this.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
shopt -s nullglob
actions=(*/action.yml)
if [ ${#actions[@]} -eq 0 ]; then
  echo "no */action.yml files"
  exit 0
fi
ruby -ryaml -e '
  out = ARGV.shift
  ARGV.each do |f|
    steps = (YAML.load_file(f) || {}).dig("runs", "steps") || []
    steps.each_with_index do |s, i|
      next unless s.is_a?(Hash) && s["run"]
      next unless s["shell"].to_s =~ /\A(bash|sh)\b/
      File.write(File.join(out, "#{File.dirname(f)}--step#{i + 1}.sh"), "#!/usr/bin/env bash\n" + s["run"])
    end
  end
' "$tmp" "${actions[@]}"
scripts=("$tmp"/*.sh)
if [ ${#scripts[@]} -eq 0 ]; then
  echo "no bash run blocks"
  exit 0
fi
cd "$tmp"
shellcheck ./*.sh
echo "ok: ${#scripts[@]} run blocks clean"
