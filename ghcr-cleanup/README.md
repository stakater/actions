# ghcr-cleanup

Deletes tagged images from a GHCR container package with `gh api`, including the platform and
attestation manifests of a multi-arch image. Replaces
[`dataaxiom/ghcr-cleanup-action`](https://github.com/dataaxiom/ghcr-cleanup-action) for `delete-tags`.

## Usage

```yaml
- uses: stakater/actions/ghcr-cleanup@<full-commit-sha> # <tag>
  with:
    token: ${{ secrets.GHCR_TOKEN }}
    delete-tags: ghcr.io/stakater/reloader-enterprise:v1.2.3
```

## Inputs

| Input | Default | Description |
|---|---|---|
| `token` | (required) | `read:packages` and `delete:packages` on the package. |
| `owner` | repository owner | Package owner (user or organization, detected). |
| `package` | repository name | Package name; may contain `/` (e.g. `charts/reloader`). |
| `delete-tags` | (required) | Comma- or newline-separated. Each entry is a **tag** (`v1.2.3`) or a **full image reference** (`ghcr.io/owner/package:v1.2.3`). |
| `dry-run` | `false` | List what would be deleted. |

No outputs.

**Full references.** dataaxiom expects bare tag names; `reloader-enterprise` passes full references
(`${GHCR_IMAGE_REPOSITORY}:${TAG}`). This action accepts both: for a reference, `ghcr.io/` is stripped and
owner, package and tag are taken from it, overriding the `owner`/`package` inputs for that entry.

## Behaviour

- For each tag: find the package version carrying it, read its manifest from the registry, and delete
  the version plus every **untagged** version it references (platform images, attestations).
- A tag that is not found is a warning, not a failure.
- If the version carries other tags too, deleting it would remove them as well: the action refuses
  and fails for that entry (dataaxiom re-tags around this; nobody here relies on it).

## Not supported (no caller uses them)

`delete-untagged`, `keep-n-tagged`/`keep-n-untagged`, `older-than`, `delete-ghost-images`,
`delete-orphaned-images`, wildcards/regex, `exclude-tags`, `validate`, multiple packages per call.
`delete-untagged` is left out on purpose: an untagged version is often a platform manifest of a
still-tagged multi-arch image, and deleting it breaks that image. A child manifest that is also
referenced by a *different* tagged index is not detected (rare: identical builds under two indexes).
