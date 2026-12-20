#!/usr/bin/env bash
# The go-service release's vulnerability gate and SBOM (ST.1b), run in the verify job,
# which holds no credentials.
# Usage: scan.sh <archive.tar> <platforms, comma-separated> <sbom output path>
# Fails if any platform has a fixable HIGH or CRITICAL vulnerability, if the archive has no
# image for a requested platform, or if trivy cannot scan it (an unscanned image never
# passes). Writes a CycloneDX SBOM of the first platform only after every platform passed.
# The repository's own .trivyignore is not honoured: exceptions belong in stakater/actions
# (ST.2), not in the repository under test.
set -euo pipefail

die() { echo "::error::$*" >&2; exit 1; }

archive="${1:-}"
platforms="${2:-}"
sbom="${3:-}"
[[ -f "$archive" && -n "$platforms" && -n "$sbom" ]] || die "usage: scan.sh <archive.tar> <platforms> <sbom path>"
variant="$(basename "$archive" .tar)"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
tar -xf "$archive" -C "$work/" || die "cannot unpack $archive"
[[ -f "$work/index.json" ]] || die "$archive is not an OCI archive (no index.json)"
blob() { printf '%s/blobs/%s' "$work" "${1/://}"; }

# Image manifest descriptors per platform: the archive's top-level entry is either an image
# index (multi-platform) or a single image manifest (platform read from its config).
top="$(jq -c '.manifests[0]' "$work/index.json")"
if [[ "$(jq -r '.mediaType' <<<"$top")" == *index* ]]; then
  descriptors="$(jq -c '[.manifests[] | select(.platform.os != "unknown")]' "$(blob "$(jq -r .digest <<<"$top")")")"
else
  config="$(jq -r '.config.digest' "$(blob "$(jq -r .digest <<<"$top")")")"
  descriptors="$(jq -c --argjson d "$top" '[$d + {platform: {os, architecture, variant}}] | map(.platform |= with_entries(select(.value != null)))' "$(blob "$config")")"
fi

# A single-platform OCI layout for <platform>, sharing the blobs: trivy's own --platform
# does not fail for a platform the layout lacks (it scanned another one, 2026-12-20), so
# the selection is made here.
layout_for() {
  local os arch var d dir
  IFS=/ read -r os arch var <<<"$1"
  d="$(jq -c --arg os "$os" --arg a "$arch" --arg v "${var:-}" \
    '[.[] | select(.platform.os == $os and .platform.architecture == $a and ($v == "" or .platform.variant == $v))] | first // empty' <<<"$descriptors")"
  [[ -n "$d" ]] || die "$variant has no image for $1 (it has: $(jq -r '[.[].platform | [.os, .architecture, .variant] | map(select(. != null)) | join("/")] | join(", ")' <<<"$descriptors"))"
  dir="$work/platform-${1//\//-}"
  mkdir -p "$dir"
  ln -s "$work/blobs" "$dir/blobs"
  cp "$work/oci-layout" "$dir/oci-layout"
  jq -n --argjson d "$d" '{schemaVersion: 2, manifests: [$d]}' >"$dir/index.json"
  echo "$dir"
}

IFS=, read -ra list <<<"$platforms"
for p in "${list[@]}"; do
  dir="$(layout_for "$p")" || exit 1
  rc=0
  # --exit-code 3 for findings, so a trivy error (exit 1) is not mistaken for either result.
  trivy image --quiet --input "$dir" --scanners vuln --ignore-unfixed \
    --severity HIGH,CRITICAL --ignorefile /dev/null --exit-code 3 || rc=$?
  case "$rc" in
    0) echo "$variant ($p): no fixable HIGH or CRITICAL vulnerabilities" ;;
    3) die "$variant ($p) has fixable HIGH or CRITICAL vulnerabilities; nothing is published" ;;
    *) die "trivy could not scan $variant for $p (exit $rc); an unscanned image is not published" ;;
  esac
done

trivy image --quiet --input "$(layout_for "${list[0]}")" --format cyclonedx --output "$sbom" \
  || die "trivy could not write the SBOM of $variant"
echo "$variant: SBOM written ($(basename "$sbom"))"
