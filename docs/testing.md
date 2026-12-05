# How the actions are tested, and what that does not prove

The short answer to "will these break our pipelines?": each action is well tested **in
isolation**; how it behaves **in a given caller's pipeline** is proven only when that
caller migrates. Plan each migration accordingly (`docs/migrating.md`).

## What is tested

| Level | What | Where |
|---|---|---|
| Static | actionlint, zizmor (medium+), shellcheck on every shell script and composite run block, the only-local-`uses:` guard, the strict-mode check | `make verify`, on every PR and push to `main` |
| Script units | every `hack/` check is shown to accept good input and reject bad input for the stated reason | `hack/*_test.sh` |
| Each action, for real | runs on `ubuntu-24.04`, and on `ubuntu-24.04-arm` for the installers, docker and vendored actions (the 7 glue actions run on amd64 only): the tool installs at the pinned version, outputs are set, a real build/push/login/upload happens against local services | `.github/workflows/test-<name>.yaml` (per-action workflows, `test-harden-runner.yaml` among them, plus `test-vendored.yaml` for the other 4 vendored actions; ⚠️ `test-harden-runner.yaml` reaches StepSecurity's API and downloads its agent, see `harden-runner/README.md`) |
| Negative cases | bogus version, wrong checksum, wrong signer, bad input, shell injection attempts, redirected git remotes, failed API reads: each must fail **for the stated reason** (the tests grep the error) | the same workflows |
| Vendored code | re-vendored from upstream on every PR and weekly; any byte difference fails | `test-vendored.yaml`, `hack/verify-vendored.sh` |
| Release | every test workflow re-run on the exact release commit before tagging | `docs/releasing.md` step 3 |

⚠️ Reviews: PRs #1–#9 were reviewed by review agents in the authoring session, and
blockers were fixed before merge. The written record is partial (none for #2, #6, #7;
see `docs/roadmap.md`), later rounds were often re-reviews by the same reviewer, and
branch protection does not require any review. Treat review as a convention, not a gate.

## What is not tested, and the risk to callers

| Gap | Risk | Mitigation |
|---|---|---|
| No action has run against **real** Slack, GHCR or a real GitHub PR; tests use local listeners, local registries, local git remotes and fake `gh`/`curl`/`git` | an API detail differs from the fake | first real use with `dry-run: true` where available; watch the first run |
| `ghcr-cleanup` has **never deleted anything real** | wrong package or tag deleted | `dry-run: true` first; set `owner`/`package` explicitly |
| Interfaces are narrower than the upstream actions (only inputs Stakater callers used) | a caller relying on an unsupported input fails, loudly (`Unexpected input` warning, or an error) | each README lists what is unsupported; `docs/migrating.md` lists the changes per action |
| Vendored actions are newer majors than most callers use | upstream breaking changes (`github-script` v9, `download-artifact` digest check) | the "Breaking changes for callers" sections in their READMEs |
| `docker-build-push` provenance for **private** repositories (`mode=min`) is untested (this repo is public) | attestation shape differs | check the first private-repo image |
| Self-hosted runners, container jobs, Windows and macOS runners | not supported | Linux X64/ARM64 only; the installers fail with a clear message elsewhere |
| Behaviour under load, retries and rate limits beyond `curl --retry 3` | flaky runs | re-run; report |

The full list of non-blocking review findings is in `docs/roadmap.md`, "Follow-ups from
the reviews".
