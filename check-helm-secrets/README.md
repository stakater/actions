# check-helm-secrets

Scans the templates of each Helm chart for `Secret` manifests whose `data:` or `stringData:`
entries are literal values, and fails the step on a new one. A credential written into a
chart template is a credential in git, in every chart package and in every cluster the chart
reaches; a Secret's values belong in `values.yaml` (templated in) or in an external secret.
A baseline file lets a chart repository with existing debt switch the gate on today: a listed
file's findings are reported but do not fail, and the list can only shrink. Bash only, no
YAML library, no network. No third-party action does this; it replaces per-repository
scripts.

## Usage

```yaml
- uses: stakater/actions/check-helm-secrets@<full-commit-sha> # <tag>
  with:
    glob: "*/helm"
    baseline: hack/helm-secrets-baseline.txt
```

## Inputs

| Input | Default | Description |
|---|---|---|
| `glob` | `*/helm` | Shell globs of chart directories, one per line, relative to the working directory; `**` crosses directories. Each chart's `templates/` is scanned recursively for `*.yaml`, `*.yml` and `*.tpl`. A chart without `templates/` is a warning. |
| `charts` | `''` | Chart directories, one per line, added to the globs' matches (duplicates are dropped). A path that is not a directory fails the step. |
| `baseline` | `''` | Path of the baseline file (below). A path that does not exist fails the step. |

No chart directory at all, or no template file in any of them, fails the step (exit 2): the
check never passes by scanning nothing.

## Outputs

| Output | Description |
|---|---|
| `findings` | Number of `NEW` findings. |

## The rule: `literal-secret-data`

For every YAML document (split on `---`) whose top-level `kind:` is `Secret`, wherever that
line stands in the document, each entry of a top-level `data:` or `stringData:` block whose
value contains no `{{` is a finding:

- an inline scalar (`password: cXdlcnR5`, `username: "YWRtaW4="`);
- a block scalar (`tls.key: |` followed by content lines, `page.html: >-`), when its content
  contains no `{{`.

Not a finding: an empty value (`""`, `''`, nothing, `~`, `null`, an empty block), a value
with a template expression anywhere in it, a `data:` line with content after the colon
(`data: {{- toYaml .Values.data | nindent 2 }}`, `data: {}`), and any kind other than
`Secret` (a ConfigMap may carry literals).

The scan is textual, so a Secret wrapped in `{{- if }}` … `{{- end }}`, a block interrupted by
`{{- if }}` lines, or a Secret defined inside a `.tpl` helper is still checked: a line that is
only a template action is neither content nor the end of a block.

Each finding is one line,
`NEW <file>: literal-secret-data: <key>: literal value "<prefix>…" (<n> characters) (line <l>)`,
plus a GitHub annotation on the file and line. **The value is never printed whole:** the
prefix is at most 12 characters and never more than half of the value (so a one-character
value shows as `…`); the annotation carries only the key and the length.

## Baseline

One file per line, with a reason after ` # `:

```text
# Secret templates with literal values; one line each, with the story that removes it.
auth/helm/templates/secret.yaml # move the bootstrap password to values, chart-hardening story
```

- A listed file's findings are reported as `KNOWN …` and do not fail the step, nor count in
  `findings`.
- A listed file with no finding is `FIXED <file>: …` and **fails**: delete the entry, so the
  list only shrinks. So is a listed file no checked chart contains (moved or deleted).
- A line without ` # reason`, a path listed twice, or a baseline file that does not exist
  fails: the list is reviewed text, never a silent allow-list.
- The baseline is **per file**: a listed file that gains a second literal is still `KNOWN`
  until its entry is deleted. Keep the list short.

The last line is a summary, `check-helm-secrets: <c> charts, <f> template files checked, <new>
new, <known> known, <fixed> fixed, <bad> bad baseline entries`. Exit 0 only when new, fixed
and bad are all zero; exit 2 when the check could not run.

## Not supported

- YAML beyond what a Helm template usually is: flow mappings (`data: {a: b}`), anchors and
  aliases, multi-line plain scalars, a `kind:` or `data:` key that is itself templated
  (`kind: {{ .kind }}`), a Secret whose `data:` is not at the top level (a list item, a
  `List` kind). Those pass unchecked.
- Rendering the chart: a literal that arrives through `values.yaml` (`password:
  {{ .Values.password | b64enc }}` with a default in values) is the values file's problem,
  not the template's; a separate check on `values.yaml` would be a story of its own.
- Judging what the literal is: a public certificate, an HTML page and a password are all
  reported; the baseline carries the reason while they are moved.
- A per-rule or per-key baseline.

## Trust model

Reads files in the working directory and writes to stdout and `GITHUB_OUTPUT` only. No
token, no network, no cache. The values it finds may be real credentials: the log shows at
most a short prefix of each, the annotation none of it.
