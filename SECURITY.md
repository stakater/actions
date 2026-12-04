# Security policy

## Reporting a vulnerability

Do not open a public issue. Report privately by email to **hello@stakater.com** (subject "SECURITY: stakater/actions"), with the affected action, version (tag or SHA) and a reproduction.
Once GitHub private vulnerability reporting is turned on for this repository (a pending owner step),
it will be the preferred channel.
We acknowledge within 3 working days and keep you informed until a fix is released.

## Policy

- Only the latest release is supported; fixes ship as a new `vX.Y.Z` release and an advisory.
- These actions run in our CI with access to tokens and secrets, so the repo enforces the rules in
  the [README](README.md#security-rules), which says which check enforces each rule and which are
  left to review.
- A compromised or malicious upstream release (tool or vendored action) is treated as a
  vulnerability in this repo: report it the same way.
