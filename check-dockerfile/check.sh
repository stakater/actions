#!/usr/bin/env bash
# Checks every Dockerfile matched by IN_GLOB against five rules and reports each finding as
#   NEW <file>: <rule-id>: <detail>      (fails the step)
#   KNOWN <file>: <rule-id>: <detail>    (the file is in the baseline; does not fail)
#   FIXED <file>: ...                    (in the baseline, nothing found: delete the entry; fails)
#   BAD baseline <file>:<line>: ...      (an entry without a reason, or listed twice; fails)
# Rules: from-digest, from-registry, no-latest, user, no-pipe-to-shell (see README.md).
# Inputs come from env (see action.yml): IN_GLOB (newline-separated globs), IN_APPROVED_REGISTRIES
# (newline-separated hosts or host/path prefixes; empty turns from-registry off), IN_BASELINE (a
# file; empty for none). Writes findings=<NEW count> to GITHUB_OUTPUT. Exit 1 on any NEW, FIXED or
# BAD; exit 2 when the check cannot run (no file matched, baseline file missing). Needs bash 4+.
set -euo pipefail
shopt -s globstar nullglob

fail() { echo "::error::check-dockerfile: $*" >&2; exit 2; }
DIGEST_RE='^sha256:[0-9a-f]{64}$'

