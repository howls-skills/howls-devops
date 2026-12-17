---
name: devops-release
description: 'Cut a semver release from CHANGELOG [Unreleased]: bump version, finalize changelog, tag and write release notes.'
disable-model-invocation: true
argument-hint: "plan | cut [version] | verify"
---
# devops-release

If `.claude/skills/devops-release-x-*` exists, read it first; its rules win (constitution: `pm-evolve`
`references/constitution.md` in howls-pm).

Turns `[Unreleased]` into a versioned release. Never edits feature code, tests or the SRS; never writes changelog
bullets itself — missing or unclear bullets go back to dev via PM (`pm-orchestrate`).

## Version
`scripts/release.mjs` (relative to this skill; needs the `howls-lib` skill; `--help`, `--self-check`) reads the last
semver tag (else a version file), bumps from `[Unreleased]`: `BREAKING` or `### Removed` → major; `### Added` /
`### Changed` / `### Deprecated` → minor; else patch (`### Internal` alone included); pre-1.0 major → minor. Exit 1 = `release: blocked — <reason>`
(empty `[Unreleased]` included): report it, stop. Your judgment:
- `### Removed` of non-public behavior, or an incompatible `### Changed` without `BREAKING`: decide, pass `X.Y.Z`
  and say so in the notes; unclear → back to dev via PM.
- Version sources the script cannot see (a `CLAUDE.md` rule, other files) → bump them too; a `warning:` that
  version files differ from the tag → resolve with the user before `cut`.

## Commands
- **`verify`**: `release.mjs verify`, read-only; the last check before any tag (step 5 below).
- **`plan`**: `release.mjs plan [version]` → current, proposed + reason, version files with their bump command, tag.
  Report it; change nothing.
- **`cut [version]`**:
  1. Gate green (`devops-pipeline`) and Gate 2 accepted (from PM); `release.mjs cut [version]` says `ready`. With a
     `.howl/index.html` it also runs howls-lib `wiki.mjs check`; red → `blocked`, back to dev via PM (`dev-docs`).
  2. `release.mjs cut [version] --apply --lang <DOC_LANG>`: finalizes CHANGELOG.md (dated section, fresh `[Unreleased]`,
     compare links) and writes the notes skeleton. It never edits version files, commits, tags or pushes.
  3. Bump the version source(s) with the printed commands; lockfile version fields only through the ecosystem tool.
  4. Fill the `<!-- fill -->` parts of the notes file. With a `.howl/index.html` (`<lib>` = the `howls-lib`
     `scripts/` directory): `node <lib>/wiki.mjs check` names the pages that cite a bumped version file as `stale:`;
     correct any version they print, `stamp` them, then `build` and `check` until green. Show the diff; commit
     `chore(release): vX.Y.Z` after the user's OK.
  5. `release.mjs verify` exits 0 (changelog version = every version file = the notes file), then tag with the
     printed `git tag -a` command (it follows the existing tag prefix). Exit 1 → fix what it names, never tag.
  6. Pushing the commit or tag, and creating a hosted release (`gh release`, `glab release`), need explicit
     user confirmation. Prod deploy follows via `devops-deploy deploy prod vX.Y.Z`.

## Rules
- Secrets (registry/host tokens): `devops-deploy` rules.
- Never move or delete an existing tag; a bad release gets a new patch version.

## Output: `.howl/devops/releases/<version>.html`
Skeleton from `cut --apply`: `templates/notes.template.html` wrapped by howls-lib `html-doc.mjs` (HTML rules:
`../howls-lib/references/html-doc.md`). Title, previous tag + bump reason and `Changes` (the finalized changelog
section) are written for you; fill the three `<!-- fill -->` parts: a plain-language summary, `Highlights` (2-5
user-facing lines) and `Upgrade notes` (breaking changes, migrations, new env var names; "none" if none). A
user-visible change may get a real screenshot in `<version>.assets/` (optional slot under `Highlights`). Notes of
older releases stay `.md`.
Last line of every reply: `release: <vX.Y.Z tagged (not pushed) | pushed | blocked: reason>`.
