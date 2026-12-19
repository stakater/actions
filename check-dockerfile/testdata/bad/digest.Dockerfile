# Docker Hub implicit names: not pinned, and not under an approved registry.
FROM debian:bookworm-slim AS base
FROM curlimages/curl:8.23.0
USER 1001
