---
name: revendor
description: Update a vendored action (checkout, upload-artifact, download-artifact, github-script) in stakater/actions to a new upstream release. Use when upstream releases, when a vendored action has a security advisory, or when asked to update one of them.
---

# Re-vendor an upstream action

Read `CLAUDE.md` first if you have not. Routine work: no story, unless the update is a
new major that changes inputs callers use (then it needs one and a major release, ADR-006).

1. `hack/vendor.sh <owner/repo> <new tag> <dir>` (refuses tags younger than 7 days;
   `--allow-young` only with the owner's approval for a security fix).
2. **Review the diff**, not only CI: upstream release notes and the `action.yml`
   changes; in `dist/`, search for new hosts, new environment variables read, new
   `child_process` or network calls. Write what you found in the PR.
3. Breaking input or output changes → list them in `CHANGELOG.md` and in the PR.
4. Never edit vendored files by hand; CI re-runs `vendor.sh` and fails on any difference.
5. `make verify`; push; the vendored test workflow must be green.
