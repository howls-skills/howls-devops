# howls-devops

Standalone Claude Code plugin (4 skills in `skills/`: `devops-pipeline`, `devops-deploy`, `devops-release`, `devops-monitor`); the `howls-skills` marketplace lives in its own repo: https://github.com/howls-skills/howls-skills-marketplace.git.

## Version source

- `.claude-plugin/plugin.json` → `version`.
- After a release: sync the `version` of the `howls-devops` entry in `.claude-plugin/marketplace.json` of the marketplace repo.

## Version bump + changelog rules (mandatory)

- Every commit that changes content ⇒ the same commit bumps the version and adds a `CHANGELOG.md` entry. No bump when only `CLAUDE.md` or `.gitignore` changes.
- Semver: patch = fix, docs, refactor with no behaviour change; minor = new skill/reference/command/feature, backward-compatible behaviour change; major = renaming a skill, a `.howl/` path, a `.howl/config.yaml` key, an output file format, or default behaviour.
- Several changes in one commit ⇒ take the highest level, bump once.
- Changelog entry: `## [x.y.z] - YYYY-MM-DD` (today, ISO), groups `### Added / Changed / Fixed / Removed`, each line says what changed for the user.
- Before committing: run `--self-check` of every script in `skills/*/scripts/` (with `HOWLS_LIB` pointing at a howls-lib `scripts/` checkout) and check that frontmatter and links are still correct.
- After committing: `git tag v<version>`.
- Commit messages follow Conventional Commits, in Vietnamese.

## Conventions

- CLAUDE.md in English; README + CHANGELOG follow DOC_LANG (Vietnamese); commit messages Conventional Commits in Vietnamese; skill content (SKILL.md, references) in English.
- `SKILL.md` ≤ 150 lines; add `references/` only when really needed. Deterministic steps live in `skills/<skill>/scripts/` (bash `set -euo pipefail` for bash 3.2, node `.mjs` or python3 stdlib, no dependency, `--help` + `--self-check`, exit 0/1/2); shared helpers come from the `howls-lib` skill, never copied.
- Do not put project names, real URLs, personal names, machine paths or specific tech stacks in skills: commands come from `.howl/config.yaml` or are detected from the repo.
- Skill names follow the constitution `pm-evolve/references/constitution.md` (howls-pm): `<role>-<function>`; project skills `<skill>-x-<slug>`.
- Safety rules live in the skills (secrets: `devops-deploy`; prod deploy, rollback, push and tag push wait for the user in each skill that does them); never edit feature code, tests or the SRS.
- A rule lives in one skill only; elsewhere link by skill name.
