#!/usr/bin/env bash
# Unit test for standard/go-service/release-version.sh (ST.1b): a maintainer-dispatched
# version is accepted only when it is SemVer, new, and greater than the line's last release.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
script="$root/standard/go-service/release-version.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fail=0

# run <version> <existing tags, newline-separated>; sets out (GITHUB_OUTPUT) and log, returns its status.
run() {
  : >"$tmp/out"
  printf '%s' "$2" | VERSION="$1" GITHUB_OUTPUT="$tmp/out" bash "$script" >"$tmp/log" 2>&1
}

accept() { # version tags want-tag want-prerelease
  if ! run "$1" "$2"; then echo "FAIL: '$1' rejected:"; cat "$tmp/log"; fail=1; return; fi
  grep -qx "tag=$3" "$tmp/out" || { echo "FAIL: '$1' tag: $(cat "$tmp/out")"; fail=1; }
  grep -qx "prerelease=$4" "$tmp/out" || { echo "FAIL: '$1' prerelease: $(cat "$tmp/out")"; fail=1; }
}

reject() { # version tags reason
  if run "$1" "$2"; then echo "FAIL: '$1' accepted (tags: $(echo "$2" | tr '\n' ' '))"; fail=1; return; fi
  grep -qF "$3" "$tmp/log" || { echo "FAIL: '$1' rejected for the wrong reason, want '$3':"; cat "$tmp/log"; fail=1; }
}

tags=$'v1.4.25\nv2.0.0-beta.3\nv2.0.0-beta.2\nchart-v3.0.0-beta.6\nmerge-1234\nlatest'

accept 0.1.0            ""      v0.1.0 false
accept v0.1.0           ""      v0.1.0 false
accept 2.0.0-beta.4     "$tags" v2.0.0-beta.4 true
accept 2.0.0            "$tags" v2.0.0 false
accept 1.4.26           "$tags" v1.4.26 false   # another major line: compared with v1.x only
accept 3.0.0-rc.1       "$tags" v3.0.0-rc.1 true # first release of a new line
accept 2.0.0-beta.10    "$tags" v2.0.0-beta.10 true # numeric identifiers compare as numbers

reject 1.2              ""      "not a semantic version"
reject v1.2.3.4         ""      "not a semantic version"
reject 01.2.3           ""      "not a semantic version"
reject 1.2.3+build.5    ""      "build metadata"
reject ""               ""      "not a semantic version"
reject '1.2.3;id'       ""      "not a semantic version"
reject 2.0.0-beta.3     "$tags" "tag v2.0.0-beta.3 already exists"
reject 2.0.0-beta.1     "$tags" "must be greater than v2.0.0-beta.3"
reject 2.0.0-alpha.9    "$tags" "must be greater than v2.0.0-beta.3"
reject 1.4.25           "$tags" "tag v1.4.25 already exists"
reject 1.4.24           "$tags" "must be greater than v1.4.25"

[[ "$fail" == 0 ]] && echo "ok: release-version.sh accepts new increasing SemVer, rejects the rest for the stated reason"
exit "$fail"
