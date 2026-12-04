#!/usr/bin/env bash
# Installs the pinned lint tools into $1 (default $RUNNER_TEMP/bin), each checked
# against its sha256. Versions and checksums come from the environment, set in
# .github/workflows/ci.yaml where Renovate keeps the versions current (ADR-004).
set -euo pipefail

bin="${1:-${RUNNER_TEMP:?}/bin}"
: "${ACTIONLINT_VERSION:?}" "${ACTIONLINT_SHA256:?}" "${ZIZMOR_VERSION:?}" "${ZIZMOR_SHA256:?}"
: "${SHELLCHECK_VERSION:?}" "${SHELLCHECK_SHA256:?}"
mkdir -p "$bin"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

fetch() { # url sha256 file
  curl -sSfL --retry 3 -o "$tmp/$3" "$1"
  echo "$2  $tmp/$3" | sha256sum -c -
}

fetch "https://github.com/rhysd/actionlint/releases/download/v${ACTIONLINT_VERSION}/actionlint_${ACTIONLINT_VERSION}_linux_amd64.tar.gz" \
  "$ACTIONLINT_SHA256" actionlint.tar.gz
tar -xzf "$tmp/actionlint.tar.gz" -C "$bin" actionlint

fetch "https://github.com/zizmorcore/zizmor/releases/download/v${ZIZMOR_VERSION}/zizmor-x86_64-unknown-linux-gnu.tar.gz" \
  "$ZIZMOR_SHA256" zizmor.tar.gz
tar -xzf "$tmp/zizmor.tar.gz" -C "$bin" zizmor

fetch "https://github.com/koalaman/shellcheck/releases/download/v${SHELLCHECK_VERSION}/shellcheck-v${SHELLCHECK_VERSION}.linux.x86_64.tar.xz" \
  "$SHELLCHECK_SHA256" shellcheck.tar.xz
tar -xJf "$tmp/shellcheck.tar.xz" -C "$bin" --strip-components=1 "shellcheck-v${SHELLCHECK_VERSION}/shellcheck"

"$bin/actionlint" -version
"$bin/zizmor" --version
"$bin/shellcheck" --version
