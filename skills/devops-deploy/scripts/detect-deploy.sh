#!/usr/bin/env bash
# detect-deploy.sh — lists deploy markers of a repo with the command each suggests; runs nothing.
#   detect-deploy.sh [dir]        (default .)
#   detect-deploy.sh --self-check
# Markers: Makefile deploy/release/publish targets, package.json deploy scripts, deploy scripts, compose files,
# Dockerfile, Helm charts, k8s manifests, Terraform, Procfile, fly.toml, vercel.json, netlify.toml, serverless.yml,
# CI jobs that mention deploy. A suggestion is a lead, not a command: show it and get the user's OK once.
# Exit 0 markers found · 1 none · 2 bad call. Last line: "detect-deploy: <n> markers" | "detect-deploy: none — app runs locally?".
set -euo pipefail

find3() { # <dir> <find tests...>: files up to depth 3, skipping .git, .howl, node_modules, vendor, .terraform
  local dir=$1; shift
  find "$dir" -maxdepth 3 \( -name .git -o -name .howl -o -name node_modules -o -name vendor -o -name .terraform \) -prune -o -type f \( "$@" \) -print 2>/dev/null | sort
}

detect() {
  local dir=$1 n=0 f t
  hit() { echo "$1 -> $2"; n=$((n + 1)); }
  if [ -f "$dir/Makefile" ]; then
    for t in $(grep -oE '^[A-Za-z0-9_.-]*(deploy|release|publish)[A-Za-z0-9_.-]*:' "$dir/Makefile" | tr -d : | sort -u); do hit "Makefile" "make $t"; done
  fi
  if [ -f "$dir/package.json" ]; then
    for t in $(grep -oE '"[A-Za-z0-9:_.-]*deploy[A-Za-z0-9:_.-]*"[[:space:]]*:' "$dir/package.json" | sed -E 's/"([^"]*)".*/\1/' | sort -u); do hit "package.json" "npm run $t"; done
  fi
  for f in $(find3 "$dir" -name '*deploy*.sh' -o -path "$dir/bin/deploy*"); do hit "${f#$dir/}" "./${f#$dir/}"; done
  for f in $(find3 "$dir" -name 'docker-compose*.yml' -o -name 'docker-compose*.yaml' -o -name 'compose*.yml' -o -name 'compose*.yaml'); do
    hit "${f#$dir/}" "docker compose -f ${f#$dir/} up -d --build"
  done
  if [ -f "$dir/Dockerfile" ]; then hit "Dockerfile" "docker build (image only; where does it run?)"; fi
  for f in $(find3 "$dir" -name Chart.yaml); do
    hit "${f#$dir/}" "helm upgrade --install <release> $(dirname "${f#$dir/}")"
  done
  for f in "$dir"/k8s "$dir"/deploy/k8s "$dir"/kubernetes "$dir"/manifests; do
    if [ -d "$f" ]; then hit "${f#$dir/}/" "kubectl apply -f ${f#$dir/}"; fi
  done
  if [ -n "$(find3 "$dir" -name '*.tf' | head -1)" ]; then hit "*.tf" "terraform plan && terraform apply"; fi
  if [ -f "$dir/Procfile" ]; then hit "Procfile" "platform push (Heroku-style)"; fi
  if [ -f "$dir/fly.toml" ]; then hit "fly.toml" "fly deploy"; fi
  if [ -f "$dir/vercel.json" ]; then hit "vercel.json" "vercel --prod"; fi
  if [ -f "$dir/netlify.toml" ]; then hit "netlify.toml" "netlify deploy --prod"; fi
  for f in "$dir"/serverless.yml "$dir"/serverless.yaml; do if [ -f "$f" ]; then hit "${f#$dir/}" "serverless deploy"; fi; done
  for f in "$dir"/.github/workflows/*.yml "$dir"/.github/workflows/*.yaml "$dir"/.gitlab-ci.yml "$dir"/Jenkinsfile; do
    if [ -f "$f" ] && grep -qi 'deploy' "$f"; then hit "${f#$dir/}" "CI deploy job (run through the CI system)"; fi
  done
  if [ "$n" -eq 0 ]; then echo "detect-deploy: none — app runs locally?"; return 1; fi
  echo "detect-deploy: $n markers"
}

self_check() {
  local d out
  TMP=$(mktemp -d); d=$TMP; trap 'rm -rf "$TMP"' EXIT
  if detect "$d" >/dev/null; then echo "self-check: FAIL — empty dir found markers"; exit 1; fi
  printf 'build:\n\tgo build\ndeploy-test:\n\t./x\nrelease:\n\t./y\n' > "$d/Makefile"
  printf '{"scripts": {"build": "x", "deploy:prod": "y"}}\n' > "$d/package.json"
  mkdir -p "$d/charts/app" "$d/k8s" "$d/.github/workflows"
  : > "$d/charts/app/Chart.yaml"; : > "$d/docker-compose.prod.yml"; : > "$d/fly.toml"
  mkdir -p "$d/deploy/k8s" "$d/.howl/.wt/x"; : > "$d/deploy/k8s/deploy-k8s.sh"; : > "$d/.howl/.wt/x/docker-compose.yml"
  printf 'jobs:\n  deploy:\n    runs-on: x\n' > "$d/.github/workflows/cd.yml"
  out=$(detect "$d")
  for want in 'Makefile -> make deploy-test' 'Makefile -> make release' 'package.json -> npm run deploy:prod' \
              'charts/app/Chart.yaml -> helm upgrade --install <release> charts/app' 'k8s/ -> kubectl apply -f k8s' \
              'docker-compose.prod.yml -> docker compose -f docker-compose.prod.yml up -d --build' 'fly.toml -> fly deploy' \
              '.github/workflows/cd.yml -> CI deploy job (run through the CI system)' 'deploy/k8s/deploy-k8s.sh -> ./deploy/k8s/deploy-k8s.sh' 'deploy/k8s/ -> kubectl apply -f deploy/k8s' 'detect-deploy: 10 markers'; do
    printf '%s\n' "$out" | grep -qxF "$want" || { echo "self-check: FAIL — missing [$want] in:"; echo "$out"; exit 1; }
  done
  echo "self-check: ok (empty repo -> 1; Makefile, npm script, deploy script, Helm, k8s, compose, fly, CI job found; .howl skipped)"
}

case "${1:-}" in
  --self-check) self_check; exit 0 ;;
  -h|--help) awk 'NR > 1 && !/^#/ { exit } NR > 1' "$0"; exit 0 ;;
esac
dir=${1:-.}
[ -d "$dir" ] || { echo "detect-deploy.sh: no directory $dir" >&2; exit 2; }
detect "$(cd "$dir" && pwd)"
