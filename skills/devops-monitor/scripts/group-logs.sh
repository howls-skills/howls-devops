#!/usr/bin/env bash
# group-logs.sh — keeps the error/warning lines of a log, masks secrets, groups identical lines with a count, top 20.
#   <docker compose logs | kubectl logs | journalctl | …> | group-logs.sh      or   group-logs.sh <file>...
#   GROUP_TOP (20) changes how many groups are shown
# Match (any case): error|warn|fatal|panic|exception|critical|traceback|failed|failure. ISO-8601 and syslog timestamps
# are dropped so repeats group. Masking: howls-lib mask-secrets.sh. Picking the log source and "since" is the skill's call.
# Exit 0 (also when nothing matched) · 2 bad call / no howls-lib. Last line: "logs: <n> error/warn lines, <g> groups (top <k> shown)".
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

group() { # files or stdin -> grouped report
  local tmp n g top=${GROUP_TOP:-20}
  tmp=$(mktemp); TMPS="${TMPS:-} $tmp"
  cat "$@" | { grep -iE 'error|warn|fatal|panic|exception|critical|traceback|failed|failure' || true; } \
    | "$MASK" \
    | LC_ALL=C sed -E -e 's/[0-9]{4}-[0-9]{2}-[0-9]{2}[T ][0-9]{2}:[0-9]{2}:[0-9]{2}([.,][0-9]+)?(Z|[+-][0-9]{2}:?[0-9]{2})?[[:space:]]*//g' \
                      -e 's/^[A-Z][a-z]{2} [ 0-9][0-9] [0-9]{2}:[0-9]{2}:[0-9]{2} //' -e 's/\[\][[:space:]]*//g' > "$tmp"
  n=$(wc -l < "$tmp" | tr -d ' ')
  g=$(sort -u "$tmp" | wc -l | tr -d ' ')
  sort "$tmp" | uniq -c | sort -rn | head -n "$top"
  echo "logs: $n error/warn lines, $g groups (top $(( g < top ? g : top )) shown)"
}

self_check() {
  local out
  out=$(printf '%s\n' \
    '2026-01-02T10:00:01.123Z ERROR db timeout password=hunter2' \
    '2026-01-02T10:00:05.999Z ERROR db timeout password=hunter2' \
    'Jan  2 10:00:07 host app: warn slow request' \
    'INFO started' \
    '[2026-01-02 10:00:09] Exception: boom for a@b.com' | group)
  printf '%s\n' "$out" | grep -q '^ *2 ERROR db timeout password=\*\*\*$' || { echo "self-check: FAIL — grouping/masking: $out"; exit 1; }
  printf '%s\n' "$out" | grep -q '^ *1 host app: warn slow request$' || { echo "self-check: FAIL — syslog stamp: $out"; exit 1; }
  printf '%s\n' "$out" | grep -q '^ *1 Exception: boom for \*\*\*@b.com$' || { echo "self-check: FAIL — bracket stamp/email: $out"; exit 1; }
  printf '%s\n' "$out" | grep -q 'INFO' && { echo "self-check: FAIL — info kept"; exit 1; }
  [ "$(printf '%s\n' "$out" | tail -1)" = "logs: 4 error/warn lines, 3 groups (top 3 shown)" ] || { echo "self-check: FAIL — summary: $out"; exit 1; }
  [ "$(printf 'all good\n' | group | tail -1)" = "logs: 0 error/warn lines, 0 groups (top 0 shown)" ] || { echo "self-check: FAIL — empty"; exit 1; }
  echo "self-check: ok (filter, timestamps dropped, grouped + counted, masked, empty input)"
}

case "${1:-}" in
  -h|--help) awk 'NR > 1 && !/^#/ { exit } NR > 1' "$0"; exit 0 ;;
esac
MASK="$(lib)/mask-secrets.sh"
TMPS=""; trap 'rm -f $TMPS' EXIT
if [ "${1:-}" = --self-check ]; then self_check; exit 0; fi
for f in "$@"; do [ -r "$f" ] || { echo "group-logs.sh: cannot read $f" >&2; exit 2; }; done
group "$@"
