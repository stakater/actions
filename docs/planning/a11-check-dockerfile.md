# A.11 — `check-dockerfile`: a repository gate for Dockerfiles

Story: `docs/roadmap.md` A.11 (👍 Approved by the owner on 2026-12-19, 🔨 In progress with
this PR). Driver: a component monorepo that builds a dozen container images is moving its
pipelines to `stakater/actions` and adding repository gates: today none of its Dockerfiles
pins its base image by digest, several set no `USER`, and the base images come from four
registries, some unapproved. The owner's direction: "remember we should put common stuff in
the stakater/actions repository". The same rules apply to every Stakater repository that
builds an image, so the check belongs here, not in a per-repository script.

## Why (one paragraph)

A `FROM image:tag` rebuilds against whatever the tag points to on the day, so two builds
of the same commit can differ and a moved tag reaches production unreviewed; `FROM` from a
registry nobody vetted bypasses the approved-images process; `latest` pins nothing; a final
stage without `USER` runs as root; and `curl … | sh` in a `RUN` executes code nobody has
seen. hadolint catches some of these (DL3006, DL3007, DL3002) but not the registry
allow-list, is a third-party action (ADR-002), and has no baseline that only shrinks, so a
repository with existing debt cannot switch it on without fixing everything first. One
small bash check with a shrinking baseline lets a repository turn the gate on today, fail
on new debt, and pay the old debt down file by file.

## Governing constraints

- ADR-002: a composite of bash only; no `uses:` inside it.
- ADR-003: an own replacement (kind 1). It implements the five rules the first caller
  needs and nothing of hadolint's wider rule set; the README says so.
- ADR-005: nothing cached.
- ADR-007: the test runs on `ubuntu-24.04` and `ubuntu-24.04-arm`, with fixtures in the
  repository and no external service; every negative case asserts the reason.
- CLAUDE.md invariant 5: inputs reach `check.sh` through `env:` (`IN_GLOB`,
  `IN_APPROVED_REGISTRIES`, `IN_BASELINE`); the run block starts with `set -euo pipefail`;
  the script passes shellcheck.
- CLAUDE.md "a check that cannot run must fail, never skip silently": no Dockerfile
  matched, a missing baseline file, or an unparsable baseline entry fail the step.

## Prior art

`docs/references.md` §1 (treat what a pipeline runs as untrusted until pinned) and §4
(Scorecard's "Pinned-Dependencies" check, which flags `FROM` by tag and `curl | sh` in
Dockerfiles). hadolint's DL3006 (tag the image), DL3007 (no `latest`), DL3002 (no `USER
root` last) are the closest rules; the registry allow-list has an equivalent in hadolint's
`trustedRegistries` configuration. The shrinking-baseline pattern follows the per-repository
checks Stakater already runs (an allow-list file with a reason per line, "the list only
shrinks").

## Design

`check-dockerfile/action.yml`: inputs `glob` (newline-separated shell globs relative to the
working directory, default `**/Dockerfile*`; `.git/` is never scanned), `approved-registries`
(newline-separated hosts or host/path prefixes; empty turns `from-registry` off), `baseline`
(path to a file; empty means none). Output `findings`: the number of `NEW` findings. One step
runs `check-dockerfile/check.sh`.

`check.sh`, in order:

1. Expand the globs (`globstar`, `nullglob`), drop directories and anything under `.git/`,
   sort and de-duplicate; zero files is an error (exit 2).
2. Read the baseline: a line is `<path> # <reason>`; blank lines and `#` comments are
   skipped; a line without ` # reason`, or a path listed twice, is a `BAD` entry (fails).
