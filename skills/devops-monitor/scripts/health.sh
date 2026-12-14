#!/usr/bin/env bash
# health.sh — post-deploy health check: curl -fsS -m 10 <url>, up to 3 tries 10 s apart (new deploys warm up); pass = 2xx.
#   health.sh <url>          HEALTH_TRIES (3) and HEALTH_WAIT (10 s) override the retry policy
#   health.sh --self-check   runs against a throwaway python3 -m http.server
# The url comes from devops-deploy/scripts/env.mjs <env> --field health (env url + health path, already resolved).
# Exit 0 healthy · 1 unhealthy · 2 bad call. Last line: "health: <url> ok <code> <seconds>s" | "health: <url> fail — <reason>".
set -euo pipefail

check() {
  local url=$1 tries=${HEALTH_TRIES:-3} wait=${HEALTH_WAIT:-10} i out
  case $url in http://* | https://*) ;; *) echo "health: $url fail — not an http(s) URL" >&2; return 2 ;; esac
  for ((i = 1; i <= tries; i++)); do
    if out=$(curl -fsS -m 10 -o /dev/null -w '%{http_code} %{time_total}' --url "$url" 2>&1) && [ "${out%%[!0-9]*}" -ge 200 ] && [ "${out%%[!0-9]*}" -lt 300 ]; then
      echo "try $i: $out"
      echo "health: $url ok ${out% *} ${out#* }s"; return 0
    fi
    out=$(printf '%s' "$out" | tr '\n' ' ')
    echo "try $i: $out"
    if [ "$i" -lt "$tries" ]; then sleep "$wait"; fi
  done
  echo "health: $url fail — $tries tries, last: $out"; return 1
}

self_check() {
  local port d
  PID=""; TMP=$(mktemp -d); d=$TMP
  trap 'if [ -n "$PID" ]; then kill "$PID" 2>/dev/null || true; fi; rm -rf "$TMP"' EXIT
  printf ok > "$d/health"
  port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
  (cd "$d" && exec python3 -m http.server "$port" --bind 127.0.0.1 >/dev/null 2>&1) & PID=$!
  for _ in 1 2 3 4 5 6 7 8 9 10; do curl -s -o /dev/null "http://127.0.0.1:$port/" && break; sleep 0.3; done
  export HEALTH_TRIES=2 HEALTH_WAIT=0
  check "http://127.0.0.1:$port/health" | tail -1 | grep -q '^health: .* ok 200 ' || { echo "self-check: FAIL — 200 not ok"; exit 1; }
  if out=$(check "http://127.0.0.1:$port/missing"); then echo "self-check: FAIL — 404 passed"; exit 1; fi
  [ "$(printf '%s\n' "$out" | grep -c '^try ')" -eq 2 ] || { echo "self-check: FAIL — 404 not retried twice: $out"; exit 1; }
  kill "$PID"; wait "$PID" 2>/dev/null || true; PID=""
  if check "http://127.0.0.1:$port/health" >/dev/null; then echo "self-check: FAIL — closed port passed"; exit 1; fi
  echo "self-check: ok (200 passes, 404 fails after 2 tries, closed port fails)"
}

case "${1:-}" in
  --self-check) self_check; exit 0 ;;
  ""|-h|--help) awk 'NR > 1 && !/^#/ { exit } NR > 1' "$0" >&2; exit 2 ;;
esac
[ $# -eq 1 ] || { echo "health.sh: one url" >&2; exit 2; }
check "$1"
