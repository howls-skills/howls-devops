---
name: devops-monitor
description: 'DevOps role: checks health after a deploy, reads error logs, and reports incidents to PM. Use right
  after devops-deploy, when an environment seems down or slow, or when the user asks "is test/prod healthy",
  "check logs", "what broke". Health URLs come from `.howl/config.yaml` `envs`; log sources are detected from the
  deploy tooling. Commands: `check <env> [<slug>]` · `logs <env> [since]` · `incident <env>`.
  Output: `.howl/devops/incidents/<date>.md`. Not for: fixing app code (dev-bugfix), feature testing (tester-run),
  bug evidence (tester-evidence), rolling back (devops-deploy), planning (pm-orchestrate).'
argument-hint: "check <env> [<slug>] | logs <env> [since] | incident <env>"
---
# devops-monitor

If `.claude/skills/devops-monitor-x-*` exists, read it first; its rules win (constitution: `pm-evolve`
`references/constitution.md` in howls-pm).

Observes and reports; never changes code, tests, the SRS or the running environment.

## Config
`envs.<env>.url` + `envs.<env>.health` from `.howl/config.yaml` (schema: README of howls-dev, section
`.howl/config.yaml`). `health` is a path or an absolute URL: starts with `http` → use it as is, otherwise
request `<url><health>`. No `health` → try `GET <url>` and say the check is shallow. No `url` → `monitor: no url
for <env>`; do not guess.

## Commands
- **`check <env> [<slug>]`**: `curl -fsS -m 10 -o /dev/null -w '%{http_code} %{time_total}' <target>` (`<target>`
  per Config), up to 3 tries 10 s apart (new deploys warm up). Pass = 2xx within 3 tries. Also note the deployed
  ref when the endpoint or platform exposes it. Fail → run `logs`, then `incident`. With `<slug>` and a
  post-deploy verification sequence in `.howl/ba/design/<slug>.md`, run that list after the health check and
  report each step; no design or no list → say so, do not guess.
- **`logs <env> [since]`**: default since = last deploy time in `.howl/devops/deploys/`. Read from the tool that
  runs the env (`docker compose logs`, `kubectl logs`, `journalctl`, the platform CLI, CI deploy job log). Keep
  only errors/warnings, group identical lines with a count, show at most 20 groups. Mask tokens, passwords,
  cookies and personal data before showing or saving anything.
- **`incident <env>`**: write the incident record (below) and report to PM (`pm-orchestrate`):
  `incident: <env> <ref> — <symptom> — <suspected area> — .howl/devops/incidents/<date>.md`.
  Suggest rollback when prod is affected, but rollback itself is `devops-deploy rollback` and needs the user's OK.

## Rules
- Read-only. Secrets only from environment variables (for authenticated health/log access); never echoed,
  written to files or kept in log excerpts.
- Do not diagnose root cause in code: give the symptom, the first failing log line and the deploy ref; PM routes
  to dev (`dev-bugfix`) or devops.

## Output: `.howl/devops/incidents/<YYYY-MM-DD>.md`
One file per day; append a section per incident:
```md
## <HH:MM> <env> <ref> — <one-line symptom>
detected: check | logs | user · health: <code, time> · since deploy: <record path>
### Errors
<grouped, masked log lines with counts>
### Impact
<what users cannot do; prod or test>
### Next
reported to PM · suggested: rollback <to-ref> | fix by dev | none
```
Last line of every reply: `monitor: <env> <healthy | unhealthy: reason | incident <path>>`.
