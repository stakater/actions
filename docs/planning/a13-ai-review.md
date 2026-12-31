# A.13 — `ai-review`: an advisory AI review on a pull request

Story: `docs/roadmap.md` A.13 (🔨 In progress; approved by the owner 2026-12-31, relayed by the
requester). ⚠️ Deviation from `docs/method.md`: the implementation is
in the same PR as this doc, ahead of approval, at the requester's instruction. The PR was
merged without a review recorded on GitHub.
Driver: `stakater/Forecastle` #608 adds an AI review that runs a third-party image directly
with `uses: docker://…`, which ADR-002 does not allow.

## Why (one paragraph)

Maintainers want a first review pass on pull requests, mostly from forks. The reviewer needs a
write token and a model API key, so it is the kind of third-party code this repository exists to
own. Without a shared action each repository would pin its own copy, with its own prompt and its
own mistakes around `pull_request_target`.

## Governing constraints

- ADR-002: a composite with no `uses:` inside it.
- ADR-003: an own replacement (kind 1): bash and `docker`. The upstream action is a docker
  action, which `hack/vendor.sh` refuses.
- ADR-004: the image is pinned by digest and at least 7 days old.
- ADR-005: nothing cached.
- ADR-007: no real model, GitHub API or image in the tests; `docker` is a stub on `PATH`.
- Threat model P12: the caller uses `pull_request_target`, so no pull-request code may be
  checked out or run. The action does not mount the workspace.
- Invariants 5 and 6: inputs through `env:`; the token and key masked, never on a command line.

## Prior art

[PR-Agent](https://github.com/The-PR-Agent/pr-agent) (MIT), the reviewer this wraps.
`docs/references.md` has no entry for AI review: a gap, and a risk to accept in the approval.
`setup-qemu` is the pattern for running a pinned image, `pr-comment` for the stub tests.

## Design

`ai-review/action.yml`, one step running `ai-review/ai-review.sh`.

| Input | Default | Purpose |
|---|---|---|
| `api-key` | required | OpenRouter API key |
| `token` | `${{ github.token }}` | Reads the pull request, posts comments |
| `model` | `openrouter/z-ai/glm-5.3:free` | Model to use |
| `fallback-models` | two free models | Newline-separated, tried in order |
| `max-model-tokens` | `200000` | Context limit for models PR-Agent does not know |
| `instructions` | the generic review prompt | Added to PR-Agent's own prompt |
| `max-findings` | `10` | Most findings to report |

`ai-review.sh`, in order:

1. Fail if `api-key` or `token` is empty. Mask both.
2. Fail unless the event is `pull_request` or `pull_request_target`.
3. Fail unless `max-model-tokens` and `max-findings` are positive integers and every model
   starts with `openrouter/`.
4. Build the fallback list as JSON with `jq`.
5. Read the event's action from the payload and pass it as PR-Agent's `pr_actions`. PR-Agent
   skips an action not in that list and still succeeds, so `labeled` would review nothing.
6. Export the settings with `__` names (bash cannot export the dotted form), with
   `auto_review` on and `auto_improve`, `auto_describe` and PR labels off.
7. `docker run --rm` the image by digest, passing variables by name only (`-e NAME`) and
   mounting only the event payload, read-only.

Image: `docker.io/pragent/pr-agent`, `0.51.0-github_action`, published 2026-11-30,
`sha256:94c7134dc1d6addde4e3d62738d6076996e3cf0ef561fc5e15eb72d46667e2dd`. Its build attestation
verified with `gh attestation verify` on 2026-12-31.

The caller keeps what an action cannot own: the trigger, the `ai-review` label condition, the
label removal, `permissions:` and the timeout.

Not supported: other model gateways, PR-Agent's other commands, reviewing on a comment, failing
the job on findings. The image is published for amd64 and arm64; ⚠️ only the stub tests run on arm64.

## Checks (red first)

`ai-review/testdata/test.sh` with a stub `docker` that records its arguments and environment,
run by `.github/workflows/test-ai-review.yaml`:

- a `labeled` event runs the pinned digest once, with `pr_actions` set to `["labeled"]`;
- the key and token are in the environment and not in the arguments;
- the only mount is the event payload;
- multi-line instructions and the fallback list arrive unchanged;
- a failing container fails the action;
- each of these fails with its reason and does not start the container: empty key, a `push`
  event, a non-integer limit, a model without the `openrouter/` prefix.

Manual, because no stub can show it: one real review in `stakater/Forecastle`.

## What leaves the runner

The title, description, commit messages and diff go to OpenRouter and the model's provider. Some
free models may train on them, so the README says to use the defaults on public repositories
only. The text is untrusted: a pull request can try to steer the review, so findings are advice.

## Human steps and outward-facing actions

- Approve the story by reviewing the pull request, merge it, then cut the release.
- Each calling repository sets its own API key secret.

## Out of scope

- A shared reusable workflow for the trigger and label, so callers are thinner: worth a story
  once a second repository uses this. ADR-008 defines kinds of pipeline and this is not one.
- Moving Forecastle's other workflows to `stakater/actions`: M.3.

## Done means

The roadmap Done line; `make verify` green; `README.md`, `CHANGELOG.md` and
`ai-review/README.md` updated; Forecastle #608 changed to
`stakater/actions/ai-review@<sha> # vX.Y.Z` before it merges.
