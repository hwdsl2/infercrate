#
# Copyright (C) 2026 Lin Song <linsongui@gmail.com>
#
# This work is licensed under the MIT License
# See: https://opensource.org/licenses/MIT

FROM debian:trixie-slim

WORKDIR /opt/src

RUN set -x \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
         ca-certificates curl \
    && ARCH=$(uname -m) \
    && if [ "$ARCH" = "x86_64" ]; then ARCH_LABEL="amd64"; \
       elif [ "$ARCH" = "aarch64" ]; then ARCH_LABEL="arm64"; \
       else echo "Unsupported architecture: $ARCH" >&2; exit 1; fi \
    && latest_release_tag() { \
         releases="https://github.com/$1/releases"; \
         if ! redirect=$(curl -q -fsSI --proto '=https' \
               --connect-timeout 10 --max-time 30 --retry 3 --retry-max-time 60 \
               --output /dev/null --write-out '%{redirect_url}' "$releases/latest"); then \
           printf 'Failed to resolve latest release for %s\n' "$1" >&2; return 1; \
         fi; \
         tag=${redirect#"$releases/tag/"}; \
         case "$tag" in *[!v0123456789.]*) tag= ;; esac; \
         if ! printf '%s\n' "$tag" | grep -Eq '^v[0-9]+([.][0-9]+){2}$'; then \
           printf 'Invalid latest release redirect for %s\n' "$1" >&2; return 1; \
         fi; \
         printf '%s\n' "$tag"; \
       } \
    && OLLAMA_VER=$(latest_release_tag ollama/ollama) \
    && curl -q -fsSL --proto '=https' --proto-redir '=https' \
         "https://github.com/ollama/ollama/releases/download/${OLLAMA_VER}/ollama-linux-${ARCH_LABEL}.tar.zst" \
         -o /tmp/ollama.tar.zst \
    && apt-get install -y --no-install-recommends zstd \
    && mkdir -p /usr/local/lib/ollama \
    && tar -I zstd -xf /tmp/ollama.tar.zst -C /usr/local bin lib \
    && chmod 755 /usr/local/bin/ollama \
    && rm -f /tmp/ollama.tar.zst \
    && find /usr/local/lib/ollama -mindepth 1 -maxdepth 1 -type d \
         ! -name 'cpu*' -exec rm -rf {} + \
    && CADDY_TAG=$(latest_release_tag caddyserver/caddy) \
    && CADDY_VER=${CADDY_TAG#v} \
    && curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 15 --max-time 120 \
         "https://github.com/caddyserver/caddy/releases/download/${CADDY_TAG}/caddy_${CADDY_VER}_linux_${ARCH_LABEL}.tar.gz" \
         -o /tmp/caddy.tar.gz \
    && curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 15 --max-time 60 \
         "https://github.com/caddyserver/caddy/releases/download/${CADDY_TAG}/caddy_${CADDY_VER}_checksums.txt" \
         -o /tmp/caddy-checksums.txt \
    && CADDY_SHA512=$(awk -v archive="caddy_${CADDY_VER}_linux_${ARCH_LABEL}.tar.gz" \
         '$2 == archive { hash = $1; count++ } END { if (count != 1 || length(hash) != 128 || hash !~ /^[0-9a-f]+$/) exit 1; print hash }' /tmp/caddy-checksums.txt) \
    && printf '%s  %s\n' "$CADDY_SHA512" /tmp/caddy.tar.gz | sha512sum -c - \
    && tar -xzf /tmp/caddy.tar.gz -C /usr/local/bin caddy \
    && chmod 755 /usr/local/bin/caddy \
    && rm -f /tmp/caddy.tar.gz /tmp/caddy-checksums.txt \
    && apt-get purge -y zstd \
    && apt-get autoremove -y \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /var/lib/ollama

COPY ./run.sh /opt/src/run.sh
COPY ./manage.sh /opt/src/manage.sh
COPY ./LICENSE.md /opt/src/LICENSE.md
RUN chmod 755 /opt/src/run.sh /opt/src/manage.sh \
    && ln -s /opt/src/manage.sh /usr/local/bin/ollama_manage

EXPOSE 11434/tcp
VOLUME ["/var/lib/ollama"]
CMD ["/opt/src/run.sh"]

ARG BUILD_DATE
ARG VERSION
ARG VCS_REF
ENV IMAGE_VER=$BUILD_DATE
ENV IMAGE_FLAVOR=$VERSION

LABEL maintainer="Lin Song <linsongui@gmail.com>" \
    org.opencontainers.image.created="$BUILD_DATE" \
    org.opencontainers.image.version="$VERSION" \
    org.opencontainers.image.revision="$VCS_REF" \
    org.opencontainers.image.authors="Lin Song <linsongui@gmail.com>" \
    org.opencontainers.image.title="InferCrate" \
    org.opencontainers.image.description="InferCrate: self-hosted local LLM server powered by Ollama, with native Ollama APIs, an OpenAI-compatible /v1 API subset, and secure-by-default API-key authentication." \
    org.opencontainers.image.url="https://github.com/hwdsl2/infercrate" \
    org.opencontainers.image.source="https://github.com/hwdsl2/infercrate" \
    org.opencontainers.image.documentation="https://github.com/hwdsl2/infercrate"
