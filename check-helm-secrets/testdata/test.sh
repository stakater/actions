#!/usr/bin/env bash
# Runs check.sh against the fixtures in this directory: templated and empty Secret values pass,
# a ConfigMap with literals passes, every literal Secret value is found (inline, block scalar,
# kind after data, template-wrapped, in a .tpl), the baseline turns findings into KNOWN,
# reports FIXED and BAD entries, and every refusal fails for its stated reason.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
check="${here}/../check.sh"
cd "$here"
out="$(mktemp)"
export GITHUB_OUTPUT
GITHUB_OUTPUT="$(mktemp)"
trap 'rm -f "$out" "$GITHUB_OUTPUT"' EXIT

run() { # GLOB CHARTS BASELINE
  : > "$GITHUB_OUTPUT"
  IN_GLOB="$1" IN_CHARTS="$2" IN_BASELINE="$3" "$check" > "$out" 2>&1
}
findings() { sed -n 's/^findings=//p' "$GITHUB_OUTPUT"; }
has() { grep -qxF -- "$1" "$out" || { echo "FAIL: missing line '$1' in:"; cat "$out"; exit 1; }; }
hasnt() { ! grep -qF -- "$1" "$out" || { echo "FAIL: unexpected '$1' in:"; cat "$out"; exit 1; }; }
count() { # PREFIX WANT
  local got; got="$(grep -c "^$1 " "$out" || true)"
  [[ "$got" == "$2" ]] || { echo "FAIL: $got '$1' lines, want $2:"; cat "$out"; exit 1; }
}
ok() { # name -- run args
  local name="$1"; shift
  run "$@" || { echo "FAIL ${name}: exit $?"; cat "$out"; exit 1; }
  echo "ok   ${name}"; sed 's/^/     /' "$out"
}
fails() { # name exit reason -- run args
  local name="$1" want_rc="$2" reason="$3" rc=0; shift 3
  run "$@" || rc=$?
  [[ "$rc" == "$want_rc" ]] || { echo "FAIL ${name}: exit $rc, want $want_rc"; cat "$out"; exit 1; }
  grep -qF -- "$reason" "$out" || { echo "FAIL ${name}: no '${reason}' in:"; cat "$out"; exit 1; }
  echo "ok   ${name}: ${reason}"
}

# --- good ---------------------------------------------------------------------------------
ok "templated, empty and non-Secret values pass" 'charts/good/helm' "" ""
count NEW 0; count KNOWN 0; count FIXED 0
has "check-helm-secrets: 1 charts, 5 template files checked, 0 new, 0 known, 0 fixed, 0 bad baseline entries"
[[ "$(findings)" == 0 ]] || { echo "FAIL: findings output '$(findings)'"; exit 1; }

# --- every literal in the bad chart -------------------------------------------------------
fails "literal Secret values fail" 1 "check-helm-secrets: 1 charts, 4 template files checked, 8 new, 0 known, 0 fixed, 0 bad baseline entries" 'charts/bad/helm' "" ""
[[ "$(findings)" == 8 ]] || { echo "FAIL: findings output '$(findings)', want 8"; cat "$out"; exit 1; }
count NEW 8
sed 's/^/     /' "$out"
# inline scalars; the value is never printed whole (at most 12 characters, never more than half)
has 'NEW charts/bad/helm/templates/inline.yaml: literal-secret-data: password: literal value "cXdl…" (8 characters) (line 7)'
has 'NEW charts/bad/helm/templates/inline.yaml: literal-secret-data: username: literal value "YWRt…" (8 characters) (line 8)'
hasnt "cXdlcnR5"; hasnt "YWRtaW4="
hasnt "inline.yaml: literal-secret-data: templated"
# block scalars: |, >-, |-; a templated block passes; a templated inline value in the same block passes
has 'NEW charts/bad/helm/templates/block.yaml: literal-secret-data: tls.key: literal value "LS0tLS1CRUdJ…" (157 characters) (line 8)'
has 'NEW charts/bad/helm/templates/block.yaml: literal-secret-data: index.html: literal value "<html> <bo…" (55 characters) (line 12)'
has 'NEW charts/bad/helm/templates/block.yaml: literal-secret-data: page.html: literal value "<html><body>…" (49 characters) (line 16)'
hasnt "tls.crt"; hasnt "templated.html"
# kind: after data:, and a data: block wrapped in {{- if }} lines
has 'NEW charts/bad/helm/templates/multi.yaml: literal-secret-data: key: literal value "literal-afte…" (30 characters) (line 11)'
has 'NEW charts/bad/helm/templates/multi.yaml: literal-secret-data: extra: literal value "ZXh0…" (8 characters) (line 23)'
hasnt "multi.yaml: literal-secret-data: fine"
# a .tpl file counts
has 'NEW charts/bad/helm/templates/secret.tpl: literal-secret-data: api-key: literal value "0123456789ab…" (32 characters) (line 7)'
# annotations point at the file and line, without the value
has "::error file=charts/bad/helm/templates/inline.yaml,line=7,title=check-helm-secrets literal-secret-data::password: literal value (8 characters); move it to values or an external secret"

