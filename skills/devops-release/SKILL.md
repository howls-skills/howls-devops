---
name: devops-release
description: 'DevOps role: cuts a release — picks the semver version from the CHANGELOG `[Unreleased]` sections
  written by dev-docs, finalizes the CHANGELOG, bumps the version source, tags, and writes release notes. Use after
  Gate 2 acceptance and dev-docs, before a prod deploy, or when the user says "release", "cut a version", "tag".
  Commands: `plan` · `cut [version]`. Output: `.howl/devops/releases/<version>.md`.
  Not for: writing changelog bullets or README (dev-docs), deploying (devops-deploy), acceptance (tester-report),
  code changes (dev-implement), planning (pm-orchestrate).'
argument-hint: "plan | cut [version]"
---
# devops-release

If `.claude/skills/devops-release-x-*` exists, read it first; its rules win (constitution: `pm-evolve`
`references/constitution.md` in howls-pm).

Turns `[Unreleased]` into a versioned release. Never edits feature code, tests or the SRS; never writes changelog
bullets itself — missing or unclear bullets go back to dev via PM (`pm-orchestrate`).

## Version
- Current version: last `vX.Y.Z` tag, else the version source of the repo (`package.json`, `pyproject.toml`,
  `Cargo.toml`, `pom.xml`, `build.gradle`, a `VERSION` file, `CLAUDE.md` rule). Several sources → bump all.
- Bump from `## [Unreleased]` sections (Keep a Changelog):
  - any `BREAKING` marker or `### Removed` of public behavior → **major**;
  - `### Added`, or `### Changed` compatible → **minor**;
  - only `### Fixed`, `### Security`, docs → **patch**.
  Pre-1.0 projects: major → minor. A `[version]` argument overrides; say so in the notes.
- `[Unreleased]` empty or missing → stop: `release: blocked — nothing in [Unreleased]`.

## Commands
- **`plan`**: show current version, proposed version + reason, the sections that drove it, version files to touch,
  tag name. Change nothing.
- **`cut [version]`**:
  1. Check: clean tree, on main branch, gate green (`devops-pipeline`), Gate 2 accepted (from PM).
  2. CHANGELOG: rename `## [Unreleased]` to `## [X.Y.Z] - <YYYY-MM-DD>`, add a fresh empty `## [Unreleased]` above,
     update compare links if the file has them. Keep bullets verbatim.
  3. Bump the version source(s); refresh lockfile version fields only through the ecosystem tool.
  4. Write release notes; show the diff; commit `chore(release): vX.Y.Z` after the user's OK.
  5. `git tag -a vX.Y.Z -m "vX.Y.Z"` (follow an existing tag pattern if the repo uses another).
  6. Pushing the commit or tag, and creating a hosted release (`gh release`, `glab release`), need explicit
     user confirmation. Prod deploy follows via `devops-deploy deploy prod vX.Y.Z`.

## Rules
- Secrets (registry/host tokens) only from environment variables; never written to files, notes or logs.
- Never move or delete an existing tag; a bad release gets a new patch version.

## Output: `.howl/devops/releases/<version>.md`
```md
# vX.Y.Z — <YYYY-MM-DD>
previous: vA.B.C · bump: <major|minor|patch> because <section>
## Highlights
<2-5 user-facing lines drawn from the changelog>
## Changes
<the finalized changelog section, verbatim>
## Upgrade notes
<breaking changes, migrations, new env vars (names only); "none" if none>
```
Last line of every reply: `release: <vX.Y.Z tagged (not pushed) | pushed | blocked: reason>`.
