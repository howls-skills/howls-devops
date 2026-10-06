---
name: devops-pipeline
description: 'DevOps role: sets up, checks and fixes the CI/CD pipeline so every merge passes the lint, typecheck,
  build and unit-test gate plus the C1 (branch) coverage >= 90% gate. Use when a project has no CI yet, when the
  gate is missing a step, when CI is red for infrastructure reasons, or at Gate 1 when DevOps is enabled. Detects
  the CI system (GitHub Actions, GitLab CI, Jenkins, others) and the build tooling from the repo; commands come from
  `.howl/config.yaml` `commands`. Commands: `audit` · `setup` · `fix <run|job>`. Output: `.howl/devops/pipeline.md`.
  Not for: writing feature code or tests (dev-implement), failing tests or coverage gaps (dev-bugfix via PM),
  code review (dev-review), deploying (devops-deploy), planning (pm-orchestrate).'
argument-hint: "audit | setup | fix <run|job>"
---
# devops-pipeline

If `.claude/skills/devops-pipeline-x-*` exists, read it first; its rules win (constitution: `pm-evolve`
`references/constitution.md` in howls-pm).

Owns the CI/CD definition files and the gate they enforce. Never edits feature code, tests or the SRS.

## Gate (canonical for the role)
Every pipeline run on a merge request and on the main branch runs, in order, stopping at the first failure:
`lint` → `typecheck` → `build` → `test` → `coverage` (C1 branch coverage >= 90%).
- Commands: `.howl/config.yaml` `commands.<step>` (schema: README of howls-dev, section `.howl/config.yaml`).
  Missing key → detect from the repo (`package.json` scripts, `pyproject.toml`, `pom.xml`, `build.gradle`,
  `go.mod`, `Cargo.toml`, `Makefile`, `CLAUDE.md` / `AGENTS.md`). Nothing found → the step is
  `pending: no <step> command`; never invent a command.
- Coverage tool reports statement coverage only → record `coverage: statement only (<tool>)` in `pipeline.md`
  and gate on what exists; do not fake a branch number.

## Detect the CI system
| Marker | System |
|---|---|
| `.github/workflows/*.yml` | GitHub Actions |
| `.gitlab-ci.yml` | GitLab CI |
| `Jenkinsfile` | Jenkins |
| `.circleci/config.yml`, `azure-pipelines.yml`, `bitbucket-pipelines.yml`, `.drone.yml`, `.woodpecker.yml` | that system |
| none | ask the user which system; default to the git host's native CI |
Several markers → treat the one that runs on merge requests as primary; list the others in `pipeline.md`.

## Commands
- **`audit`**: read the CI files, map each gate step to a job (`ok | missing | wrong command | not blocking`),
  check caching, secret usage and branch triggers. Write `pipeline.md`; change nothing.
- **`setup`**: add or complete the gate in the detected system, reusing existing jobs and runners. Show the diff and
  wait for the user's OK before writing. Pin action/image versions; cache dependencies by lockfile hash.
- **`fix <run|job>`**: read the failing log (CLI of the CI system: `gh run view --log-failed`, `glab ci trace`,
  Jenkins console). Classify:
  - infrastructure (runner, cache, image, missing tool, timeout, CI config) → fix the CI file;
  - code, test or coverage failure → do not fix; send to PM (`pm-orchestrate`) as
    `pipeline: <job> fails — <one-line cause> — log <ref>` so PM routes it to dev.

## Rules
- Secrets only through the CI system's secret store, read as environment variables (`${{ secrets.X }}`,
  masked GitLab variables, Jenkins credentials). Never write a secret value to a file, commit, log or
  `pipeline.md`; mask it if a log echoes it.
- Pushing CI changes to a remote needs explicit user confirmation.
- Do not weaken the gate (skip a step, lower the threshold, `allow_failure`, `continue-on-error`) without the
  user's explicit decision, recorded in `pipeline.md`.

## Output: `.howl/devops/pipeline.md`
```md
# Pipeline
ci: <system> · files: <paths> · updated: <YYYY-MM-DD>
| Step | Command | Job | Status |
|---|---|---|---|
| lint | <cmd> | <job> | ok / missing / pending: no lint command |
coverage: C1 >= 90% (<tool>) | statement only (<tool>)
secrets: <NAMES only>
decisions: <user-approved deviations>
```
Last line of every reply: `pipeline: <ok | changed <files> | blocked: <reason>>`.