# --- the charts input, and a glob with no templates directory -------------------------------
fails "charts input adds chart directories; short values are never shown" 1 "check-helm-secrets: 4 charts, 11 template files checked, 11 new, 0 known, 0 fixed, 0 bad baseline entries" 'charts/*/helm' $'other/chart\n\n  ./other/chart/  ' ""
has 'NEW other/chart/templates/secret.yaml: literal-secret-data: x: literal value "eA…" (4 characters) (line 6)'
has 'NEW other/chart/templates/not-a-secret.yml: literal-secret-data: short: literal value "a…" (2 characters) (line 6)'
has 'NEW other/chart/templates/not-a-secret.yml: literal-secret-data: one: literal value "…" (1 characters) (line 7)'
has "::warning::check-helm-secrets: charts/notemplates/helm has no templates/ directory"
ok "a chart list alone, no glob" '' 'charts/good/helm' ""
has "check-helm-secrets: 1 charts, 5 template files checked, 0 new, 0 known, 0 fixed, 0 bad baseline entries"

# --- baseline -----------------------------------------------------------------------------
fails "baseline: listed file is KNOWN" 1 "1 charts, 4 template files checked, 6 new, 2 known, 0 fixed, 0 bad baseline entries" 'charts/bad/helm' "" baselines/known.txt
has 'KNOWN charts/bad/helm/templates/inline.yaml: literal-secret-data: password: literal value "cXdl…" (8 characters) (line 7)'
hasnt "NEW charts/bad/helm/templates/inline.yaml"
hasnt "::error file=charts/bad/helm/templates/inline.yaml"
[[ "$(findings)" == 6 ]] || { echo "FAIL: findings output '$(findings)', want 6"; exit 1; }
fails "baseline: a listed file without findings is FIXED" 1 "FIXED charts/good/helm/templates/secret-templated.yaml: no findings; delete its baseline entry so the list only shrinks" 'charts/good/helm' "" baselines/fixed.txt
has "check-helm-secrets: 1 charts, 5 template files checked, 0 new, 0 known, 1 fixed, 0 bad baseline entries"
fails "baseline: a listed file that was not scanned is FIXED" 1 "FIXED charts/bad/helm/templates/inline.yaml: not under a checked chart; delete its baseline entry" 'charts/good/helm' "" baselines/known.txt
fails "baseline: an entry without a reason is BAD" 1 "BAD baseline baselines/no-reason.txt:1: 'charts/bad/helm/templates/inline.yaml' has no reason; write '<path> # <why, and the story that removes it>'" 'charts/bad/helm' "" baselines/no-reason.txt
has "check-helm-secrets: 1 charts, 4 template files checked, 8 new, 0 known, 0 fixed, 1 bad baseline entries"
fails "baseline: a missing file fails" 2 "baseline file 'baselines/missing.txt' not found" 'charts/good/helm' "" baselines/missing.txt

# --- refusals -----------------------------------------------------------------------------
fails "no chart directory" 2 "no chart directory matched: glob(s) 'nothing/*/helm', charts ''" 'nothing/*/helm' "" ""
fails "nothing to scan" 2 "no template file (*.yaml, *.yml, *.tpl under templates/) in any checked chart" 'charts/notemplates/helm' "" ""
fails "a listed chart that is not a directory" 2 "chart 'charts/bad/helm/templates/inline.yaml' is not a directory" '' 'charts/bad/helm/templates/inline.yaml' ""
fails "nothing given" 2 "inputs glob and charts are both empty" ' ' ' ' ""
echo "all check-helm-secrets cases passed"
