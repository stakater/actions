# Threat model: publishing from the standard pipelines

ADR-008 §2–§3 and ADR-009 controls 2, 4 and 6 decide **that** publishing is separated
from repository code and that credentials only reach the standard. This page says
**how**, as requirements the standard workflows must meet before they publish anything
real (story ST.1). It was written from three review rounds of the ADRs; every requirement
has a status. ST.1b (images) built P1–P5, P7 and P12; ⚠️ none of it has run end to end yet (waiting on the owner steps in `stakater/actions-e2e`).

## Assets and attackers

- **Assets:** registry credentials (GHCR, Docker Hub), the signing identity (OIDC
  `id-token` for cosign keyless), published images and charts, GitHub releases and their
  assets, the Helm repository on `gh-pages`, downstream triggers (`release: published`).
- **Attackers:** a contributor with write access (or a compromised account) in one
  repository; code that repository builds (its Makefile, Dockerfile, dependencies); a
  pull request from a fork.
- **Goal of the attacker:** publish or sign something the standard did not build from
  reviewed code, or overwrite another repository's artifacts.

## Requirements

| # | Requirement | Why | Status |
|---|---|---|---|
| P1 | **Three jobs** (the publish job also checks that each downloaded artifact's digest equals the one the verify job output; parsing the OCI index there is a small residual risk). *build* runs repository code without publishing credentials; *verify* (no credentials) reads the build artifacts, generates SBOM and provenance and runs the vulnerability gate; *publish* (credentials, `id-token`) only copies the verified artifact by digest and signs that digest. | Parsers (trivy, chart and SBOM tools) reading repository-built input must not run where credentials live. | built (ST.1b): three jobs plus a digest re-check in publish; the comparison is unit-tested (`hack/oci-digest_test.sh`); ⚠️ end-to-end run pending |
| P2 | In *publish*, fetch `stakater/actions` at `job.workflow_sha` first, into a directory artifacts cannot reach; download artifacts by exact name into a separate directory. | A planted file (e.g. a `.git/config`) in the fetch path could execute code. | built (ST.1b): publish fetches stakater/actions first, artifacts land in `$RUNNER_TEMP/in`; ⚠️ end-to-end run pending |
| P3 | **Image names are bound to the calling repository.** A map in this repository says which image and chart names each repository may publish (`github.repository` → names). Anything else is refused. | GHCR accepts only a classic PAT, which can write every package of the organisation; without the binding, any repository could overwrite another's image on its own release tag. | built (ST.1b): the image name is derived from `github.repository`, there is no name input; no map needed |
| P4 | The documented `cosign verify` pins both the signer workflow (this repository's standard) and the **source repository** (`--certificate-github-workflow-repository`). | Every standard-built image has the same signer; verifying the signer alone does not prove which repository it came from. | built (ST.1b): the release notes and `docs/pipelines.md` give the command; ⚠️ a negative `cosign verify` with another repository is pending the first release |
| P5 | **Destinations from an allow-list, each bound to its own credential** (ADR-008 §3); the registry host is never a free-form input. | A repository could otherwise send a credential to a host it controls. | built (ST.1b): the host is fixed to `ghcr.io` (only destination so far; Docker Hub in ST.1e) |
| P6 | **No write token on unprotected branches.** (The bypass actor should be scoped per repository, e.g. a deploy key, rather than one organisation-wide app key whose theft would bypass protection everywhere it is installed; whichever is chosen is listed in P8.) In public repositories (no push rulesets), a workflow on any branch can request `packages: write` or `contents: write`. Package "inherit access from repository" is off (per package and in the organisation's defaults) and Actions access is read-only; `gh-pages` and release tags are protected by rulesets whose only bypass actor is a **release GitHub App**, whose key lives in the environment. Releases are immutable. | Otherwise a branch workflow could overwrite images, replace the Helm index, edit releases, or fire `release: published` for downstream rebuilds. ADR-009 control 6 ("bypass list empty") is revised to "only the release app". | owner steps, listed in `docs/pipelines.md` (protected default branch, tag ruleset with the release app as only bypass, immutable releases, package access); open until done per repository and audited |
| P7 | **Environment policies match the kind's flows.** The deployment policy allows protected release tags and, for kinds that publish on merge (docs sites; development images), the protected default branch. | "Release tags only" would stop documented flows. | built (ST.1b) for images: `prepare` refuses a run off the default branch (shown on the fixture, run 47793799663); the environment's branch policy is an owner step |
| P8 | **The PAT (and the release identity's key) are known trade-offs.** One classic PAT with package write access sits in each publishing repository's environment; a repository admin who widens the policy could reach it before the daily audit. It is rotated on a schedule, the audit checks environment policies, and it is replaced as soon as GHCR accepts fine-grained or app tokens. | GHCR's token limitation; documented rather than hidden. | accepted risk |
| P9 | The audit (ADR-009 control 5) also lists packages created since the last run. | A branch workflow can still create a new, lookalike package name. | open (ST.2 / ADR-009 control 5) |
| P11 | **Every secret a kind uses is listed with where it lives.** Not only publishing credentials: downstream-dispatch tokens (write access to another repository), certification credentials, cloud credentials (Terraform), Slack webhooks. Each lives in the publish (or apply) job's environment, or is an accepted risk stated here. | Non-publishing secrets passed through the caller's `secrets:` mapping are readable by branch workflows. | listed for images: `GHCR_TOKEN`, `RELEASE_APP_ID`, `RELEASE_APP_PRIVATE_KEY`, all in the `release` environment; dispatch token and webhook come with ST.1e |
| P12 | **No `pull_request_target` job checks out or builds pull-request code while it holds secrets or write tokens.** The extras that need it (docs preview cleanup, label-triggered e2e) run PR code only in jobs without either. | Fork pull requests are a named attacker; the survey found one repository building and pushing a PR image under `pull_request_target`. | built: the PR standard runs on `pull_request` only, the release on `workflow_dispatch`; neither uses `pull_request_target` |
| P10 | Builds that need private modules or authenticated base images get **scoped, read-only** build credentials, never the publishing ones. | "Build without secrets" would otherwise break those builds. | open (no caller needs build credentials yet) |

Provenance is generated after a build that ran repository code; no SLSA build level is
claimed beyond what that supports.

## Verification

Each `open` requirement becomes a test in ST.1 (a negative case that shows the attack
fails), or a check in the scheduled audit. The page is revised when a requirement changes
status.
