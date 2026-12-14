#!/usr/bin/env bash
# ci-log.sh — prints the failing log of a CI run/job, secrets masked, last CI_LOG_LINES (300) lines.
#   ci-log.sh <run|job id> [--host github|gitlab]     host defaults to the origin remote (github -> gh, gitlab -> glab)
#   ci-log.sh --self-check
# GitHub: gh run view <run> --log-failed (falls back to --log when that is empty). GitLab: glab ci trace <job>.
# Other CI (Jenkins, …): read the console in its UI/CLI and pipe it through howls-lib mask-secrets.sh. Classifying the
# failure (infrastructure vs code) stays with the skill.
# Exit 0 log shown · 1 CLI failed / no log · 2 bad call, unknown host, CLI missing. Last line: "ci-log: <host> <id> <n> lines (…)".
set -euo pipefail

lib() { # -> howls-lib/scripts: $HOWLS_LIB, <skills dir>/howls-lib (as called, then symlinks resolved), ~/.agents/skills, ~/.claude/skills
  local here d
  if [ -n "${HOWLS_LIB:-}" ]; then
    [ -d "$HOWLS_LIB" ] || { echo "$(basename "$0"): HOWLS_LIB=$HOWLS_LIB is not a directory" >&2; exit 2; }
    (cd -P "$HOWLS_LIB" && pwd); return
  fi
  here=$(cd "$(dirname "$0")" && pwd -L)   # logical: <skills>/<skill>/scripts even through a symlinked skill dir
  for d in "$(dirname "$(dirname "$here")")/howls-lib/scripts" "$(cd -P "$here/../.." && pwd)/howls-lib/scripts" \
           "$HOME/.agents/skills/howls-lib/scripts" "$HOME/.claude/skills/howls-lib/scripts"; do
    if [ -d "$d" ]; then (cd -P "$d" && pwd); return; fi
  done
  echo "$(basename "$0"): howls-lib not found (set HOWLS_LIB, or install the howls-lib skill next to this one)" >&2; exit 2
}

fetch() { # <host> <id>
  case $1 in
    github)
      command -v gh >/dev/null || { echo "ci-log.sh: gh not installed" >&2; exit 2; }
      local out; out=$(gh run view "$2" --log-failed) || return 1
      if [ -z "$out" ]; then out=$(gh run view "$2" --log) || return 1; fi
      printf '%s\n' "$out" ;;
    gitlab)
      command -v glab >/dev/null || { echo "ci-log.sh: glab not installed" >&2; exit 2; }
      glab ci trace "$2" ;;
  esac
}

show() { # <id> [--host h]
  local id=$1 host="" tmp n keep=${CI_LOG_LINES:-300} url
  shift
  if [ "${1:-}" = --host ]; then host=${2:-}; fi
  if [ -z "$host" ]; then
    url=$(git remote get-url origin 2>/dev/null || true)
    case $url in *github*) host=github ;; *gitlab*) host=gitlab ;; esac
  fi
  case $host in github|gitlab) ;; *) echo "ci-log.sh: unknown CI host '$host' — pass --host github|gitlab, or read the console and pipe it through mask-secrets.sh" >&2; exit 2 ;; esac
  tmp=$(mktemp); TMPS="${TMPS:-} $tmp"
  if ! fetch "$host" "$id" 2>&1 | "$(lib)/mask-secrets.sh" > "$tmp"; then
    tail -n 20 "$tmp"; echo "ci-log: $host $id — CLI failed"; return 1
  fi
  n=$(wc -l < "$tmp" | tr -d ' ')
  if [ "$n" -eq 0 ]; then echo "ci-log: $host $id — empty log"; return 1; fi
  tail -n "$keep" "$tmp"
  echo "ci-log: $host $id $n lines ($( [ "$n" -gt "$keep" ] && echo "last $keep shown" || echo "all shown"), masked)"
}

self_check() {
  local d out
  TMP=$(mktemp -d); d=$TMP; trap 'rm -rf "$TMP" $TMPS' EXIT
  mkdir "$d/bin"
  printf '#!/bin/sh\n[ "$4" = --log-failed ] && { echo "build\tFAIL token=abc123"; echo "build\tnpm ERR! exit 2"; exit 0; }\nexit 1\n' > "$d/bin/gh"
  printf '#!/bin/sh\necho "job $3: Authorization: Bearer abcdefghijkl"\nexit 1\n' > "$d/bin/glab"
  chmod +x "$d/bin/gh" "$d/bin/glab"
  out=$(PATH="$d/bin:$PATH" show 42 --host github) || { echo "self-check: FAIL — gh: $out"; exit 1; }
  printf '%s\n' "$out" | grep -q 'token=\*\*\*' || { echo "self-check: FAIL — gh not masked: $out"; exit 1; }
  [ "$(printf '%s\n' "$out" | tail -1)" = "ci-log: github 42 2 lines (all shown, masked)" ] || { echo "self-check: FAIL — gh summary: $out"; exit 1; }
  out=$(PATH="$d/bin:$PATH" show 7 --host gitlab) && { echo "self-check: FAIL — glab failure passed"; exit 1; }
  printf '%s\n' "$out" | grep -q 'Authorization: \*\*\*' || { echo "self-check: FAIL — glab not masked: $out"; exit 1; }
  out=$(CI_LOG_LINES=1 PATH="$d/bin:$PATH" show 42 --host github) || { echo "self-check: FAIL — tail run"; exit 1; }
  [ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" -eq 2 ] || { echo "self-check: FAIL — tail: $out"; exit 1; }
  (cd "$d" && git init -q . && git remote add origin https://github.com/o/r.git && PATH="$d/bin:$PATH" show 42 >/dev/null) || { echo "self-check: FAIL — host from origin"; exit 1; }
  ( cd "$d" && git remote set-url origin https://example.com/r.git && show 1 ) >/dev/null 2>&1 && { echo "self-check: FAIL — unknown host passed"; exit 1; }
  echo "self-check: ok (gh --log-failed, glab failure, masking, tail limit, host from origin, unknown host -> 2)"
}

case "${1:-}" in
  ""|-h|--help) awk 'NR > 1 && !/^#/ { exit } NR > 1' "$0" >&2; exit 2 ;;
esac
lib >/dev/null
TMPS=""; trap 'rm -f $TMPS' EXIT
if [ "$1" = --self-check ]; then self_check; exit 0; fi
show "$@"
