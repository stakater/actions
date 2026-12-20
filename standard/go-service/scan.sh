#!/usr/bin/env bash
# The go-service release's vulnerability gate and SBOM (ST.1b), run in the verify job,
# which holds no credentials.
# Usage: scan.sh <archive.tar> <platforms, comma-separated> <sbom output path>
# Fails if any platform has a fixable HIGH or CRITICAL vulnerability, or if trivy cannot
# scan a platform (an unscanned image never passes). Writes a CycloneDX SBOM of the first
# platform only after every platform passed. The repository's own .trivyignore is not
# honoured: exceptions belong in stakater/actions (ST.2), not in the repository under test.
set -euo pipefail

die() { echo "::error::$*"; exit 1; }

archive="${1:-}"
platforms="${2:-}"
sbom="${3:-}"
[[ -f "$archive" && -n "$platforms" && -n "$sbom" ]] || die "usage: scan.sh <archive.tar> <platforms> <sbom path>"
variant="$(basename "$archive" .tar)"

# trivy reads an OCI image as a layout directory, not as an archive (2026-12: "index.json:
# not a directory"), so unpack it first.
layout="$(mktemp -d)"
trap 'rm -rf "$layout"' EXIT
tar -xf "$archive" -C "$layout" || die "cannot unpack $archive"

IFS=, read -ra list <<<"$platforms"
for p in "${list[@]}"; do
  rc=0
  # --exit-code 3 for findings, so a trivy error (exit 1) is not mistaken for either result.
  trivy image --quiet --input "$layout" --platform "$p" --scanners vuln --ignore-unfixed \
    --severity HIGH,CRITICAL --ignorefile /dev/null --exit-code 3 || rc=$?
  case "$rc" in
    0) echo "$variant ($p): no fixable HIGH or CRITICAL vulnerabilities" ;;
    3) die "$variant ($p) has fixable HIGH or CRITICAL vulnerabilities; nothing is published" ;;
    *) die "trivy could not scan $variant for $p (exit $rc); an unscanned image is not published" ;;
  esac
done

trivy image --quiet --input "$layout" --platform "${list[0]}" --format cyclonedx --output "$sbom" \
  || die "trivy could not write the SBOM of $variant"
echo "$variant: SBOM written ($(basename "$sbom"))"
