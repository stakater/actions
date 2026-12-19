#!/usr/bin/env bash
# Scans the templates of each chart directory for Secret manifests whose data:/stringData:
# entries are literal values (no `{{` in the value), and reports each one as
#   NEW <file>: literal-secret-data: <key>: literal value "<prefix>…" (<n> characters) (line <l>)
#   KNOWN <file>: ...                    (the file is in the baseline; does not fail)
#   FIXED <file>: ...                    (in the baseline, nothing found: delete the entry; fails)
#   BAD baseline <file>:<line>: ...      (an entry without a reason, or listed twice; fails)
# The value itself is never printed whole: at most 12 characters, never more than half of it.
# Text-based: no YAML library. Inputs come from env (see action.yml): IN_GLOB (newline-separated
# globs of chart directories), IN_CHARTS (newline-separated chart directories), IN_BASELINE (a
# file; empty for none). Writes findings=<NEW count> to GITHUB_OUTPUT. Exit 1 on any NEW, FIXED
# or BAD; exit 2 when the check cannot run (no chart, no template file, baseline file missing).
# Needs bash 4+.
set -euo pipefail
shopt -s globstar nullglob

RULE=literal-secret-data
fail() { echo "::error::check-helm-secrets: $*" >&2; exit 2; }

# Print the non-empty, whitespace-trimmed lines of $1, one per line.
lines() {
  local l
  while IFS= read -r l || [[ -n "$l" ]]; do
    l="${l%$'\r'}"
    l="${l#"${l%%[![:space:]]*}"}"; l="${l%"${l##*[![:space:]]}"}"
    if [[ -n "$l" ]]; then printf '%s\n' "$l"; fi
  done <<< "$1"
}
norm_path() {
  local p="$1"
  while [[ "$p" == ./* ]]; do p="${p#./}"; done
  while [[ "$p" == */ && "$p" != / ]]; do p="${p%/}"; done
  printf '%s' "$p"
}

# --- chart directories ----------------------------------------------------------------------
declare -a globs=() chart_list=() charts=()
while IFS= read -r g; do globs+=("$g"); done < <(lines "${IN_GLOB:-}")
while IFS= read -r c; do chart_list+=("$c"); done < <(lines "${IN_CHARTS:-}")
[[ ${#globs[@]} -gt 0 || ${#chart_list[@]} -gt 0 ]] || fail "inputs glob and charts are both empty"
declare -A seen_chart=()
add_chart() {
  local d; d="$(norm_path "$1")"
  [[ "$d" == .git || "$d" == .git/* || "$d" == */.git || "$d" == */.git/* ]] && return 0
  [[ -n "${seen_chart[$d]:-}" ]] && return 0
  seen_chart[$d]=1; charts+=("$d")
}
for g in "${globs[@]}"; do
  for d in $g; do [[ -d "$d" ]] && add_chart "$d"; done
done
for c in "${chart_list[@]}"; do
  [[ -d "$c" ]] || fail "chart '$c' is not a directory"
  add_chart "$c"
done
[[ ${#charts[@]} -gt 0 ]] || fail "no chart directory matched: glob(s) '${globs[*]}', charts '${chart_list[*]}'"
mapfile -t charts < <(printf '%s\n' "${charts[@]}" | LC_ALL=C sort)

# --- template files -------------------------------------------------------------------------
declare -a files=()
declare -A seen_file=()
for d in "${charts[@]}"; do
  if [[ ! -d "$d/templates" ]]; then
    echo "::warning::check-helm-secrets: $d has no templates/ directory"
    continue
  fi
  for f in "$d"/templates/**/*.yaml "$d"/templates/**/*.yml "$d"/templates/**/*.tpl; do
    [[ -f "$f" ]] || continue
    f="$(norm_path "$f")"
    [[ -n "${seen_file[$f]:-}" ]] && continue
    seen_file[$f]=1; files+=("$f")
  done
done
[[ ${#files[@]} -gt 0 ]] || fail "no template file (*.yaml, *.yml, *.tpl under templates/) in any checked chart"
mapfile -t files < <(printf '%s\n' "${files[@]}" | LC_ALL=C sort)

# --- baseline -------------------------------------------------------------------------------
declare -A baseline=() baseline_hit=()
bad=0
if [[ -n "${IN_BASELINE:-}" ]]; then
  [[ -f "$IN_BASELINE" ]] || fail "baseline file '$IN_BASELINE' not found"
  n=0
  while IFS= read -r l || [[ -n "$l" ]]; do
    n=$((n + 1))
    l="${l%$'\r'}"
    [[ "$l" =~ ^[[:space:]]*(#|$) ]] && continue
    if [[ "$l" != *" # "* ]]; then
      p="$(norm_path "$(lines "$l")")"
      echo "BAD baseline $IN_BASELINE:$n: '$p' has no reason; write '<path> # <why, and the story that removes it>'"
      bad=$((bad + 1)); continue
    fi
    p="$(norm_path "$(lines "${l%% # *}")")"
    reason="$(lines "${l#* # }")"
    if [[ -z "$p" || -z "$reason" ]]; then
      echo "BAD baseline $IN_BASELINE:$n: '$l' must be '<path> # <reason>'"
      bad=$((bad + 1)); continue
    fi
    if [[ -n "${baseline[$p]:-}" ]]; then
      echo "BAD baseline $IN_BASELINE:$n: '$p' is listed twice"
      bad=$((bad + 1)); continue
    fi
    baseline[$p]="$reason"
  done < "$IN_BASELINE"
fi

# --- reporting ------------------------------------------------------------------------------
new=0; known=0
# finding <file> <line> <key> <value>
finding() {
  local file="$1" line="$2" key="$3" value="$4" len show prefix
  len=${#value}
  show=$((len / 2)); [[ $show -gt 12 ]] && show=12
  prefix="${value:0:show}"
  prefix="${prefix//[$'\n\t']/ }"; prefix="$(printf '%s' "$prefix" | tr -s ' ')"
  if [[ -n "${baseline[$file]:-}" ]]; then
    echo "KNOWN $file: $RULE: $key: literal value \"$prefix…\" ($len characters) (line $line)"
    baseline_hit[$file]=1; known=$((known + 1))
  else
    echo "NEW $file: $RULE: $key: literal value \"$prefix…\" ($len characters) (line $line)"
    echo "::error file=$file,line=$line,title=check-helm-secrets $RULE::$key: literal value ($len characters); move it to values or an external secret"
    new=$((new + 1))
  fi
}

# --- scanning -------------------------------------------------------------------------------
indent_of() { local s="${1%%[! ]*}"; printf '%s' "${#s}"; }
# A line that is only a Go template action ({{ ... }}) is neither YAML content nor a block end.
is_template_line() { [[ "$1" =~ ^[[:space:]]*\{\{.*\}\}[[:space:]]*$ ]]; }
is_blank_or_comment() { [[ "$1" =~ ^[[:space:]]*(#|$) ]]; }
unquote() {
  local v="$1"
  if [[ "$v" =~ ^\"(.*)\"$ || "$v" =~ ^\'(.*)\'$ ]]; then v="${BASH_REMATCH[1]}"; fi
  printf '%s' "$v"
}

# Scan one file. Documents are split on `---`; per document the top-level `kind:` and each
# entry of a top-level `data:`/`stringData:` block are collected, then the entries are reported
# if the kind is Secret (kind may come after the block).
check_file() {
  local file="$1"
  local -a doc_lines=() doc_nums=()
  local raw n=0
  flush_doc() {
    [[ ${#doc_lines[@]} -gt 0 ]] || return 0
    scan_doc "$file"
    doc_lines=(); doc_nums=()
  }
  while IFS= read -r raw || [[ -n "$raw" ]]; do
    n=$((n + 1)); raw="${raw%$'\r'}"
    if [[ "$raw" =~ ^---([[:space:]]|$) ]]; then flush_doc; continue; fi
    doc_lines+=("$raw"); doc_nums+=("$n")
  done < "$file"
  flush_doc
}

scan_doc() {
  local file="$1" kind="" i line ind block_ind key value kline
  local -a e_key=() e_value=() e_line=()
  local total=${#doc_lines[@]}
  # shellcheck disable=SC2167 # the inner loop advances the same index on purpose: a block is consumed once
  for ((i = 0; i < total; i++)); do
    line="${doc_lines[i]}"
    is_blank_or_comment "$line" && continue
    is_template_line "$line" && continue
    [[ "$(indent_of "$line")" -eq 0 ]] || continue
    if [[ "$line" =~ ^kind:[[:space:]]*(.*)$ ]]; then
      kind="$(unquote "$(lines "${BASH_REMATCH[1]%%#*}")")"
      continue
    fi
    [[ "$line" =~ ^(data|stringData):[[:space:]]*(.*)$ ]] || continue
    # inline content after the colon ({}, a template, an anchor) is not an entry list
    [[ -z "$(lines "${BASH_REMATCH[2]%%#*}")" ]] || continue
    # the block: lines until the next top-level YAML line
    block_ind=-1
    # shellcheck disable=SC2165 # see above
    for ((i = i + 1; i < total; i++)); do
      line="${doc_lines[i]}"
      is_blank_or_comment "$line" && continue
      is_template_line "$line" && continue
      ind="$(indent_of "$line")"
      [[ $ind -gt 0 ]] || break
      [[ $block_ind -ge 0 ]] || block_ind=$ind
      [[ $ind -eq $block_ind ]] || continue # deeper lines belong to a value handled below
      [[ "$line" =~ ^[[:space:]]*([^[:space:]][^:]*|\"[^\"]*\"|\'[^\']*\'):([[:space:]]+(.*)|)$ ]] || continue
      key="$(unquote "${BASH_REMATCH[1]}")"; value="$(lines "${BASH_REMATCH[3]:-}")"; kline="${doc_nums[i]}"
      if [[ "$value" =~ ^[\|\>][-+0-9]*([[:space:]]*#.*)?$ ]]; then
        # block scalar: the content is every following line deeper than the block
        value=""
        local j content_ind=-1 cl cind
        for ((j = i + 1; j < total; j++)); do
          cl="${doc_lines[j]}"
          if [[ "$cl" =~ ^[[:space:]]*$ ]]; then [[ -z "$value" ]] || value+=$'\n'; continue; fi
          cind="$(indent_of "$cl")"
          [[ $cind -gt $block_ind ]] || break
          [[ $content_ind -ge 0 ]] || content_ind=$cind
          [[ -z "$value" ]] || value+=$'\n'
          value+="${cl:content_ind}"
        done
        value="${value%"${value##*[![:space:]]}"}"
        i=$((j - 1))
      else
        value="${value%%[[:space:]]#*}" # a trailing comment
        value="$(unquote "$value")"
        [[ "$value" == "~" || "$value" == null ]] && value=""
      fi
      [[ -n "$value" ]] || continue
      [[ "$value" == *"{{"* ]] && continue
      e_key+=("$key"); e_value+=("$value"); e_line+=("$kline")
    done
    i=$((i - 1)) # re-read the line that ended the block at the top level
  done
  [[ "$kind" == Secret ]] || return 0
  for ((i = 0; i < ${#e_key[@]}; i++)); do
    finding "$file" "${e_line[i]}" "${e_key[i]}" "${e_value[i]}"
  done
}

for f in "${files[@]}"; do check_file "$f"; done

fixed=0
for p in "${!baseline[@]}"; do
  [[ -n "${baseline_hit[$p]:-}" ]] && continue
  if [[ -n "${seen_file[$p]:-}" ]]; then
    echo "FIXED $p: no findings; delete its baseline entry so the list only shrinks"
  else
    echo "FIXED $p: not under a checked chart; delete its baseline entry"
  fi
  fixed=$((fixed + 1))
done

echo "check-helm-secrets: ${#charts[@]} charts, ${#files[@]} template files checked, $new new, $known known, $fixed fixed, $bad bad baseline entries"
if [[ -n "${GITHUB_OUTPUT:-}" ]]; then echo "findings=$new" >> "$GITHUB_OUTPUT"; fi
[[ $((new + fixed + bad)) -eq 0 ]]