# Print the non-empty, whitespace-trimmed lines of $1, one per line.
lines() {
  local l
  while IFS= read -r l || [[ -n "$l" ]]; do
    l="${l%$'\r'}"
    l="${l#"${l%%[![:space:]]*}"}"; l="${l%"${l##*[![:space:]]}"}"
    if [[ -n "$l" ]]; then printf '%s\n' "$l"; fi
  done <<< "$1"
}
norm_path() { local p="$1"; while [[ "$p" == ./* ]]; do p="${p#./}"; done; printf '%s' "$p"; }

# --- files ----------------------------------------------------------------------------------
declare -a globs=() files=()
while IFS= read -r g; do globs+=("$g"); done < <(lines "${IN_GLOB:-}")
[[ ${#globs[@]} -gt 0 ]] || fail "input glob is empty"
declare -A seen_file=()
for g in "${globs[@]}"; do
  for f in $g; do
    [[ -f "$f" ]] || continue
    f="$(norm_path "$f")"
    [[ "$f" == .git/* || "$f" == */.git/* ]] && continue
    [[ -n "${seen_file[$f]:-}" ]] && continue
    seen_file[$f]=1
    files+=("$f")
  done
done
[[ ${#files[@]} -gt 0 ]] || fail "no Dockerfile matched the glob(s): ${globs[*]}"
mapfile -t files < <(printf '%s\n' "${files[@]}" | LC_ALL=C sort)

# --- approved registries --------------------------------------------------------------------
declare -a approved=()
while IFS= read -r r; do approved+=("${r%/}"); done < <(lines "${IN_APPROVED_REGISTRIES:-}")

# --- baseline -------------------------------------------------------------------------------
declare -A baseline=()   # path -> reason
declare -A baseline_hit=() # path -> 1 once a finding was reported for it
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
# finding <file> <line> <rule> <detail>
finding() {
  local file="$1" line="$2" rule="$3" detail="$4"
  if [[ -n "${baseline[$file]:-}" ]]; then
    echo "KNOWN $file: $rule: $detail (line $line)"
    baseline_hit[$file]=1; known=$((known + 1))
  else
    echo "NEW $file: $rule: $detail (line $line)"
    echo "::error file=$file,line=$line,title=check-dockerfile $rule::$detail"
    new=$((new + 1))
  fi
}

# --- Dockerfile parsing ---------------------------------------------------------------------
declare -A args=()
# Substitute ${X}, ${X:-d}, ${X:+a} and $X from the file's ARG defaults. Sets `resolved`, and
# `unresolved` to the first ARG name that has no default (left in place as ${X}).
resolved=""; unresolved=""
substitute() {
  local s="$1" out="" m name op rest val
  unresolved=""
  while [[ "$s" =~ \$(\{([A-Za-z_][A-Za-z0-9_]*)(:[-+])?([^}]*)\}|([A-Za-z_][A-Za-z0-9_]*)) ]]; do
    m="${BASH_REMATCH[0]}"; name="${BASH_REMATCH[2]:-${BASH_REMATCH[5]}}"
    op="${BASH_REMATCH[3]}"; rest="${BASH_REMATCH[4]}"
    out+="${s%%"$m"*}"; s="${s#*"$m"}"
    if [[ -n "${args[$name]+x}" ]]; then
      val="${args[$name]}"
      case "$op" in :-) [[ -n "$val" ]] || val="$rest" ;; :+) [[ -z "$val" ]] || val="$rest" ;; esac
      out+="$val"
    elif [[ "$op" == ":-" ]]; then
      out+="$rest"
    elif [[ "$op" == ":+" ]]; then
      :
    else
      [[ -n "$unresolved" ]] || unresolved="$name"
      out+="\${$name}"
    fi
  done
  resolved="$out$s"
}
unquote() { local v="$1"; if [[ "$v" =~ ^\"(.*)\"$ || "$v" =~ ^\'(.*)\'$ ]]; then v="${BASH_REMATCH[1]}"; fi; printf '%s' "$v"; }

HEREDOC_RE='^[[:space:]]*(RUN|run|Run|COPY|copy|Copy|ADD|add|Add)[[:space:]].*<<(-?)["'"'"']?([A-Za-z_][A-Za-z0-9_]*)["'"'"']?'
PIPE_RE='(^|[^[:alnum:]_.-])(curl|wget)([[:space:]]|\|)[^|]*\|[[:space:]]*(sudo[[:space:]]+(-[A-Za-z]+[[:space:]]+)*)?(ba|da|a|z)?sh([[:space:]]|$|[;&)"'"'"'])'
SUDO_RE='\|[[:space:]]*sudo[[:space:]]+(-[A-Za-z]+[[:space:]]+)*(ba|da|a|z)?sh([[:space:]]|$|[;&)"'"'"'])'

# Evaluate one Dockerfile. Reads logical instructions (continuations joined, heredocs appended).
check_file() {
  local file="$1" raw="" line="" instr="" rest="" start=0 n=0 cont=0 hd="" body=""
  local -a stages=() stage_user=() stage_user_line=()
  local -a toks=()
  local stage=-1 stage_line=0 cur_user="" cur_user_line=0 cur_user_from="" img="" name="" first="" t
  local lower="" i=""
  args=()

  # Emit one logical instruction held in $line starting at $start.
  handle() {
    local text="$line"
    read -r instr rest <<< "$text" || true
    rest="${text#*"$instr"}"; rest="${rest#"${rest%%[![:space:]]*}"}"
    case "${instr^^}" in
      ARG)
        read -r -a toks <<< "$rest"
        for t in "${toks[@]}"; do
          if [[ "$t" == *=* ]]; then
            substitute "$(unquote "${t#*=}")"
            args[${t%%=*}]="$resolved"
          fi
        done ;;
      FROM)
        read -r -a toks <<< "$rest"
        img=""; name=""
        for ((i = 0; i < ${#toks[@]}; i++)); do
          t="${toks[i]}"
          if [[ "$t" == --* ]]; then continue; fi
          if [[ -z "$img" ]]; then img="$t"; continue; fi
          if [[ "${t^^}" == AS && $((i + 1)) -lt ${#toks[@]} ]]; then name="${toks[i + 1],,}"; fi
          break
        done
        stage=$((stage + 1)); stages[stage]="$name"; stage_line="$start"
        cur_user=""; cur_user_line=0; cur_user_from=""
        lower="${img,,}"
        if [[ "$lower" == scratch ]]; then :
        else
          # a previous stage: inherit its user
          first=""
          for ((i = 0; i < stage; i++)); do
            if [[ -n "${stages[i]}" && "${stages[i]}" == "$lower" ]]; then first="$i"; fi
          done
          if [[ -n "$first" ]]; then
            cur_user="${stage_user[first]}"; cur_user_line="${stage_user_line[first]}"
            cur_user_from="${stages[first]}"
          else
            check_from "$file" "$start" "$img"
          fi
        fi
        stage_user[stage]="$cur_user"; stage_user_line[stage]="$cur_user_line" ;;
      USER)
        substitute "$rest"
        cur_user="$resolved"; cur_user_line="$start"; cur_user_from=""
        [[ -z "$unresolved" ]] || cur_user="\${$unresolved}"
        if [[ $stage -ge 0 ]]; then
          stage_user[stage]="$cur_user"; stage_user_line[stage]="$cur_user_line"
        fi ;;
      RUN)
        check_run "$file" "$start" "$rest" ;;
    esac
  }

  while IFS= read -r raw || [[ -n "$raw" ]]; do
    n=$((n + 1)); raw="${raw%$'\r'}"
    if [[ -n "$hd" ]]; then # inside a heredoc body
      body="$raw"; [[ "$hd" == -* ]] && body="${body#"${body%%[!$'\t']*}"}"
      if [[ "$body" == "${hd#-}" ]]; then
        hd=""
        handle; line=""
      else
        line+=$'\n'"$raw"
      fi
      continue
    fi
    if [[ $cont -eq 0 ]]; then
      [[ "$raw" =~ ^[[:space:]]*(#|$) ]] && continue
      line="$raw"; start=$n
    else
      [[ "$raw" =~ ^[[:space:]]*# ]] && continue  # comments inside a continuation are dropped
      [[ "$raw" =~ ^[[:space:]]*$ ]] && continue
      line+=" $raw"
    fi
    if [[ "$line" == *\\ ]]; then line="${line%\\}"; cont=1; continue; fi
    cont=0
    # a heredoc starts on this instruction: collect its body until the delimiter
    if [[ "$line" =~ $HEREDOC_RE ]]; then
      hd="${BASH_REMATCH[2]}${BASH_REMATCH[3]}"
      continue
    fi
    handle; line=""
  done < "$file"
  if [[ -n "$line" ]]; then handle; fi # unterminated continuation or heredoc

  [[ $stage -ge 0 ]] || { finding "$file" 1 user "no FROM instruction found"; return; }
  if [[ -z "$cur_user" ]]; then
    finding "$file" "$stage_line" user "the final stage sets no USER, so it runs as root"
  else
    t="${cur_user%%:*}"
    if [[ "${t,,}" == root || "$t" == 0 ]]; then
      if [[ -n "$cur_user_from" ]]; then
        finding "$file" "$cur_user_line" user "the final stage runs as root (USER $cur_user, inherited from stage $cur_user_from)"
      else
        finding "$file" "$cur_user_line" user "the final stage runs as root (USER $cur_user)"
      fi
    elif [[ "$t" == \$* ]]; then
      finding "$file" "$cur_user_line" user "USER $cur_user: ARG ${t:2:${#t}-3} has no default in this file, so the user cannot be checked"
    fi
  fi
}

# check_from <file> <line> <image as written>: from-digest, no-latest, from-registry.
check_from() {
  local file="$1" line="$2" raw="$3" ref name tag="" digest="" host repo
  substitute "$raw"; ref="$resolved"
  # split off the digest, then the tag (a ':' after the last '/')
  if [[ "$ref" == *@* ]]; then digest="${ref#*@}"; ref="${ref%%@*}"; fi
  name="$ref"
  if [[ "${ref##*/}" == *:* ]]; then tag="${ref##*:}"; name="${ref%:*}"; fi

  if [[ ! "$digest" =~ $DIGEST_RE ]]; then
    if [[ -n "$unresolved" && ( "$digest" == *\$* || "$tag" == *\$* || -z "$digest" ) ]]; then
      finding "$file" "$line" from-digest "FROM $raw: ARG $unresolved has no default in this file, so the image cannot be checked; pin it by digest"
    else
      finding "$file" "$line" from-digest "FROM $raw: not pinned by digest (image@sha256:...)"
    fi
  fi
  if [[ "$tag" == latest ]]; then
    finding "$file" "$line" no-latest "FROM $raw: tag latest"
  elif [[ -z "$tag" && -z "$digest" ]]; then
    finding "$file" "$line" no-latest "FROM $raw: no tag and no digest"
  fi
  if [[ ${#approved[@]} -gt 0 ]]; then
    if [[ "$name" == *\$* ]]; then
      finding "$file" "$line" from-registry "FROM $raw: the registry cannot be resolved: ARG $unresolved has no default in this file"
      return
    fi
    host="${name%%/*}"
    if [[ "$name" != */* ]]; then
      repo="docker.io/library/$name"
    elif [[ "$host" == *.* || "$host" == *:* || "$host" == localhost ]]; then
      repo="$name"
    else
      repo="docker.io/$name"
    fi
    local ok=0 e
    for e in "${approved[@]}"; do
      if [[ "$repo" == "$e" || "$repo" == "$e"/* ]]; then ok=1; break; fi
    done
    [[ $ok -eq 1 ]] || finding "$file" "$line" from-registry "FROM $raw: $repo is not under an approved registry"
  fi
}

# check_run <file> <line> <text>: no-pipe-to-shell.
check_run() {
  local file="$1" line="$2" text="$3" flat snippet
  flat="${text//$'\n'/ }"
  if [[ "$flat" =~ $PIPE_RE ]]; then
    snippet="${BASH_REMATCH[0]}"
  elif [[ "$flat" =~ $SUDO_RE ]]; then
    snippet="${BASH_REMATCH[0]}"
  else
    return 0
  fi
  snippet="${snippet#"${snippet%%[[:alnum:]/]*}"}" # the character before curl/wget, matched as a boundary
  snippet="$(printf '%s' "$snippet" | tr -s ' ')"
  snippet="${snippet%"${snippet##*[![:space:]\;\&\)\"\']}"}"
  finding "$file" "$line" no-pipe-to-shell "RUN pipes a download into a shell: $snippet"
}

for f in "${files[@]}"; do check_file "$f"; done

fixed=0
for p in "${!baseline[@]}"; do
  [[ -n "${baseline_hit[$p]:-}" ]] && continue
  if [[ -n "${seen_file[$p]:-}" ]]; then
    echo "FIXED $p: no findings; delete its baseline entry so the list only shrinks"
  else
    echo "FIXED $p: not matched by the glob; delete its baseline entry"
  fi
  fixed=$((fixed + 1))
done

echo "check-dockerfile: ${#files[@]} files checked, $new new, $known known, $fixed fixed, $bad bad baseline entries"
if [[ -n "${GITHUB_OUTPUT:-}" ]]; then echo "findings=$new" >> "$GITHUB_OUTPUT"; fi
[[ $((new + fixed + bad)) -eq 0 ]]
