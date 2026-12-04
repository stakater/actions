# check-semver-increased

Checks that one version is greater than another by SemVer 2.0 precedence, in bash. Replaces
[`aleoyakas/check-semver-increased-action`](https://github.com/aleoyakas/check-semver-increased-action).

## Usage

```yaml
- uses: stakater/actions/check-semver-increased@<full-commit-sha> # <tag>
  id: check-version
  with:
    current-version: ${{ steps.new_chart_version.outputs.result }}
    previous-version: ${{ steps.chart_eval.outputs.CURRENT_CHART_VERSION }}
    allow-pre-release: true
- if: steps.check-version.outputs.is-version-increased != 'true'
  run: exit 1
```

## Inputs and outputs

| Input | Default | Description |
|---|---|---|
| `current-version` | (required) | The new version. |
| `previous-version` | (required) | The version to beat. May be a pre-release. |
| `allow-pre-release` | `false` | Exactly `true` or `false`. Allow `current-version` to be a pre-release (`3.0.0-beta.1`). |

| Output | Description |
|---|---|
| `is-version-increased` | `true` or `false`. |

Like upstream, an invalid version (or a pre-release `current-version` without `allow-pre-release`)
fails the step. A leading `v` is accepted. Numbers of any size compare correctly
(no 64-bit overflow) and alphanumeric identifiers compare in ASCII order (`Beta` < `alpha`), per the spec. Build metadata (`+build.1`) does not affect precedence.
