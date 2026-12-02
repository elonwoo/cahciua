# syntax=docker/dockerfile:1

FROM node:22-bookworm-slim AS node-source

FROM debian:bookworm-slim

# The service timezone is a product constant, not deployment configuration.
# SSH sessions do not inherit the container environment, so /etc/localtime is
# what makes `date` agree with the timestamps the model sees.
ENV TZ=Asia/Shanghai

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      openssh-server git curl ca-certificates jq ripgrep \
 && rm -rf /var/lib/apt/lists/* \
 && ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime \
 && printf 'Asia/Shanghai\n' > /etc/timezone \
 && mkdir -p /run/sshd \
 && ( grep -qE '^#?PasswordAuthentication' /etc/ssh/sshd_config || echo 'PasswordAuthentication no' >> /etc/ssh/sshd_config ) \
 && sed -i -E 's/^#?PasswordAuthentication.*/PasswordAuthentication no/' /etc/ssh/sshd_config \
 && ( grep -qE '^#?PermitRootLogin' /etc/ssh/sshd_config || echo 'PermitRootLogin prohibit-password' >> /etc/ssh/sshd_config ) \
 && sed -i -E 's/^#?PermitRootLogin.*/PermitRootLogin prohibit-password/' /etc/ssh/sshd_config \
 && ( grep -qE '^#?KbdInteractiveAuthentication' /etc/ssh/sshd_config || echo 'KbdInteractiveAuthentication no' >> /etc/ssh/sshd_config ) \
 && sed -i -E 's/^#?KbdInteractiveAuthentication.*/KbdInteractiveAuthentication no/' /etc/ssh/sshd_config

COPY --from=node-source /usr/local/bin/node /usr/local/bin/node

EXPOSE 22

# The public key is bind-mounted at /authorized_keys.pub by compose.yaml; the
# root home directory is resolved at start-up so the image never hardcodes it.
CMD ["sh", "-c", "HOME_DIR=\"$(getent passwd root | cut -d: -f6)\"; mkdir -p \"$HOME_DIR/.ssh\" && chown root:root \"$HOME_DIR\" && cp /authorized_keys.pub \"$HOME_DIR/.ssh/authorized_keys\" && chown -R root:root \"$HOME_DIR/.ssh\" && chmod 700 \"$HOME_DIR/.ssh\" && chmod 600 \"$HOME_DIR/.ssh/authorized_keys\" && exec /usr/sbin/sshd -D -e"]
