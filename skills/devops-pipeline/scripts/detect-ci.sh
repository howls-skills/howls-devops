#!/usr/bin/env bash
# detect-ci.sh — finds the CI system(s) of a repo and the primary one (the system that runs on merge requests).
#   detect-ci.sh [dir]        (default .)
#   detect-ci.sh --self-check
# Markers: .github/workflows/*.yml|yaml (GitHub Actions), .gitlab-ci.yml (GitLab CI), Jenkinsfile (Jenkins),
# .circleci/config.yml (CircleCI), azure-pipelines.yml (Azure Pipelines), bitbucket-pipelines.yml (Bitbucket Pipelines),
# .drone.yml (Drone), .woodpecker.yml|.woodpecker/ (Woodpecker). Primary = first system whose files mention
# pull_request / merge_request / pr: / changeRequest; else the first found.
# Exit 0 found · 1 none (ask the user; the git host's native CI is suggested) · 2 bad call.
# Last line: "ci: <primary> (also: …)" | "ci: none — suggest <system> (git host <host>)".
set -euo pipefail

detect() {
  local dir=$1 sys files primary="" first="" others="" host
  check() { # <system> <files...>: prints the system line when files exist
    sys=$1; shift
    files=""
    for f in "$@"; do if [ -e "$f" ]; then files="$files ${f#$dir/}"; fi; done
    [ -n "$files" ] || return 0
    echo "$sys:$files"
    [ -n "$first" ] || first=$sys
    others="$others, $sys"
    if [ -z "$primary" ] && (cd "$dir" && cat $files 2>/dev/null) | grep -qE 'pull_request|merge_request|^[[:space:]]*pr:|changeRequest'; then primary=$sys; fi
  }
  check "GitHub Actions" "$dir"/.github/workflows/*.yml "$dir"/.github/workflows/*.yaml
  check "GitLab CI" "$dir/.gitlab-ci.yml"
  check "Jenkins" "$dir/Jenkinsfile"
  check "CircleCI" "$dir/.circleci/config.yml"
  check "Azure Pipelines" "$dir/azure-pipelines.yml"
  check "Bitbucket Pipelines" "$dir/bitbucket-pipelines.yml"
  check "Drone" "$dir/.drone.yml"
  check "Woodpecker" "$dir/.woodpecker.yml" "$dir/.woodpecker"
  if [ -z "$first" ]; then
    host=$(git -C "$dir" remote get-url origin 2>/dev/null || true)
    case $host in
      *github*) echo "ci: none — suggest GitHub Actions (git host github)" ;;
      *gitlab*) echo "ci: none — suggest GitLab CI (git host gitlab)" ;;
      *bitbucket*) echo "ci: none — suggest Bitbucket Pipelines (git host bitbucket)" ;;
      *) echo "ci: none — ask the user (git host: ${host:-none})" ;;
    esac
    return 1
  fi
  primary=${primary:-$first}
  others=$(printf '%s' "$others" | sed -E "s/, $primary//; s/^, //")
  echo "ci: $primary${others:+ (also: $others)}"
}

self_check() {
  local d out
  TMP=$(mktemp -d); d=$TMP; trap 'rm -rf "$TMP"' EXIT
  out=$(detect "$d") && { echo "self-check: FAIL — empty dir found CI"; exit 1; }
  [ "$out" = "ci: none — ask the user (git host: none)" ] || { echo "self-check: FAIL — none: $out"; exit 1; }
  mkdir -p "$d/.github/workflows"
  printf 'on: push\n' > "$d/.github/workflows/nightly.yml"
  printf 'build:\n  rules:\n    - if: $CI_PIPELINE_SOURCE == "merge_request_event"\n' > "$d/.gitlab-ci.yml"
  : > "$d/Jenkinsfile"
  out=$(detect "$d")
  [ "$(printf '%s\n' "$out" | tail -1)" = "ci: GitLab CI (also: GitHub Actions, Jenkins)" ] || { echo "self-check: FAIL — primary: $out"; exit 1; }
  printf '%s\n' "$out" | grep -qx 'GitHub Actions: .github/workflows/nightly.yml' || { echo "self-check: FAIL — files: $out"; exit 1; }
  rm "$d/.gitlab-ci.yml"
  [ "$(detect "$d" | tail -1)" = "ci: GitHub Actions (also: Jenkins)" ] || { echo "self-check: FAIL — fallback first"; exit 1; }
  echo "self-check: ok (none + host hint, several systems, primary by merge-request trigger, fallback to first)"
}

case "${1:-}" in
  --self-check) self_check; exit 0 ;;
  -h|--help) awk 'NR > 1 && !/^#/ { exit } NR > 1' "$0"; exit 0 ;;
esac
dir=${1:-.}
[ -d "$dir" ] || { echo "detect-ci.sh: no directory $dir" >&2; exit 2; }
detect "$(cd "$dir" && pwd)"
