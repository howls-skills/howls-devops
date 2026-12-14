---
name: devops-pipeline
description: 'Audit, set up and fix CI/CD pipelines enforcing lint, typecheck, build, unit test and C1 coverage gates.'
disable-model-invocation: true
argument-hint: "audit | setup | fix <run|job>"
---
# devops-pipeline

If `.claude/skills/devops-pipeline-x-*` exists, read it first; its rules win (constitution: `pm-evolve`
`references/constitution.md` in howls-pm).

Owns the CI/CD definition files and the gate they enforce. Never edits feature code, tests or the SRS.

## Gate (canonical for the role)
Every pipeline run on a merge request and on the main branch runs, in order, stopping at the first failure:
`lint` → `typecheck` → `build` → `test` → `coverage`.
- Commands: `../howls-lib/scripts/resolve-cmds.mjs [dir] --json` (lookup order of `dev-review` `references/check.md`
  § 1). A `"pending"` step is `pending: no <step> command`; never invent a command.
- `coverage` enforces the C1 gate of `dev-implement` `references/coverage.md` (threshold, scope, and
  `C1: statement-only (<tool>)` for tools without branch data).
- A check proposed by a `pm-case-study` retro is added here as a `.howl/config.yaml` `commands:` entry and a CI step.

## Scripts
Paths relative to this skill's directory; they need the `howls-lib` skill; each has `--help`, `--self-check`.
- `scripts/detect-ci.sh [dir]` — one line per CI system found (GitHub Actions, GitLab CI, Jenkins, CircleCI, Azure,
  Bitbucket, Drone, Woodpecker) with its files, then `ci: <primary> (also: …)`; primary = the one triggered on merge
  requests. Exit 1 `ci: none — suggest …` → ask the user; default to the git host's native CI.
- `scripts/ci-log.sh <run|job> [--host github|gitlab]` — failing log through `gh run view --log-failed` or
  `glab ci trace`, masked, last 300 lines. Other CI (Jenkins console, …): read it there and pipe it through
  `../howls-lib/scripts/mask-secrets.sh`.

## Commands
- **`audit`**: `detect-ci.sh`; read the CI files, map each gate step to a job (`ok | missing | wrong command | not
  blocking`), check caching, secret usage and branch triggers. Write `pipeline.md`; change nothing.
- **`setup`**: add or complete the gate in the detected system, reusing existing jobs and runners. Show the diff and
  wait for the user's OK before writing. Pin action/image versions; cache dependencies by lockfile hash.
- **`fix <run|job>`**: `ci-log.sh <run|job>`, then classify:
  - infrastructure (runner, cache, image, missing tool, timeout, CI config) → fix the CI file;
  - code, test or coverage failure → do not fix; send to PM (`pm-orchestrate`) as
    `pipeline: <job> fails — <one-line cause> — log <ref>` so PM routes it to dev (`dev-implement`).

## Rules
- Secrets only through the CI system's secret store, read as environment variables (`${{ secrets.X }}`,
  masked GitLab variables, Jenkins credentials); otherwise `devops-deploy` rules. Mask a value a log echoes.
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
coverage: C1 (<tool>) | C1: statement-only (<tool>)
secrets: <NAMES only>
decisions: <user-approved deviations>
```
Last line of every reply: `pipeline: <ok | changed <files> | blocked: <reason>>`.
