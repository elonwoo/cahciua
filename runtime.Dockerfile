# syntax=docker/dockerfile:1

FROM node:22-bookworm-slim AS node-source

FROM debian:bookworm-slim

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      openssh-server git curl ca-certificates jq ripgrep sudo \
 && rm -rf /var/lib/apt/lists/* \
 && mkdir -p /run/sshd \
 && useradd -m -s /bin/bash dev \
 && ( grep -qE '^#?PasswordAuthentication' /etc/ssh/sshd_config || echo 'PasswordAuthentication no' >> /etc/ssh/sshd_config ) \
 && sed -i -E 's/^#?PasswordAuthentication.*/PasswordAuthentication no/' /etc/ssh/sshd_config

COPY --from=node-source /usr/local/bin/node /usr/local/bin/node

EXPOSE 22

# The public key is bind-mounted at /authorized_keys.pub by compose.yaml; the
# dev home directory is resolved at start-up so the image never hardcodes it.
CMD ["sh", "-c", "HOME_DIR=\"$(getent passwd dev | cut -d: -f6)\"; mkdir -p \"$HOME_DIR/.ssh\" && cp /authorized_keys.pub \"$HOME_DIR/.ssh/authorized_keys\" && chown -R dev:dev \"$HOME_DIR/.ssh\" && chmod 700 \"$HOME_DIR/.ssh\" && chmod 600 \"$HOME_DIR/.ssh/authorized_keys\" && exec /usr/sbin/sshd -D -e"]
