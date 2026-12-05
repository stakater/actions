# upload-sarif

Uploads one SARIF file to GitHub code scanning with `gh api`, then waits for GitHub to process it.
Replaces [`github/codeql-action/upload-sarif`](https://github.com/github/codeql-action) for what
Stakater callers use: one file from another tool (stakater/hardened-images uploads its OpenSSF
Scorecard results). CodeQL analysis itself (`init`, `analyze`) is not replaced here.

## Usage

```yaml
permissions:
  security-events: write
steps:
  - uses: stakater/actions/upload-sarif@<full commit sha of a release> # vX.Y.Z
    with:
      sarif_file: results.sarif
```

⚠️ Not in a job that runs `ossf/scorecard-action` with `publish_results: true`: the Scorecard API
then accepts only five named upstream actions in that job (see "Scorecard" below).

## Inputs

| Input | Default | Description |
|---|---|---|
| `sarif_file` | (required) | One SARIF file. Upstream's input name, so callers change only the `uses:` line. Must exist and be a JSON object. |
| `token` | `github.token` | Needs `security-events: write`. Reaches `gh` through `GH_TOKEN`, never argv. |

No outputs (upstream's `sarif-id` is not read by any caller).

## What it does

1. `POST /repos/{repo}/code-scanning/sarifs` with `commit_sha` = `GITHUB_SHA`, `ref` = `GITHUB_REF`
   and the file gzipped and base64-encoded (upstream's defaults for the commit and ref).
2. Polls `GET /repos/{repo}/code-scanning/sarifs/{id}` every 5 seconds, up to about 2 minutes:
   `complete` succeeds; `failed` fails the step with the API's errors; still `pending` at the end
   logs a warning and succeeds, as upstream does.

Fails, with the reason, on: an empty input or token, a missing file or directory, a file that is
not a JSON object, an upload the API refuses, an unreadable processing status.

## Not supported (no caller uses them)

A directory of SARIF files, `category`, `ref`, `sha`, `checkout_path`, `wait-for-processing: false`,
`matrix`, the `sarif-id` output, and SARIF validation beyond "is a JSON object" (GitHub's processing
reports schema errors as `failed`). Upstream also fills in missing `automationDetails` and
fingerprints; this does not. GitHub's size limits apply (the gzipped upload must be under 10 MB).

## Scorecard

With `publish_results: true`, the Scorecard API rejects results unless every step of the job
running `ossf/scorecard-action` is one of `actions/checkout`, `actions/upload-artifact`,
`github/codeql-action/upload-sarif`, `ossf/scorecard-action`, `step-security/harden-runner`
(ossf/scorecard-action v2.6.0 README, "Workflow Restrictions"). This action therefore runs in a
**second job** that downloads the SARIF the Scorecard job uploaded (`download-artifact`), which
also takes `security-events: write` away from the Scorecard job.

## Tests

`test-upload-sarif.yaml`: `testdata/test.sh` runs the script against a fake `gh` (`testdata/gh`):
the posted body decodes back to the file; complete, failed and pending statuses; every refusal
above with its reason. Then the action runs through `uses: ./upload-sarif` with the fake on `PATH`.
⚠️ Not run against the real code-scanning API (ADR-007); the first real run is a caller's.

## Trust model

Bash, `jq`, `gzip`, `base64` and `gh` from the runner image. The token is used only by `gh`, for
the two calls above, to this repository's code-scanning endpoints.
