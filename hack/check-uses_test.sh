#!/usr/bin/env bash
# shellcheck disable=SC2016 # the fixtures are literal shell and YAML text; nothing should expand
# hack/check-uses.sh accepts local uses: in workflows and rejects every other form (ADR-002).
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
t="$(mktemp -d)"
trap 'rm -rf "$t"' EXIT

expect_ok() { # name file-content
  rm -rf "$t/c" && mkdir -p "$t/c/.github/workflows"
  printf '%s\n' "$2" > "$t/c/.github/workflows/w.yaml"
  "$here/check-uses.sh" "$t/c" > "$t/out" 2>&1 || { echo "FAIL ($1): rejected:" >&2; cat "$t/out" >&2; exit 1; }
}
expect_bad() { # name path content reason
  rm -rf "$t/c" && mkdir -p "$t/c/$(dirname "$2")"
  printf '%s\n' "$3" > "$t/c/$2"
  if "$here/check-uses.sh" "$t/c" > "$t/out" 2>&1; then
    echo "FAIL ($1): accepted" >&2; exit 1
  fi
  grep -qF "$4" "$t/out" || { echo "FAIL ($1): wrong reason:" >&2; cat "$t/out" >&2; exit 1; }
}

wf=.github/workflows/w.yaml
expect_ok "local action" $'jobs:\n  j:\n    steps:\n      - uses: ./setup-x\n      - uses: "./y"'
expect_ok "local reusable workflow" $'jobs:\n  j:\n    uses: ./.github/workflows/r.yaml'
expect_bad "plain" "$wf" $'jobs:\n  j:\n    steps:\n      - uses: actions/checkout@v5' "only ./<name> is allowed"
expect_bad "trailing comment" "$wf" $'jobs:\n  j:\n    steps:\n      - uses: actions/checkout@v4 # uses: ./x' "actions/checkout@v4"
expect_bad "quoted key" "$wf" $'jobs:\n  j:\n    steps:\n      - "uses": actions/checkout@v4' "actions/checkout@v4"
expect_bad "flow style" "$wf" $'jobs: {j: {steps: [{name: x, uses: actions/checkout@v4}]}}' "actions/checkout@v4"
expect_bad "explicit key" "$wf" $'jobs:\n  j:\n    steps:\n      - ? uses\n        : actions/checkout@v4' "actions/checkout@v4"
expect_bad "json" "$wf" '{"jobs":{"j":{"steps":[{"uses":"actions/checkout@v4"}]}}}' "actions/checkout@v4"
expect_bad "upper-case key" "$wf" $'jobs:\n  j:\n    steps:\n      - USES: actions/checkout@v4' "actions/checkout@v4"
expect_bad "reusable workflow" "$wf" $'jobs:\n  j:\n    uses: org/repo/.github/workflows/x.yml@main' "org/repo"
expect_bad "uses inside an action" "a/action.yml" $'runs:\n  using: composite\n  steps:\n    - uses: ./b' "no uses: allowed inside an action"
expect_bad "nested action.yaml" "a/b/action.yaml" $'runs:\n  using: composite\n  steps:\n    - uses: x/y@v1' "no uses: allowed inside an action"
expect_bad "second document" "$wf" $'jobs:\n  j:\n    steps:\n      - uses: ./x\n---\njobs:\n  k:\n    steps:\n      - uses: actions/checkout@v4' "exactly one is allowed"
expect_bad "upper-case file name" "a/Action.YML" $'runs:\n  using: composite\n  steps:\n    - uses: x/y@v1' "no uses: allowed inside an action"
expect_bad "does not parse" "$wf" $'jobs: [unclosed' "does not parse"
echo "ok: check-uses.sh accepts ./ in workflows and rejects 13 other forms"
