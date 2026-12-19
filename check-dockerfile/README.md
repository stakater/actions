# check-dockerfile

Checks every Dockerfile in a repository against five rules and fails the step on a new
finding. A baseline file lets a repository with existing debt switch the gate on today: a
listed file's findings are reported but do not fail, and the list can only shrink. Bash
only; no network. Replaces [`hadolint/hadolint-action`](https://github.com/hadolint/hadolint-action)
for these rules, and the per-repository scripts that did the same.

## Usage

```yaml
- uses: stakater/actions/check-dockerfile@<full-commit-sha> # <tag>
  with:
    approved-registries: |
      ghcr.io/stakater/ubi
      registry.redhat.io
    baseline: hack/dockerfile-baseline.txt
```

## Inputs

| Input | Default | Description |
|---|---|---|
| `glob` | `**/Dockerfile*` | Shell globs of the Dockerfiles to check, one per line, relative to the working directory; `**` crosses directories. `.git/` is never scanned. No match fails the step. |
| `approved-registries` | `''` | Registries or image-name prefixes a `FROM` may use, one per line. An entry matches an image whose normalised name equals it or starts with `<entry>/`. Empty turns `from-registry` off. |
| `baseline` | `''` | Path of the baseline file (below). A path that does not exist fails the step. |

## Outputs

| Output | Description |
|---|---|
| `findings` | Number of `NEW` findings. |

## Rules

Each finding is one line, `NEW <file>: <rule-id>: <detail> (line <n>)`, plus a GitHub
annotation on the file and line.

| Rule id | What fails |
|---|---|
| `from-digest` | A `FROM` image without `@sha256:<64 hex>`. `FROM scratch` and a `FROM` naming an earlier stage (`AS name`) are exempt. `${ARG}` and `$ARG` are expanded from the file's `ARG` defaults (`${X:-fallback}` and `${X:+alt}` understood), so `ARG BASE=image@sha256:…` then `FROM ${BASE}` passes; an ARG without a default in the file cannot be checked and is reported, with its name. |
| `from-registry` | The image's registry is not on `approved-registries`. An image without a registry is Docker Hub: `debian:12` is `docker.io/library/debian`, `curlimages/curl:8.23.0` is `docker.io/curlimages/curl`. An image whose registry comes from an ARG without a default is reported. Off when the list is empty. |
| `no-latest` | A `FROM` by `:latest`, or with neither tag nor digest. `image:latest@sha256:…` is still reported: the digest pins it, the tag misleads the reader. |
| `user` | The final stage does not end as a non-root user: no `USER` at all, or the last `USER` (through `FROM <stage>` chains, as Docker inherits it) is `root` or `0` before any `:group`. A base image's own `USER` is unknown to the check, so a stage whose base already runs as non-root must still say `USER`. |
| `no-pipe-to-shell` | A `RUN` (continuations joined, heredoc bodies included, exec form too) with `curl …\| sh`, `wget …\| bash` (also `sh -s`, `zsh`, `dash`, `ash`, through `sudo` or `sudo -E`), or `\| sudo sh`. `curl … \| tar` is fine. |

## Baseline

One file per line, with a reason after ` # `:

```text
# Dockerfiles with known findings; one line each, with the story that removes it.
images/legacy/Dockerfile # pin the base by digest and set USER, image-hardening story
```

- A listed file's findings are reported as `KNOWN …` and do not fail the step, nor count
  in `findings`.
- A listed file with no finding is `FIXED <file>: …` and **fails**: delete the entry, so
  the list only shrinks. So is a listed file the globs did not match (moved or deleted).
- A line without ` # reason`, a path listed twice, or a baseline file that does not exist
  fails: the list is reviewed text, never a silent allow-list.
- The baseline is **per file**: a listed file that regresses on a second rule is still
  `KNOWN` until its entry is deleted. Keep the list short.

The last line is a summary, `check-dockerfile: <n> files checked, <new> new, <known>
known, <fixed> fixed, <bad> bad baseline entries`. Exit 0 only when new, fixed and bad are
all zero; exit 2 when the check could not run (no file matched, baseline file missing).

## Not supported

- hadolint's other rules (`apt-get` hygiene, `WORKDIR`, `COPY` vs `ADD`, shell checks of
  `RUN`): a caller that wants them runs hadolint through an installer of its own.
- `COPY --from=<image>` references (follow-up: the same pinning question applies).
- The `# escape=` parser directive (a Dockerfile using a backtick escape is parsed wrongly:
  its backslashes are taken as continuations).
- `--build-arg` values: only defaults written in the file are expanded.
- The `USER` of a base image, and `ONBUILD` instructions.
- A per-rule baseline.

## Trust model

Reads files in the working directory and writes to stdout and `GITHUB_OUTPUT` only. No
token, no network, no cache.
