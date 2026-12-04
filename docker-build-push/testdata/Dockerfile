# Test fixture for docker-build-push. busybox:1.37.0, index digest.
FROM docker.io/library/busybox@sha256:a7dbc319b1438115a207e11930dc4bb3e643dcb3ec0bdd694bb36cd8fad289ec AS base
ARG GREETING
# RUN executes under QEMU for foreign platforms, so a multi-arch build proves setup-qemu works.
RUN printf '%s' "$GREETING" > /greeting && uname -m > /arch
RUN --mount=type=secret,id=token,required=true sha256sum /run/secrets/token | cut -d' ' -f1 > /token.sha256
COPY --from=extra hello.txt /hello.txt

FROM base AS final
RUN echo final > /stage
