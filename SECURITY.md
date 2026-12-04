# Security policy

## Reporting a vulnerability

Do not open a public issue. Report privately through
[GitHub private vulnerability reporting](https://github.com/stakater/actions/security/advisories/new)
or email **hello@stakater.com** (subject "SECURITY: stakater/actions"), with the affected action, version (tag or SHA) and a reproduction.
We acknowledge within 3 working days and keep you informed until a fix is released.

## Policy

- Only the latest release is supported; fixes ship as a new `vX.Y.Z` release and an advisory.
- These actions run in our CI with access to tokens and secrets, so the repo enforces the rules in
  the [README](README.md#security-rules): no third-party `uses:`, no expression interpolation in
  `run:`, every tool pinned by version and sha256, images by digest, least-privilege permissions.
- A compromised or malicious upstream release (tool or vendored action) is treated as a
  vulnerability in this repo: report it the same way.
