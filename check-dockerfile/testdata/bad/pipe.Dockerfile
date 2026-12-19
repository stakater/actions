FROM ghcr.io/stakater/ubi/base:9.4@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
RUN curl -sSL https://get.example.com/install.sh | sh
RUN wget -qO- https://example.com/setup \
    | bash -s -- --yes
RUN curl -fsSL https://example.com/x | sudo -E sh
RUN ["sh", "-c", "wget -O- https://example.com/y | sh"]
RUN <<EOT
curl https://example.com/z | zsh
EOT
RUN echo ok | sh -c 'cat'
USER 1001
