---
name: devops-monitor
description: 'Check post-deploy health, summarize masked error logs and file incident records to PM.'
disable-model-invocation: true
argument-hint: "check <env> [<slug>] | logs <env> [since] | incident <env>"
---
# devops-monitor

If `.claude/skills/devops-monitor-x-*` exists, read it first; its rules win (constitution: `pm-evolve`
`references/constitution.md` in howls-pm).

Observes and reports; never changes code, tests, the SRS or the running environment.

## Scripts
In `scripts/` (paths relative to this skill; need the `howls-lib` skill; `--help` for flags, `--self-check`):
`health.sh <url>` (`curl -fsS -m 10`, 3 tries 10 s apart, pass = 2xx; exit 0/1) · `group-logs.sh [file…]` or stdin
(error/warn lines, masked, grouped with counts, top 20) · `incident.sh <env> <ref> "<symptom>"` (appends the record).
Target: `../devops-deploy/scripts/env.mjs <env>` (`devops-deploy` `## Config`); `shallow` there → say the check is
shallow; exit 1 or `no url` → `monitor: no url for <env>`, do not guess.

## Commands
- **`check <env> [<slug>]`**: `health.sh "$(../devops-deploy/scripts/env.mjs <env> --field health)"`. Also note the
  deployed ref when the endpoint or platform exposes it. Fail → run `logs`, then `incident`. With `<slug>` and a
  post-deploy verification sequence in `.howl/ba/design/<slug>.html` (legacy `.md` of an older run), run that list after the health check and
  report each step; no design or no list → say so, do not guess.
- **`logs <env> [since]`**: default since = newest line of `../devops-deploy/scripts/record.sh history <env> 1`.
  Pick the tool that runs the env (`docker compose logs`, `kubectl logs`, `journalctl`, the platform CLI, CI deploy
  job log) and pipe it through `group-logs.sh`; show and save only its output.
- **`incident <env>`**: pipe `### Errors` (the `group-logs.sh` rows), `### Impact`, `### Next` into `incident.sh`,
  then report to PM (`pm-orchestrate`):
  `incident: <env> <ref> — <symptom> — <suspected area> — .howl/devops/incidents/<date>.md`.
  Suggest rollback when prod is affected, but rollback itself is `devops-deploy rollback` and needs the user's OK.

## Rules
- Read-only. Secrets (authenticated health/log access): `devops-deploy` rules.
- Do not diagnose root cause in code: give the symptom, the first failing log line and the deploy ref; PM routes
  to dev (`dev-bugfix`) or devops.

## Output: `.howl/devops/incidents/<YYYY-MM-DD>.md`
`incident.sh` writes the heading and the `detected:` line; you supply the rest on stdin:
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
