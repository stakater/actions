---
name: revendor
description: Update a vendored action (checkout, upload-artifact, download-artifact, github-script, harden-runner, attest, deploy-pages) in stakater/actions to a new upstream release. Use when upstream releases, when a vendored action has a security advisory, or when asked to update one of them.
---

# Re-vendor an upstream action

Read `CLAUDE.md` first if you have not. Routine work: no story, unless the update is a
new major that changes inputs callers use (then it needs one and a major release, ADR-006).

1. `hack/vendor.sh <owner/repo> <new tag> <dir>`. Needs `git`, `ruby` and an authenticated `gh`.
   It refuses a tag whose GitHub release is under 7 days old or missing; `--allow-young
   "<reason>"` only with the owner's approval for a security fix (the reason lands in
   `UPSTREAM`). If it says "tag moved upstream", stop: find out why upstream moved the tag,
   tell the owner, and only then re-run with `--retag "<reason>"`.
2. **Review the diff**, not only CI: upstream release notes and the `action.yml`
   changes; in `dist/`, search for new hosts, new environment variables read, new
   `child_process` or network calls. Write what you found in the PR.
3. Breaking input or output changes → list them in `CHANGELOG.md` and in the PR.
4. Never edit vendored files by hand; CI (`hack/verify-vendored.sh`) re-runs `vendor.sh`,
   re-checks the cooldown, and fails on any difference.
5. `make verify`; push; the vendored test workflow must be green.
