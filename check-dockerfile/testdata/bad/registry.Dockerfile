# Pinned, but from a registry that is not approved (ghcr.io/stakater/ubi is approved, ghcr.io/stakater/other is not).
FROM ghcr.io/stakater/other/app:1.0@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
FROM quay.io/example/app:1.0@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
USER 1001
