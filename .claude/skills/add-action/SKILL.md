---
name: add-action
description: Add a new action to stakater/actions when a Stakater workflow needs one we do not have (it uses a third-party action, or curls a tool unverified). Use when asked to replace a third-party action, add an installer for a tool, or vendor an upstream action.
---

# Add an action

Read `CLAUDE.md` first if you have not. Adding an action is a story: it needs a 👍
Approved entry in `docs/roadmap.md` and a planning doc from `docs/planning/TEMPLATE.md`
before code.

1. **Read the callers first.** Find every use of the third-party action in Stakater
   repositories (stakater/.github, the product repos). List the inputs and outputs
   they actually use. Support those and nothing else; the README lists the rest as not
   supported.
2. **Pick the kind (ADR-003), in this order:** own replacement in bash → installer →
   vendored. Vendor only if it needs GitHub's runtime API or is large to rewrite.
3. **Write the test first:** `.github/workflows/test-<name>.yaml`, `permissions: {}`,
   triggered on `pull_request` for `<name>/**` and itself plus `workflow_dispatch`,
   checking out with the plain-git bootstrap (copy it from an existing test). Include
   negative cases that must fail for a stated reason. No real external service: use a
   local listener, local registry, local git remote, or a fake `gh`/`curl` on `PATH`.
4. **Write the action:**
   - Installer: `version` input with a Renovate marker comment above its default; a
     sha256 table per version for linux/amd64 and linux/arm64 from the upstream's
     published checksums (cross-checked, `hack/update-checksum.sh`); verify the
     upstream signature if it publishes one; default at least 7 days old; unknown
     version fails with "add its checksum".
   - Own replacement: inputs through `env:`, `set -euo pipefail`, secrets masked and
     never on a command line, lists split into arrays (no word splitting).
   - Vendored: only `hack/vendor.sh <owner/repo> <tag> <name>`; never edit the result.
   - Images by digest. No cache of any kind (ADR-005).
5. `<name>/README.md`: what it does, inputs, outputs, the action it replaces, not
   supported, trust model.
6. Add a row to the README "Actions" index and a line under `Unreleased` in
   `CHANGELOG.md`.
7. `make verify` green; push; read the test logs to confirm each negative case failed
   for its reason; open the PR citing the story.
