# ghcr-cleanup

Deletes tagged images from one GHCR container package with `gh api`, together with the platform
manifests and cosign artifacts that belong only to them. Replaces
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
| `owner` | `''` | Package owner (user or organization, detected). Required with bare tags. |
| `package` | `''` | Package name; may contain `/` (e.g. `charts/reloader`). Required with bare tags. |
| `delete-tags` | (required) | Comma- or newline-separated. Either **all bare tags** (`v1.2.3`) or **all full references** (`ghcr.io/owner/package:v1.2.3`), all in one package. |
| `dry-run` | `false` | Exactly `true` or `false`. `true` lists what would be deleted. |

No outputs.

**No implicit package.** `owner` and `package` have no defaults: a delete tool should not guess. With
bare tags both are required. With full references they come from the references; every reference must
name the same package, and if `owner`/`package` are also set they must match. dataaxiom expected bare
tags; `reloader-enterprise` passes full references (`${GHCR_IMAGE_REPOSITORY}:${TAG}`), which work as is.
Note that its repository owner is `stakater-ab` while the image lives under `ghcr.io/stakater`.

## Behaviour

1. **Validate every entry first** (no API calls): form, `ghcr.io/` prefix, tag syntax, owner and package
   syntax, a single package. Digest references (`@sha256:...`) are rejected. Any error stops the run
   before anything is read or deleted.
2. **Plan**, reading the package versions (all pages) and manifests from the registry:
   - the version carrying each tag. A tag that is not found is a warning. If that version also carries
     tags that are not being deleted, the run fails and **nothing** is deleted (deleting it would remove
     those tags too; dataaxiom re-tags around this, nobody here relies on it);
   - for a multi-arch index, its untagged child manifests (platform images, attestations), **except**
     children that another kept tagged image references: those are kept, with a warning. To know that,
     the action reads the manifest of **every** tagged version that stays (one registry GET each, so a
     package with N kept tags costs N requests). Any failed read (429, 5xx, a ghost image's 404) aborts
     the run before anything is deleted: "could not read" is never taken as "no children";
   - a tag whose image is itself a platform manifest of a kept index is refused (nothing deleted);
   - cosign artifacts of every digest above: versions tagged `sha256-<hex>.sig`, `.att`, `.sbom`, only
     when that is the version's only tag (otherwise kept, with a warning).
3. **Delete** the plan leaves first (cosign artifacts, then children, then the tagged versions), each
   version once even when two deleted indexes share a child or artifact, or print it in dry-run. No
   reads are interleaved with deletions. If a DELETE fails, the run stops and lists what was not
   deleted; because leaves go first nothing is orphaned, and re-running the same input finishes the job.

## Not supported (no caller uses them)

`delete-untagged`, `keep-n-tagged`/`keep-n-untagged`, `older-than`, `delete-ghost-images`,
`delete-orphaned-images`, wildcards/regex, `exclude-tags`, `validate`, multiple packages per call.
`delete-untagged` is left out on purpose: an untagged version is often a platform manifest of a
still-tagged multi-arch image, and deleting it breaks that image.

Tested only against stubs of `gh` and the registry (`testdata/`); the first real run will be the
first real deletion.
