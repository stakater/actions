# An ARG without a default in the file cannot be checked: unpinned.
ARG APP_VERSION
ARG REGISTRY
FROM ghcr.io/stakater/ubi/app:${APP_VERSION}
FROM $REGISTRY/ubi/base:9.4@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
USER 1001