3. Parse each Dockerfile line by line: CRLF stripped, comment lines dropped (also inside a
   continuation, as Docker does), lines ending in `\` joined, heredoc bodies (`<<EOF` …
   `EOF`, also `<<-` and quoted delimiters) appended to their instruction. `ARG NAME=value`
   (several per line, quotes stripped, earlier ARGs substituted) records a default; an `ARG
   NAME` without a value keeps an earlier default, as Docker does with global ARGs.
4. Rules, each with its id in the finding:
   - `from-digest`: every `FROM` image carries `@sha256:<64 hex>`. `FROM scratch` and a
     `FROM` naming an earlier stage (`AS name`, case-insensitive) are exempt. `${ARG}` and
     `$ARG` are substituted from the file's defaults (`${X:-fallback}` and `${X:+alt}`
     understood); an ARG with no default leaves the image unresolved, reported as unpinned
     with the ARG's name.
   - `from-registry`: the image's name, with Docker Hub's implicit `docker.io/library/` or
     `docker.io/` added when the first component is not a host (no `.`, no `:`, not
     `localhost`), must equal an approved entry or start with `<entry>/`. Off when the list
     is empty. A name that still contains an unresolved ARG fails the rule.
   - `no-latest`: the tag is `latest`, or there is neither tag nor digest. A `:latest@sha256`
     reference is still reported: the digest pins it, the tag misleads the reader.
   - `user`: the last `USER` in the final stage, inherited through `FROM <stage>` chains,
     exists and is not `root` or `0` (the part before `:`). A base image's own `USER` is
     unknown to the check, so an image whose base runs as non-root must still say so.
   - `no-pipe-to-shell`: the text of a `RUN` (joined, heredoc included) matches `curl …|
     sh`, `wget …| bash` (also `sh -s`, `zsh`, `dash`, `ash`, `sudo`, `sudo -E`), or `| sudo
     sh`. The `RUN`'s first line is reported.
5. Report: `NEW <file>: <rule-id>: <detail>` (plus a `::error file=,line=` annotation) for a
   file not in the baseline; `KNOWN <file>: …` for a baselined file; `FIXED <file>: …` for a
   baselined file with no finding, or one the globs did not match ("delete the entry");
   `BAD baseline <file>:<line>: …`. Then one summary line with the counts, `findings=<NEW>`
   to `GITHUB_OUTPUT`, exit 1 if NEW, FIXED or BAD is non-zero.

The baseline is per file, as the first caller asked: a listed file can regress on a
second rule until its entry is deleted. The README states it.

Not supported, stated in the README: hadolint's other rules, the `escape=` parser
directive, `--build-arg` values (only defaults in the file), the `USER` of a base image,
`ONBUILD` instructions, Dockerfiles outside the working directory.

Not changing: `docker-build-push` (which builds, this checks), `hack/`.

## Checks (red first)

Unit, `check-dockerfile/testdata/test.sh` (run by the test workflow, like
`ghcr-cleanup/testdata/test.sh`; locally in a bash 5 container because the macOS bash is 3.2):
fixtures under `check-dockerfile/testdata/`, `good/` (multi-stage, ARG default pinned by
digest, `--platform` flag, `scratch`, `FROM <stage>`, heredoc, `curl | tar`, `USER
1001:0`) passes with exit 0 and `findings=0`; each `bad/*` file fails with exactly the
expected `NEW` lines (digest, registry, Docker Hub implicit names, `latest`, no tag, ARG
without default, no USER, `USER root`, `USER 0:0`, inherited USER, four pipe forms including
a continuation and an exec-form `RUN`); the summary counts match; a baseline listing
`bad/user.Dockerfile` turns its lines into `KNOWN` and lowers the count; a baseline listing
`good/Dockerfile` reports `FIXED` and fails even when nothing else does; a line without a
reason reports `BAD` and fails; a duplicate path is `BAD`; a missing baseline file fails; a
glob matching nothing fails with "no Dockerfile matched"; an empty `approved-registries`
turns `from-registry` off.

Action, `.github/workflows/test-check-dockerfile.yaml`, `permissions: {}`, matrix
`ubuntu-24.04` × `ubuntu-24.04-arm`, plain-git bootstrap: runs `testdata/test.sh`; runs the
action on `good/` and asserts `findings == 0`; runs it on `bad/` with `continue-on-error`
and asserts the outcome is `failure` and `findings` equals the fixture count; runs it with
the KNOWN baseline and asserts the lower count.

Static: `make verify`.

## Human steps and outward-facing actions

Review and merge of the PR; the next release (`docs/releasing.md`). Nothing in repository
or organisation settings. The caller writes its baseline (one line per Dockerfile with a
story in the reason) and decides its approved registries.

## Out of scope

- hadolint's remaining rules (a caller that wants them runs hadolint through an installer,
  a story of its own).
- A check on `COPY --from=<image>` references (same pinning question; follow-up).
- A per-rule baseline (the first caller baselines whole files; revisit when a caller needs
  finer grain).
- A reusable `container-image` pipeline that runs this check (ADR-008, ST.4).

## Done means

Roadmap A.11 Done line: `check-dockerfile` merged with its test workflow green on amd64 and
arm64, every negative case failed for its reason as read from the log; `README.md` Actions
index, `docs/migrating.md` row, `CHANGELOG.md` `Unreleased` and the action README written;
`make verify` green. Open ⚠️: none beyond the "Not supported" list.
