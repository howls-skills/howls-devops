#!/usr/bin/env bash
# record.sh — deploy log in .howl/devops/deploys/<YYYY-MM-DD>-<env>.md (devops-deploy ## Output).
#   record.sh add <env> deploy|rollback <ref> --result "ok|failed (<code>)" [--previous <ref>] [--command "<cmd>"]
#             [--health "<devops-monitor line>"] [--by <who confirmed>]
#   record.sh history <env> [n]    newest first, n (10) lines: "<date> <HH:MM> deploy|rollback <ref> <result>"
#   record.sh --self-check
# add writes through howls-lib append-record.sh (secrets in --command masked). DEPLOYS_DIR overrides .howl/devops/deploys.
# Rollback target = first "ok" line of history whose ref differs from the current one (the skill picks).
# Exit 0 ok · 1 no history · 2 bad call. Last line: "record: …".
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

DIR() { echo "${DEPLOYS_DIR:-.howl/devops/deploys}"; }

add() {
  local env=$1 kind=$2 ref=$3 result="" prev="n/a" cmd="n/a" health="n/a" by="n/a" file
  case $kind in deploy|rollback) ;; *) echo "record.sh: kind must be deploy or rollback" >&2; exit 2 ;; esac
  shift 3
  while [ $# -gt 0 ]; do
    [ $# -ge 2 ] || { echo "record.sh: $1 needs a value" >&2; exit 2; }
    case $1 in
      --result) result=$2 ;; --previous) prev=$2 ;; --command) cmd=$2 ;; --health) health=$2 ;; --by) by=$2 ;;
      *) echo "record.sh: unknown option $1" >&2; exit 2 ;;
    esac
    shift 2
  done
  [ -n "$result" ] || { echo "record.sh: --result is required" >&2; exit 2; }
  file="$(DIR)/$(date +%Y-%m-%d)-$env.md"
  printf 'by: %s · previous: %s · command: %s\nresult: %s · health: %s\n' "$by" "$prev" "$cmd" "$result" "$health" \
    | "$(lib)/append-record.sh" "$file" "$(date +%H:%M) $kind $env $ref" >/dev/null
  echo "record: $kind $env $ref $result -> $file"
}

history() {
  local env=$1 n=${2:-10} f out=""
  for f in $(ls "$(DIR)" 2>/dev/null | grep -E "^[0-9]{4}-[0-9]{2}-[0-9]{2}-$env\.md$" | sort -r); do
    out="$out$(awk -v date="${f:0:10}" '
      /^## [0-9][0-9]:[0-9][0-9] (deploy|rollback) / { head = $2 " " $3 " " $5; next }
      /^result:/ && head != "" { r = $0; sub(/^result:[[:space:]]*/, "", r); sub(/[[:space:]]*·.*$/, "", r); line[++k] = date " " head " " r; head = "" }
      END { for (i = k; i >= 1; i--) print line[i] }' "$(DIR)/$f")"$'\n'
  done
  out=$(printf '%s' "$out" | awk 'NF' | head -n "$n")
  if [ -z "$out" ]; then echo "record: no deploys of $env in $(DIR)"; return 1; fi
  printf '%s\n' "$out"
  echo "record: $(printf '%s\n' "$out" | wc -l | tr -d ' ') deploys of $env"
}

self_check() {
  local out
  TMP=$(mktemp -d); export DEPLOYS_DIR="$TMP/deploys"; trap 'rm -rf "$TMP"' EXIT
  if history test >/dev/null; then echo "self-check: FAIL — empty history passed"; exit 1; fi
  mkdir -p "$DEPLOYS_DIR"
  printf '## 09:00 deploy test aaa\nby: n/a · previous: n/a · command: make\nresult: ok · health: ok\n' > "$DEPLOYS_DIR/2026-01-01-test.md"
  printf '## 09:00 deploy pre-test zzz\nresult: ok\n' > "$DEPLOYS_DIR/2026-01-01-pre-test.md"
  add test deploy bbb --result ok --previous aaa --command "make deploy TOKEN=abc123" --health "monitor: test healthy" >/dev/null
  add test deploy ccc --result "failed (2)" --previous bbb --command make >/dev/null
  grep -q 'command: make deploy TOKEN=\*\*\*' "$DEPLOYS_DIR/$(date +%Y-%m-%d)-test.md" || { echo "self-check: FAIL — not masked"; exit 1; }
  out=$(history test)
  [ "$(printf '%s\n' "$out" | sed -n 1p | cut -d' ' -f3-)" = "deploy ccc failed (2)" ] || { echo "self-check: FAIL — newest first: $out"; exit 1; }
  [ "$(printf '%s\n' "$out" | sed -n 2p | cut -d' ' -f3-)" = "deploy bbb ok" ] || { echo "self-check: FAIL — order: $out"; exit 1; }
  [ "$(printf '%s\n' "$out" | sed -n 3p)" = "2026-01-01 09:00 deploy aaa ok" ] || { echo "self-check: FAIL — older file: $out"; exit 1; }
  printf '%s\n' "$out" | grep -q zzz && { echo "self-check: FAIL — env pre-test leaked into test"; exit 1; }
  ( add test deploy x --previous y ) >/dev/null 2>&1 && { echo "self-check: FAIL — missing --result passed"; exit 1; }
  echo "self-check: ok (add + masked command, history newest first across days, env name exact, --result required)"
}

case "${1:-}" in
  --self-check) self_check; exit 0 ;;
  add) shift; [ $# -ge 3 ] || { echo "record.sh: add <env> deploy|rollback <ref> --result …" >&2; exit 2; }; lib >/dev/null; add "$@" ;;
  history) shift; [ $# -ge 1 ] || { echo "record.sh: history <env> [n]" >&2; exit 2; }; history "$@" ;;
  *) awk 'NR > 1 && !/^#/ { exit } NR > 1' "$0" >&2; exit 2 ;;
esac
