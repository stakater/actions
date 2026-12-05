# References — the prior art each decision follows

Each ADR names what it copies. A decision with no reference names the gap as a risk.

| § | Reference | Used by |
|---|---|---|
| 1 | GitHub Docs, "Security hardening for GitHub Actions": pin actions to a full-length commit SHA; treat third-party actions as untrusted code; never interpolate untrusted input into scripts | ADR-002, invariants 1 and 5 |
| 2 | `github/actions-sync`: GitHub's own tool for mirroring public actions into an organisation that cannot reach github.com (GHES), i.e. running actions from a repository you control | ADR-002, ADR-003 (vendoring) |
| 3 | tj-actions/changed-files compromise, CVE-2025-30066 (March 2025): a moved tag ran attacker code in every workflow using it | ADR-002 (the threat) |
| 4 | OpenSSF Scorecard, "Pinned-Dependencies" and "Token-Permissions" checks | ADR-002 |
| 5 | zizmor (static analysis of GitHub Actions): template injection, persisted credentials, cache poisoning, unpinned uses | ADR-007, `make verify` |
| 6 | Renovate `minimumReleaseAge`; the general "cooldown" practice for dependency updates (wait before adopting a new release so a compromised one is found first) | ADR-004 |
| 7 | Upstream checksum and signature publication: GitHub release `checksums.txt` files, sigstore/cosign keyless signatures (`*.sigstore.json`) | ADR-004 |
| 8 | Go downloads: `https://go.dev/dl/?mode=json`, `dl.google.com/go/*.sha256` | ADR-004 (setup-go trust model) |
| 9 | Adnan Khan, "The Monsters in Your Build Cache: GitHub Actions Cache Poisoning" (2024); neciudan.dev guide to Actions cache poisoning | ADR-005 |
| 10 | Stakater `hardened-images` (and internal repositories that use the same method): the method, ADR-001 format, verify hook, planning template | `docs/method.md`, ADR-001, ADR-007 |
| 11 | Michael Nygard, "Documenting Architecture Decisions" (2011) | ADR-001 |
| 12 | Semantic Versioning 2.0.0; Keep a Changelog 1.1.0 | ADR-006 |

⚠️ §2: we follow the idea (run actions from a repository you control); we do not use
`actions-sync` itself, because we review and rewrite rather than mirror everything.
