# syntax=docker/dockerfile:1
# Every rule satisfied: ARG default pinned by digest, --platform flag, scratch, a FROM
# naming an earlier stage, a heredoc RUN, a download that is not piped into a shell,
# and a non-root USER in the final stage (inherited through the stage chain).
ARG BASE=ghcr.io/stakater/ubi/base:9.4@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
ARG TOOLS_VERSION=1.2.3

FROM --platform=$BUILDPLATFORM ${BASE} AS builder
# a comment inside a continuation is dropped, as Docker does
RUN curl -fsSL "https://example.com/tools-${TOOLS_VERSION}.tgz" \
    # fetched and unpacked, never executed
    | tar -xz -C /opt
RUN <<EOT
set -e
echo "built"
EOT
USER 1001:0

FROM scratch AS empty
COPY --from=builder /opt /opt

FROM registry.redhat.io/ubi9/ubi-minimal:9.4@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa AS runtime
USER 65532

FROM builder
LABEL org.opencontainers.image.title=fixture
