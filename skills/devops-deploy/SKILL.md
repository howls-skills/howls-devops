---
name: devops-deploy
description: 'Prepare environments, deploy commits to test/prod (prod & rollback require confirmation), and log deploys.'
disable-model-invocation: true
argument-hint: "prepare <env> | deploy <env> [ref] | rollback <env> [to-ref]"
---
# devops-deploy

If `.claude/skills/devops-deploy-x-*` exists, read it first; its rules win (constitution: `pm-evolve`
`references/constitution.md` in howls-pm).

Gets a known commit onto an environment and records it. Never edits feature code, tests or the SRS.

## Config
`.howl/config.yaml` `envs` (schema: README of howls-dev, section `.howl/config.yaml`); this section owns what `envs`
means for every DevOps skill:
```yaml
envs:
  test: {deploy: "make deploy-test", url: "https://test.example", health: "/health"}
  prod: {deploy: "make deploy-prod", url: "https://example", health: "/health"}
```
- `health` is a path appended to the env `url`, unless it starts with `http`; then it is used as is.
- No `envs.<env>.deploy` → pick from `detect-deploy.sh`; show the command and get the user's OK once; never invent one.
- No `envs` at all and no deploy marker (exit 1) → report `deploy: none — app runs locally` with the local run
  command, so PM records how to run it.

## Scripts
In `scripts/` (paths relative to this skill; need the `howls-lib` skill; `--help` for flags, `--self-check`):
`env.mjs <env>` resolves `envs.<env>` by the rules above · `detect-deploy.sh` markers → suggested commands, runs
nothing · `prepare.sh <env> [VAR …]` · `record.sh add …` appends a record (masked) · `record.sh history <env>`.

## Commands
- **`prepare <env>`**: `prepare.sh <env> <variable names the deploy needs>` (from its script, CI job or docs; keys of
  `.env.example` are added). Names only. Report what is missing; create nothing remote without the user's OK.
- **`deploy <env> [ref]`**: ref defaults to the merged `HEAD` of the main branch.
  1. Check: working tree clean, ref passed the gate (`devops-pipeline`), `prepare.sh` ready.
  2. `prod`: show env, ref, previous ref (`record.sh history`), changelog version and wait for an explicit "yes".
     No yes → stop.
  3. Run the deploy command with the ref; keep the exit code and the last lines of output, piped through
     `../howls-lib/scripts/mask-secrets.sh`.
  4. Hand off to `devops-monitor check <env>`; then `record.sh add`. Done only when the health check passes.
- **`rollback <env> [to-ref]`**: always ask the user first (any env), showing current and target ref. Target
  defaults to the first `ok` line of `record.sh history <env>` whose ref differs from the current one. Then deploy
  that ref, run `devops-monitor check <env>` and `record.sh add <env> rollback …`.

## Rules
- Secrets only from environment variables (or the platform's secret store). Never write a value to a file,
  commit, command line echo, log or record; record variable names only. Every DevOps skill follows this rule.
- Prod deploy, any rollback, and any `git push` / tag push need explicit user confirmation in this conversation.
- Deploy failure or failed health check → no retry loop: record it and report to PM (`pm-orchestrate`) as
  `deploy: <env> <ref> failed — <cause> — <record path>`; PM routes to dev or devops.

## Output: `.howl/devops/deploys/<YYYY-MM-DD>-<env>.md`
One file per env per day, one section per deploy (`record.sh add`):
```md
## <HH:MM> deploy|rollback <env> <ref>
by: <who confirmed (prod/rollback)> · previous: <ref> · command: <cmd, no secrets>
result: ok | failed (<exit code>) · health: <devops-monitor line>
```
Last line of every reply: `deploy: <env> <ref> <ok | failed: reason | waiting for confirmation>`.
