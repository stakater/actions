#!/usr/bin/env bash
# Compares two versions with SemVer 2.0 precedence (https://semver.org/#spec-item-11).
set -euo pipefail
export LC_ALL=C # byte-order string comparison, as the spec requires (ASCII sort)

[[ "$ALLOW_PRE" == "true" || "$ALLOW_PRE" == "false" ]] ||
  { echo "::error::input allow-pre-release must be true or false, got '$ALLOW_PRE'"; exit 1; }

# Official SemVer 2.0 regex; a leading "v" is tolerated like node-semver's valid().
SEMVER_RE='^v?(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-((0|[1-9][0-9]*|[0-9]*[a-zA-Z-][0-9a-zA-Z-]*)(\.(0|[1-9][0-9]*|[0-9]*[a-zA-Z-][0-9a-zA-Z-]*))*))?(\+([0-9a-zA-Z-]+(\.[0-9a-zA-Z-]+)*))?$'

# Numbers of any size (no leading zeros, guaranteed by SEMVER_RE): longer is bigger,
# equal length compares as strings. Avoids 64-bit overflow in (( )).
numcmp() {
  if (( ${#1} != ${#2} )); then (( ${#1} > ${#2} )) && echo 1 || echo -1
  elif [[ "$1" == "$2" ]]; then echo 0
  elif [[ "$1" > "$2" ]]; then echo 1
  else echo -1
  fi
}

# Prints 1 if $1 > $2, 0 if equal, -1 if less. Inputs must match SEMVER_RE.
compare() {
  local a b i x y c
  [[ "$1" =~ $SEMVER_RE ]]; a=("${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}" "${BASH_REMATCH[5]}")
  [[ "$2" =~ $SEMVER_RE ]]; b=("${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}" "${BASH_REMATCH[5]}")
  for i in 0 1 2; do
    c=$(numcmp "${a[i]}" "${b[i]}")
    [[ "$c" == 0 ]] || { echo "$c"; return; }
  done
  # A release outranks any pre-release of the same core version.
  [[ -z "${a[3]}" && -z "${b[3]}" ]] && { echo 0; return; }
  [[ -z "${a[3]}" ]] && { echo 1; return; }
  [[ -z "${b[3]}" ]] && { echo -1; return; }
  local -a pa pb
  IFS=. read -ra pa <<<"${a[3]}"
  IFS=. read -ra pb <<<"${b[3]}"
  for ((i = 0; i < ${#pa[@]} || i < ${#pb[@]}; i++)); do
    (( i >= ${#pa[@]} )) && { echo -1; return; }
    (( i >= ${#pb[@]} )) && { echo 1; return; }
    x="${pa[i]}" y="${pb[i]}"
    [[ "$x" == "$y" ]] && continue
    if [[ "$x" =~ ^[0-9]+$ && "$y" =~ ^[0-9]+$ ]]; then numcmp "$x" "$y"
    elif [[ "$x" =~ ^[0-9]+$ ]]; then echo -1 # numeric identifiers sort before alphanumeric
    elif [[ "$y" =~ ^[0-9]+$ ]]; then echo 1
    elif [[ "$x" > "$y" ]]; then echo 1
    else echo -1
    fi
    return
  done
  echo 0
}

[[ "$CURRENT" =~ $SEMVER_RE ]] || { echo "::error::current-version '$CURRENT' is not a valid semantic version"; exit 1; }
[[ "$PREVIOUS" =~ $SEMVER_RE ]] || { echo "::error::previous-version '$PREVIOUS' is not a valid semantic version"; exit 1; }
if [[ "$ALLOW_PRE" != "true" && "$CURRENT" =~ $SEMVER_RE && -n "${BASH_REMATCH[4]}" ]]; then
  echo "::error::current-version '$CURRENT' is a pre-release; set allow-pre-release: true to accept it"
  exit 1
fi

increased=false
[[ "$(compare "$CURRENT" "$PREVIOUS")" == 1 ]] && increased=true
echo "is-version-increased=${increased}" >> "$GITHUB_OUTPUT"
echo "${PREVIOUS} -> ${CURRENT}: increased=${increased}"
