#!/usr/bin/env bash
# Dispatch agent runtime commands (shell/write/read) via SSH to the remote runtime container; override the target with CAHCIUA_VM.
# Usage: vm.sh shell <command> | vm.sh write <path> | vm.sh read <path>
# write reads file content from stdin; read writes it to stdout.
set -euo pipefail

# VM target lives in exactly one place; override with CAHCIUA_VM="user@host".
VM="${CAHCIUA_VM:-root@cahciua-runtime}"
KEY="${CAHCIUA_SSH_KEY:-$HOME/.ssh/cahciua-runtime/id_ed25519}"

SSH_OPTS=(
  -i "$KEY"
  -o BatchMode=yes
  -o StrictHostKeyChecking=no
  -o UserKnownHostsFile=/dev/null
  -o LogLevel=ERROR
  -o ConnectTimeout=10
)

usage() {
  echo "usage: $0 {shell <command>|write <path>|read <path>}" >&2
  exit 2
}

# Single-quote a string for the remote shell (POSIX-safe, handles spaces).
shquote() {
  printf "'%s'" "${1//\'/\'\\\'\'}"
}

[ $# -ge 2 ] || usage

mode="$1"
shift

case "$mode" in
  shell)
    exec ssh "${SSH_OPTS[@]}" "$VM" "$1"
    ;;
  write)
    exec ssh "${SSH_OPTS[@]}" "$VM" "cat > $(shquote "$1")"
    ;;
  read)
    exec ssh "${SSH_OPTS[@]}" "$VM" "cat -- $(shquote "$1")"
    ;;
  *)
    usage
    ;;
esac
