---
name: devops-deploy
description: 'DevOps role: prepares environments and deploys the app — to `test` after each merge, to `prod` or a
  rollback only after the user confirms. Use when a feature is merged and must reach the test environment, when the
  test environment must be prepared at Gate 1, for a prod release, or to roll back a bad deploy. Deploy commands,
  URLs and health endpoints come from `.howl/config.yaml` `envs`; tooling is detected from the repo. Commands:
  `prepare <env>` · `deploy <env> [ref]` · `rollback <env> [to-ref]`. Output: `.howl/devops/deploys/<date>-<env>.md`.
  Not for: CI gate setup (devops-pipeline), versioning and tags (devops-release), post-deploy watching
  (devops-monitor), fixing app code (dev-bugfix), testing features (tester-run), planning (pm-orchestrate).'
argument-hint: "prepare <env> | deploy <env> [ref] | rollback <env> [to-ref]"
---
# devops-deploy

If `.claude/skills/devops-deploy-x-*` exists, read it first; its rules win (constitution: `pm-evolve`
`references/constitution.md` in howls-pm).

Gets a known commit onto an environment and records it. Never edits feature code, tests or the SRS.

## Config
`.howl/config.yaml` (canonical schema: README of howls-dev, section `.howl/config.yaml`):
```yaml
envs:
  test: {deploy: "make deploy-test", url: "https://test.example", health: "/health"}
  prod: {deploy: "make deploy-prod", url: "https://example", health: "/health"}
```
- `health` is a path (`/health`, appended to `url`) or an absolute URL (`https://…`, used as is); both are valid.
- No `envs.<env>.deploy` → detect from the repo (`Makefile` targets, `docker-compose*.yml`, `Dockerfile`,
  Helm charts / `k8s/`, Terraform, `Procfile`, platform files such as `fly.toml`, `vercel.json`, `netlify.toml`,
  `serverless.yml`, a deploy job in CI). Show the detected command and get the user's OK once; never invent one.
- No `envs` at all and no deploy target → report `deploy: none — app runs locally` with the local run command,
  so PM records how to run it.

## Commands
- **`prepare <env>`**: check the env can be deployed — tooling installed, required environment variables present
  (names only), url reachable. List what is missing; create nothing on remote infrastructure without the user's OK.
- **`deploy <env> [ref]`**: ref defaults to the merged `HEAD` of the main branch.
  1. Check: working tree clean, ref passed the gate (`devops-pipeline`), env vars present.
  2. `prod`: show env, ref, previous ref, changelog version and wait for an explicit "yes". No yes → stop.
  3. Run `envs.<env>.deploy` with the ref; capture exit code and the last lines of output (secrets masked).
  4. Hand off to `devops-monitor check <env>`; deploy is done only when the health check passes.
- **`rollback <env> [to-ref]`**: always ask the user first (any env), showing current and target ref. Target
  defaults to the previous successful deploy in `.howl/devops/deploys/`. Then deploy that ref and run
  `devops-monitor check <env>`.

## Rules
- Secrets only from environment variables (or the platform's secret store). Never write a value to a file,
  commit, command line echo, log or deploy record; record variable names only.
- Prod deploy, any rollback, and any `git push` / tag push need explicit user confirmation in this conversation.
- Deploy failure or failed health check → no retry loop: record it and report to PM (`pm-orchestrate`) as
  `deploy: <env> <ref> failed — <cause> — <record path>`; PM routes to dev or devops.

## Output: `.howl/devops/deploys/<YYYY-MM-DD>-<env>.md`
One file per env per day; append a section per deploy:
```md
## <HH:MM> deploy|rollback <env> <ref>
by: <who confirmed (prod/rollback)> · previous: <ref> · command: <cmd, no secrets>
result: ok | failed (<exit code>) · health: <devops-monitor line>
```
Last line of every reply: `deploy: <env> <ref> <ok | failed: reason | waiting for confirmation>`.
