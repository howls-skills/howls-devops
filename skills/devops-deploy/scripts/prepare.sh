#!/usr/bin/env bash
# prepare.sh — checks an environment can be deployed: deploy tool installed, required env vars set, url reachable.
#   prepare.sh <env> [VAR ...]     VARs: names the deploy needs (plus the keys of .env.example/.env.sample/.env.template)
#   prepare.sh --self-check
# Prints variable NAMES only, never values. Creates nothing. Deploy command and url come from env.mjs (same directory).
# Exit 0 ready · 1 something missing · 2 bad call. Last line: "prepare: <env> ready" | "prepare: <env> missing: …".
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd -L)

prepare() {
  local env=$1 deploy url w tool="" missing="" names="" v code f
  shift
  if ! node "$HERE/env.mjs" "$env" >/dev/null; then node "$HERE/env.mjs" "$env" || true; echo "prepare: $env missing: envs.$env in .howl/config.yaml"; return 1; fi
  deploy=$(node "$HERE/env.mjs" "$env" --field deploy || true)
  url=$(node "$HERE/env.mjs" "$env" --field url || true)
  if [ -n "$deploy" ]; then
    for w in $deploy; do case $w in *=*) ;; *) tool=$w; break ;; esac; done
    if command -v "$tool" >/dev/null 2>&1; then echo "tool: $tool ok"; else echo "tool: $tool MISSING"; missing="$missing, tool $tool"; fi
  else
    echo "deploy: none in config (detect-deploy.sh)"; missing="$missing, deploy command"
  fi
  names="$*"
  for f in .env.example .env.sample .env.template; do
    if [ -f "$f" ]; then names="$names $(grep -oE '^[[:space:]]*(export[[:space:]]+)?[A-Za-z_][A-Za-z0-9_]*=' "$f" | sed -E 's/^[[:space:]]*(export[[:space:]]+)?//; s/=$//' | tr '\n' ' ')"; fi
  done
  for v in $(printf '%s\n' $names | awk 'NF && !seen[$0]++'); do
    case $v in [A-Za-z_]*) ;; *) echo "prepare.sh: bad variable name $v" >&2; return 2 ;; esac
    if [ -n "$(printenv "$v" || true)" ]; then echo "var: $v set"; else echo "var: $v MISSING"; missing="$missing, var $v"; fi
  done
  case ${url:-http://} in http://* | https://*) ;; *) echo "prepare.sh: url must be http(s)://… — got $url" >&2; return 2 ;; esac
  if [ -n "$url" ]; then
    code=$(curl -sS -m 10 -o /dev/null -w '%{http_code}' --url "$url" 2>/dev/null || true)
    if [ -n "$code" ] && [ "$code" != 000 ]; then echo "url: reachable ($code)"; else echo "url: UNREACHABLE"; missing="$missing, url unreachable"; fi
  else
    echo "url: none in config"
  fi
  if [ -n "$missing" ]; then echo "prepare: $env missing: ${missing#, }"; return 1; fi
  echo "prepare: $env ready"
}

self_check() {
  local d out
  TMP=$(mktemp -d); d=$TMP; trap 'rm -rf "$TMP"' EXIT
  mkdir -p "$d/.howl"
  printf 'envs:\n  test: {deploy: "FOO=1 sh ./deploy.sh", url: "http://127.0.0.1:9"}\n  bad: {deploy: "no-such-tool-xyz up"}\n' > "$d/.howl/config.yaml"
  printf '# comment\nexport PREP_A=\nPREP_B=x\n' > "$d/.env.example"
  out=$(cd "$d" && PREP_A=secretvalue PREP_C=1 prepare test PREP_C) && { echo "self-check: FAIL — ready with PREP_B unset and url down"; exit 1; }
  printf '%s\n' "$out" | grep -qx 'tool: sh ok' || { echo "self-check: FAIL — tool: $out"; exit 1; }
  printf '%s\n' "$out" | grep -qx 'var: PREP_A set' && printf '%s\n' "$out" | grep -qx 'var: PREP_B MISSING' && printf '%s\n' "$out" | grep -qx 'var: PREP_C set' || { echo "self-check: FAIL — vars: $out"; exit 1; }
  printf '%s\n' "$out" | grep -q secretvalue && { echo "self-check: FAIL — value printed"; exit 1; }
  [ "$(printf '%s\n' "$out" | tail -1)" = "prepare: test missing: var PREP_B, url unreachable" ] || { echo "self-check: FAIL — summary: $out"; exit 1; }
  rm "$d/.env.example"
  out=$(cd "$d" && prepare bad) && { echo "self-check: FAIL — missing tool passed"; exit 1; }
  [ "$(printf '%s\n' "$out" | tail -1)" = "prepare: bad missing: tool no-such-tool-xyz" ] || { echo "self-check: FAIL — tool summary: $out"; exit 1; }
  out=$(cd "$d" && prepare nope) && { echo "self-check: FAIL — unknown env passed"; exit 1; }
  echo "self-check: ok (tool found/missing, vars from args + .env.example by name only, url unreachable, unknown env)"
}

case "${1:-}" in
  --self-check) self_check; exit 0 ;;
  ""|-h|--help) awk 'NR > 1 && !/^#/ { exit } NR > 1' "$0" >&2; exit 2 ;;
esac
prepare "$@"
