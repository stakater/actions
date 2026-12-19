FROM ghcr.io/stakater/ubi/base:9.4@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa AS base
USER 0:0
FROM base
RUN echo inherits root
