# ai-review

Has a language model review a pull request and post its findings as comments. It runs
[PR-Agent](https://github.com/The-PR-Agent/pr-agent) (MIT), pinned by digest, against a model on
[OpenRouter](https://openrouter.ai). Replaces `the-pr-agent/pr-agent`.

The review is advice. It is better at spotting problems than at fixing them, so check a finding
before acting on it, and do not make the job a required check.

## Usage

Run it when a maintainer adds a label. `pull_request_target` gives pull requests from forks access
to the key, so **never check out or run pull-request code in this job**.

```yaml
on:
  pull_request_target:
    types: [labeled]

permissions: {}

jobs:
  review:
    if: ${{ github.event.label.name == 'ai-review' }}
    runs-on: ubuntu-latest
    timeout-minutes: 30
    permissions:
      contents: read
      issues: write
      pull-requests: write
    steps:
      - uses: stakater/actions/ai-review@<full-commit-sha> # <tag>
        with:
          api-key: ${{ secrets.OPENROUTER_API_KEY }}
```

## Inputs

| Input | Default | Description |
|---|---|---|
| `api-key` | required | OpenRouter API key. Masked. Give it a low spending limit. |
| `token` | `github.token` | Reads the pull request and comments on it. Masked. |
| `model` | `openrouter/z-ai/glm-5.3:free` | Must start with `openrouter/`. |
| `fallback-models` | two free models | One per line, tried in order. Empty for none. |
| `max-model-tokens` | `200000` | Context limit. Must fit the smallest of the models. |
| `max-findings` | `10` | Most findings to report. |
| `instructions` | a general review prompt | Added to PR-Agent's own prompt. |

No outputs. The event must be `pull_request` or `pull_request_target`; any activity type works.

## Not supported

Other model gateways, PR-Agent's other commands (`describe`, `improve`, `ask`), its PR labels,
reviewing on a comment, and failing the job on findings.

## What leaves the runner

- The pull request's title, description, commit messages, linked issues and diff go to OpenRouter
  and the model's provider. **The default models are free and their providers may train on what they
  are sent: use the defaults on public repositories only.**
- The model sees the diff and a few lines around it, not the rest of the repository.

## Trust model and limits

- The container gets the token, the key and the event payload. The workspace is not mounted.
- Pull-request text is untrusted and can try to steer the review. The worst it can do through this
  action is a misleading comment, as long as the job's permissions are the ones above.
- PR-Agent also reads `.pr_agent.toml` and `AGENTS.md` from the repository's default branch.
- PR-Agent is third-party code holding the token. The digest is what we pinned, and its build
  attestation was verified by hand for this version; ⚠️ nobody at Stakater has reviewed its source.
- Free models are rate limited: a review took 7 to 11 minutes in two trials, and can fail.
- Tested only against a stub of `docker` (`testdata/`), on amd64 and arm64. ⚠️ The image itself is
  not run in CI.
