#!/usr/bin/env bash
# Compare every file upstream ships against this fork.
#
#   scripts/upstream-sync.sh <upstream-checkout> [--diff]
#
# Every upstream file must either match, be listed in scripts/upstream-allow.txt,
# or be a local-only path listed there:
#   MOD  <path>   exists on both sides, intentionally different
#   DEL  <path>   upstream file/directory intentionally absent here (trailing / = prefix)
#   FORK <path>   local-only file/directory, no upstream counterpart (trailing / = prefix)
#
# Anything else fails the run. The allowlist is the machine-readable half of
# docs/upstream-sync.md: every entry must have a ledger row explaining it.
#
# The upstream checkout may be a worktree. A worktree stores .git as a file, so
# both './.git' and './.git/*' are excluded from the upstream walk.
set -uo pipefail

usage() {
  echo "usage: $0 <upstream-checkout> [--diff]" >&2
  exit 2
}

upstream=${1:-}
[ -n "$upstream" ] && [ -e "$upstream/AGENTS.md" ] || usage
show_diff=${2:-}

repo=$(cd "$(dirname "$0")/.." && pwd)
pin_file="$repo/scripts/upstream-pin.txt"
allow_file="$repo/scripts/upstream-allow.txt"

[ -f "$allow_file" ] || { echo "missing allowlist: $allow_file" >&2; exit 2; }

mod_entries=()
del_entries=()
fork_entries=()
while read -r kind path; do
  [ -n "${kind:-}" ] || continue
  case "$kind" in
  MOD) mod_entries+=("$path") ;;
  DEL) del_entries+=("$path") ;;
  FORK) fork_entries+=("$path") ;;
  *)
    echo "bad allowlist entry: $kind $path" >&2
    exit 2
    ;;
  esac
done < <(sed -e 's/#.*//' "$allow_file" | awk 'NF == 2')

matches() {
  local file=$1
  shift
  local entry
  for entry in "$@"; do
    if [[ "$entry" == */ ]]; then
      [[ "$file" == "$entry"* ]] && return 0
    else
      [[ "$file" == "$entry" ]] && return 0
    fi
  done
  return 1
}

# Bash 3.2 rejects "${empty[@]}" under set -u; the guarded expansion keeps the
# script usable with the system bash on macOS.
is_mod() { matches "$1" ${mod_entries[@]+"${mod_entries[@]}"}; }
is_del() { matches "$1" ${del_entries[@]+"${del_entries[@]}"}; }
is_fork() { matches "$1" ${fork_entries[@]+"${fork_entries[@]}"}; }

exists() { [ -e "$1" ] || [ -L "$1" ]; }

# Symlinks are compared by target, not by the content they resolve to.
same_file() {
  local up=$1 ours=$2
  if [ -L "$up" ]; then
    [ -L "$ours" ] && [ "$(readlink "$up")" = "$(readlink "$ours")" ]
  elif [ -L "$ours" ]; then
    return 1
  else
    cmp -s "$up" "$ours"
  fi
}

status=0
mods=0
deleted=0
forks=0
missing=0
extras=0
stale=0

compare() {
  local rel=$1 up=$2 ours=$3
  if ! exists "$ours"; then
    if is_del "$rel"; then
      deleted=$((deleted + 1))
    else
      printf 'MISSING  %s\n' "$rel"
      missing=$((missing + 1))
      status=1
    fi
    return
  fi
  same_file "$up" "$ours" && return

  local n
  n=$(diff -u "$up" "$ours" 2>/dev/null | grep -c '^[+-][^+-]' || true)
  [ "$n" -eq 0 ] && n='binary'
  if is_mod "$rel"; then
    printf 'MOD      %-56s %s\n' "$rel" "$n"
    mods=$((mods + 1))
  else
    printf 'UNREGISTERED MOD %-49s %s\n' "$rel" "$n"
    status=1
  fi
  if [ "$show_diff" = "--diff" ]; then
    diff -u "$up" "$ours" || true
    echo
  fi
}

echo "upstream: $(git -C "$upstream" rev-parse --short=7 HEAD 2>/dev/null || echo '?')"
if [ -f "$pin_file" ]; then
  pin=$(tr -d '[:space:]' < "$pin_file")
  head=$(git -C "$upstream" rev-parse --short=7 HEAD 2>/dev/null || echo '?')
  if [ "$head" != "$pin" ]; then
    echo "PIN MISMATCH: checkout is $head, ledger pins $pin"
    status=1
  fi
fi
echo

while IFS= read -r rel; do
  compare "$rel" "$upstream/$rel" "$repo/$rel"
done < <(cd "$upstream" && find . ! -type d ! -path './.git' ! -path './.git/*' | sed 's|^\./||' | sort)

# Local-only files must be registered too. Runtime state, build output, editor
# state, personal dotfile links and the upstream worktree are not project files.
while IFS= read -r rel; do
  if ! exists "$upstream/$rel"; then
    if is_fork "$rel"; then forks=$((forks + 1)); continue; fi
    printf 'UNREGISTERED EXTRA %s\n' "$rel"
    extras=$((extras + 1))
    status=1
  fi
done < <(cd "$repo" && find . ! -type d \
  ! -path './.git' ! -path './.git/*' \
  ! -path './node_modules/*' ! -path './dist/*' \
  ! -path './data/*' ! -path './keys/*' ! -path './log/*' ! -path './coverage/*' \
  ! -path './.worktrees/*' ! -path './.claude/*' \
  ! -path './config.yaml' ! -path './prompts/IDENTITY.md' ! -path './contacts.json' \
  ! -name '.DS_Store' ! -name '.eslintcache' ! -name '*.db' ! -name '*.db-*' \
  ! -name '.env' \
  | sed 's|^\./||' | sort)

# Stale entries hide real drift: a MOD that no longer differs, a DEL that
# upstream still ships, a FORK entry with no local path.
for entry in ${mod_entries[@]+"${mod_entries[@]}"}; do
  if ! exists "$repo/$entry"; then
    echo "STALE MOD $entry (not present locally)"; stale=$((stale + 1)); status=1
  elif ! exists "$upstream/$entry"; then
    echo "STALE MOD $entry (no upstream counterpart; use FORK)"; stale=$((stale + 1)); status=1
  elif same_file "$upstream/$entry" "$repo/$entry"; then
    echo "STALE MOD $entry (already matches upstream)"; stale=$((stale + 1)); status=1
  fi
done
for entry in ${del_entries[@]+"${del_entries[@]}"}; do
  if ! exists "$upstream/$entry"; then
    echo "STALE DEL $entry (not present upstream)"; stale=$((stale + 1)); status=1
  fi
done
for entry in ${fork_entries[@]+"${fork_entries[@]}"}; do
  if ! exists "$repo/$entry"; then
    echo "STALE FORK $entry (not present locally)"; stale=$((stale + 1)); status=1
  fi
done

echo
printf 'summary: %s mods, %s deleted, %s forks, %s unregistered missing, %s unregistered extra, %s stale\n' \
  "$mods" "$deleted" "$forks" "$missing" "$extras" "$stale"
if [ "$status" -ne 0 ]; then
  echo "unregistered or stale differences found — update scripts/upstream-allow.txt and docs/upstream-sync.md" >&2
fi
exit "$status"
