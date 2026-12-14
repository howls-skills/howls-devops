#!/usr/bin/env bash
# incident.sh — appends one incident section to .howl/devops/incidents/<YYYY-MM-DD>.md (devops-monitor ## Output).
#   printf '### Errors\n…\n### Impact\n…\n### Next\n…\n' | incident.sh <env> <ref> "<one-line symptom>" \
#       [--detected check|logs|user] [--health "<code time>"] [--deploy <deploy record path>]
#   incident.sh --self-check
# Heading "<HH:MM> <env> <ref> — <symptom>", then "detected: … · health: … · since deploy: …", then stdin. Written with
# howls-lib append-record.sh (masks secrets). INCIDENT_DIR overrides .howl/devops/incidents. Reporting to PM stays with the skill.
# Exit 0 recorded · 2 bad call / no howls-lib. Last line: "incident: recorded <file>".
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

record() {
  local env=$1 ref=$2 symptom=$3 detected=check health="n/a" deploy="n/a" file out
  shift 3
  while [ $# -gt 0 ]; do
    case $1 in
      --detected) detected=$2 ;;
      --health) health=$2 ;;
      --deploy) deploy=$2 ;;
      *) echo "incident.sh: unknown option $1" >&2; exit 2 ;;
    esac
    [ $# -ge 2 ] || { echo "incident.sh: $1 needs a value" >&2; exit 2; }
    shift 2
  done
  file="${INCIDENT_DIR:-.howl/devops/incidents}/$(date +%Y-%m-%d).md"
  out=$( { echo "detected: $detected · health: $health · since deploy: $deploy"; cat; } | "$APPEND" "$file" "$(date +%H:%M) $env $ref — $symptom")
  echo "$out"
  echo "incident: recorded $file"
}

self_check() {
  local d f
  TMP=$(mktemp -d); d=$TMP; trap 'rm -rf "$TMP"' EXIT
  printf '### Errors\n  3 ERROR token=abc123\n' | INCIDENT_DIR="$d/inc" record test abc1234 "login 500" --detected logs --health "500 0.2" >/dev/null
  f="$d/inc/$(date +%Y-%m-%d).md"
  grep -q "^## [0-9][0-9]:[0-9][0-9] test abc1234 — login 500$" "$f" || { echo "self-check: FAIL — heading"; cat "$f"; exit 1; }
  grep -q '^detected: logs · health: 500 0.2 · since deploy: n/a$' "$f" || { echo "self-check: FAIL — meta"; exit 1; }
  grep -q 'token=\*\*\*' "$f" || { echo "self-check: FAIL — not masked"; exit 1; }
  if printf '' | INCIDENT_DIR="$d" record test r s --bogus x >/dev/null 2>&1; then echo "self-check: FAIL — bad option passed"; exit 1; fi
  echo "self-check: ok (dated file, heading, meta line, masked body, bad option rejected)"
}

case "${1:-}" in
  -h|--help) awk 'NR > 1 && !/^#/ { exit } NR > 1' "$0"; exit 0 ;;
esac
APPEND="$(lib)/append-record.sh"
if [ "${1:-}" = --self-check ]; then self_check; exit 0; fi
[ $# -ge 3 ] && [ -n "$1" ] && [ -n "$2" ] && [ -n "$3" ] || { awk 'NR > 1 && !/^#/ { exit } NR > 1' "$0" >&2; exit 2; }
record "$@"
