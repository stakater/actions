# ADR-005: No action caches

- **Status:** Proposed
- **Date:** 2026-12-04
- **References:** Actions cache-poisoning research (§9); Reloader's hardening (SA-9915, PR #1149).

## Context
The Actions cache is shared across workflows of one repository. A pull-request job (or
injected code) that can write a cache entry under a key a release job later restores
can plant code in the release. Several upstream actions cache by default
(`actions/setup-go`), and BuildKit's inline cache does the same for images.

## Decision
- No action in this repo offers a cache input, reads or writes the Actions cache, or
  passes `cache-from`/`cache-to` to BuildKit.
- `setup-go` is our own implementation for this reason (and ADR-004), not a vendored
  `actions/setup-go`.

## Consequences
- \+ One class of supply-chain attack is closed for every caller.
- − Slower builds. A repository that needs caching must make the case in a new ADR
  with separately scoped restore and save keys that pull requests cannot write.
