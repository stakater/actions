# Vision and value proposition

> **📝 Draft.** Written 2026-12-04 from the owner's decision recorded in SA-9916
> ("our repositories use only actions we own; nothing from the wild west"). Stories in
> `docs/roadmap.md` are checked against this page, so it needs the owner's approval.

## The problem

Stakater's pipelines build, sign and publish the images and charts customers install.
Whoever controls a workflow step controls that release. Today those steps come from
about two dozen third-party action repositories (in Reloader and Reloader Enterprise
alone: actions/*, docker/*, azure/setup-helm, 8398a7/action-slack, anothrNick,
peter-evans, aquasecurity/trivy-action, and more).

1. **A tag can be moved.** tj-actions/changed-files (CVE-2025-30066, March 2025) leaked
   secrets from thousands of repositories that used it by tag.
2. **A SHA pin is not a review.** Pinning stops the moved tag, but the pinned commit is
   still code nobody at Stakater read, running with our token and secrets.
3. **Actions download more code at run time.** `setup-go`, `setup-helm` and
   `trivy-action` fetch binaries when they run, mostly unverified. Pinning the action
   does not pin those.
4. **Caching is an attack path.** Actions that cache by default let a pull request
   plant a poisoned entry that a release workflow later restores.

## Who it is for

| Who | What they need |
|---|---|
| Stakater product teams (MTO, SCO, Reloader, the operators) | workflows that build and release with steps they can trust, without each team reviewing third-party code |
| Stakater's security and platform owners | one place to review every change to what CI runs, and an org policy they can enforce ("only `stakater/*`") |
| Customers and Red Hat certification | evidence that the pipeline producing their images runs only reviewed, verified code |

## Value proposition

**Every step a Stakater pipeline runs is code Stakater reviewed, and every tool it
downloads is checked against a checksum Stakater pinned.** One repository, one review
point, one org rule.

## What it is not

- Not a general-purpose action marketplace. An action does what our callers use,
  nothing more.
- Not a fork farm. We rewrite in a few lines of bash where we can, install where it is
  a tool, and vendor only what needs GitHub's runtime API or is large to rewrite
  (ADR-003).
- Not a substitute for least privilege in callers: tokens, permissions and secrets are
  still the calling workflow's job (SA-9819, SA-9824).

## How we know it works

- The org policy allows only `stakater/*` actions in both organisations (SA-9822), and
  no workflow breaks because of it.
- Every caller references `stakater/actions/<name>@<sha>` and nothing third-party.
- Every installer's download is verified; every vendored action's code equals upstream
  at its tag (checked by CI).
- A tool CVE or a new upstream release reaches callers as a reviewed PR here within the
  7-day cooldown plus review time.
