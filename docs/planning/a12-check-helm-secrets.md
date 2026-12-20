# A.12 — `check-helm-secrets`: no literal values in a chart's Secret templates

Story: `docs/roadmap.md` A.12 (👍 Approved by the owner on 2026-12-19, 🔨 In progress with
this PR). Driver: a chart monorepo moving its pipelines to `stakater/actions` is adding
repository gates and found Secret templates whose `data:`/`stringData:` entries are
written out in the template itself (base64 private keys, passwords, whole HTML pages). The
owner's direction: "remember we should put common stuff in the stakater/actions repository".
Every Stakater chart repository has the same rule, so the check belongs here. Built after
A.11 (`check-dockerfile`), on a separate branch, with the same baseline format.

## Why (one paragraph)

A value written into a Secret template is a value in git history, in every packaged chart
version and in every cluster the chart reaches, and it is the same in all of them: a
rotation is a chart release. Helm's own tooling does not flag it (`helm lint` checks
structure, not content), secret scanners look for known token shapes and miss a base64
password or a private key with a custom header, and a reviewer reading a 60-file chart does
not see it. A text scan of the templates for Secret entries without a template expression
catches every one, in seconds, with no cluster. A shrinking baseline lets a repository with
17 such files turn the gate on today.

## Governing constraints

- ADR-002: a composite of bash only; no `uses:` inside it.
- ADR-003: an own replacement (kind 1). One rule, `literal-secret-data`; no YAML library
  (the runner has none we pin) and no chart rendering.
- ADR-005: nothing cached.
- ADR-007: the test runs on `ubuntu-24.04` and `ubuntu-24.04-arm`, with fixtures in the
  repository and no external service; every negative case asserts the reason.
- CLAUDE.md invariant 5: inputs reach `check.sh` through `env:` (`IN_GLOB`, `IN_CHARTS`,
  `IN_BASELINE`); the run block starts with `set -euo pipefail`; the script passes
  shellcheck.
- CLAUDE.md invariant 6, applied to what the check finds: a value it reports may be a real
  credential, so the log shows at most a short prefix and the annotation none of it.
- CLAUDE.md "a check that cannot run must fail, never skip silently": no chart directory, no
  template file, a missing baseline file, or an unparsable baseline entry fail the step.

## Prior art

`docs/references.md` §1 (nothing a pipeline runs or ships is trusted until reviewed). The
per-repository scripts Stakater chart repositories run today (an allow-list file with a
reason per line, "the list only shrinks") and `check-dockerfile` (A.11), whose baseline
format and report lines this check copies so a caller learns one convention.

## Design

