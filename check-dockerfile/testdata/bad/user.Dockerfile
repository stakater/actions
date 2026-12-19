# No USER in the final stage: the earlier stage's USER does not reach a stage with another base.
FROM ghcr.io/stakater/ubi/base:9.4@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa AS builder
USER 1001
FROM ghcr.io/stakater/ubi/base:9.4@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
COPY --from=builder /x /x