`check-helm-secrets/action.yml`: inputs `glob` (newline-separated globs of chart
directories, default `*/helm`), `charts` (newline-separated chart directories, added to
the globs' matches; a non-directory fails), `baseline` (as A.11). Output `findings`. One
step runs `check-helm-secrets/check.sh`.

`check.sh`, in order:

1. Collect chart directories from the globs (`globstar`, `nullglob`, directories only,
   `.git/` skipped) and the list, normalised (`./` and trailing `/` dropped), de-duplicated,
   sorted; none is an error (exit 2). For each, `templates/**/*.yaml|yml|tpl`; a chart
   without `templates/` is a warning; no file at all is an error (exit 2).
2. Read the baseline exactly as A.11 does (`<path> # <reason>`; `BAD` on a missing reason or
   a duplicate).
3. Scan each file as text. Documents split on a line starting with `---`. Per document:
   the first top-level `kind:` (unquoted, comment stripped), wherever it stands; each
   top-level `data:`/`stringData:` line with nothing after the colon opens a block. Inside
   the block, blank lines, comments and lines that are only a template action (`{{ … }}`)
   are neither content nor the block's end; the block ends at the next line at indentation
   0. The first content line fixes the entry indentation; a line at that indentation
   matching `<key>: <value>` (key plain or quoted) is an entry; deeper lines belong to the
   previous entry. A value `|`/`>` with modifiers is a block scalar: its content is every
   following line deeper than the entry indentation, with the content indentation removed,
   joined by newlines. An inline value loses a trailing comment and surrounding quotes;
   `~` and `null` are empty. An empty value, or a value containing `{{`, is not a finding.
   Entries are collected and reported only if the document's kind is `Secret`.
4. Report, as A.11: `NEW <file>: literal-secret-data: <key>: literal value "<prefix>…" (<n>
   characters) (line <l>)` with a `::error file=,line=` annotation carrying the key and the
   length only; `KNOWN`, `FIXED` (also for a listed file no checked chart contains), `BAD`;
   the summary with chart and file counts; `findings=<NEW>`; exit 1 on any NEW, FIXED or
   BAD. The prefix is at most 12 characters and at most half the value's length, so the
   value is never shown whole.

Not supported, stated in the README: flow mappings, anchors, multi-line plain scalars, a
templated `kind:` or `data:` key, Secrets not at the top level (a `List`), literals that
arrive through `values.yaml`, judging what kind of literal it is, a per-key baseline.

Not changing: `check-dockerfile` (A.11), `hack/`.

## Checks (red first)

Unit, `check-helm-secrets/testdata/test.sh` (run by the test workflow; locally in a bash 5
container because the macOS bash is 3.2): fixtures under `check-helm-secrets/testdata/`.
`charts/good/helm` (templated inline and block values, a `{{- if }}`-wrapped Secret, a
`{{- range }}` in a block, every empty form, a ConfigMap with literals, a multi-document
file with a Deployment, a `data:` line templated whole, a helper `.tpl`, a `NOTES.txt` that
must not be scanned) passes with `findings=0` and "5 template files". `charts/bad/helm`
fails with exactly 8 `NEW` lines: two inline scalars (prefix 4 of 8 characters), three block
scalars (`|`, `>-`, `|-`; the templated `tls.crt` and `templated.html` in the same blocks
pass), `kind:` after `stringData:`, a `data:` block wrapped and interrupted by `{{- if }}`
lines (the templated `fine` passes), a literal in a `.tpl`; each on the key's line; the
annotation carries no value. The `charts` input adds `other/chart` (given twice, once with
`./` and a trailing `/`), a chart without `templates/` warns, one- and two-character values
show as `…` and `a…`. A list alone with an empty glob works. Baseline: KNOWN lowers the
count to 6 with 2 known; FIXED for a listed file with no findings, and for a listed file no
checked chart contains; BAD without a reason; a missing baseline file exits 2. Refusals, all
exit 2 with the reason: no chart matched, no template file, a listed chart that is not a
directory, both inputs empty.

Action, `.github/workflows/test-check-helm-secrets.yaml`, `permissions: {}`, matrix
`ubuntu-24.04` × `ubuntu-24.04-arm`, plain-git bootstrap: runs `testdata/test.sh`; runs the
action on the good chart (`findings == 0`), on the glob plus `charts` (outcome `failure`,
`findings == 11`), with the KNOWN baseline (`failure`, `6`) and the FIXED baseline
(`failure`, `0`).

Static: `make verify`.

## Human steps and outward-facing actions

Review and merge of the PR; the next release (`docs/releasing.md`). Nothing in repository
or organisation settings. The caller writes its baseline (one line per template with the
story that moves the value) and decides whether a public certificate or an HTML page in a
Secret is debt or a ConfigMap in disguise.

## Out of scope

- A check on `values.yaml` defaults that are credentials (a story of its own; different
  signal, different false positives).
- Rendering the chart with `helm template` and checking the output (needs `setup-helm`,
  values per environment, and loses the file and line).
- A shared baseline library for `check-dockerfile` and this action: the two scripts carry
  the same forty lines; a third check with a baseline is the moment to extract
  `lib/baseline.sh` (callers check out the whole repository at one commit, so
  `$GITHUB_ACTION_PATH/../lib` would resolve).
- A reusable `helm-chart` pipeline that runs this check (ADR-008, ST.4).

## Done means

Roadmap A.12 Done line: `check-helm-secrets` merged with its test workflow green on amd64
and arm64, every negative case failed for its reason as read from the log; `README.md`
Actions index, `docs/migrating.md` row, `CHANGELOG.md` `Unreleased` and the action README
written; `make verify` green. Open ⚠️: none beyond the "Not supported" list.
