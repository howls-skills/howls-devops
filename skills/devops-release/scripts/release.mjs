#!/usr/bin/env node
// release.mjs — plans and prepares a semver release from CHANGELOG.md [Unreleased] (devops-release).
//   release.mjs plan [X.Y.Z]            current version, proposed version + reason, version files, tag; changes nothing
//   release.mjs cut [X.Y.Z] [--apply]   checks clean tree + main branch + free tag; with --apply: changelog cut
//                                       (howls-lib changelog.mjs) and .howl/devops/releases/<X.Y.Z>.md notes skeleton
//   release.mjs --self-check
// Current version: newest semver tag merged into HEAD (its prefix, e.g. "v", is kept), else the first version source
// (package.json, pyproject.toml, Cargo.toml, .claude-plugin/plugin.json, VERSION, build.gradle[.kts]; pom.xml listed only).
// Bump: BREAKING or "### Removed" -> major · Added / Changed / Deprecated -> minor · else patch; pre-1.0: major -> minor.
// An explicit X.Y.Z overrides (must be greater than current). Version files are NOT edited: the ecosystem command is
// printed. Commit and tag stay with the skill, after the user's OK (commands printed).
// Exit 0 ok · 1 blocked · 2 bad call / no howls-lib. Last line: "release: plan vX.Y.Z (…)" | "release: blocked — …" | "release: …".
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { execFileSync, spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

// howls-lib/scripts: $HOWLS_LIB, <skills dir>/howls-lib (as called, then symlinks resolved), ~/.agents/skills, ~/.claude/skills
function findLib(name) {
  const home = os.homedir(), env = process.env.HOWLS_LIB;
  const cands = env ? [env] : [
    path.join(path.dirname(path.resolve(process.argv[1])), '../../howls-lib/scripts'), // textual: keeps a symlinked skill dir
    path.join(path.dirname(fs.realpathSync(fileURLToPath(import.meta.url))), '../../howls-lib/scripts'),
    path.join(home, '.agents/skills/howls-lib/scripts'), path.join(home, '.claude/skills/howls-lib/scripts'),
  ];
  const dir = cands.find((d) => fs.existsSync(path.join(d, name)));
  if (!dir) { console.error(path.basename(process.argv[1]) + ': howls-lib/' + name + ' not found' + (env ? ' in HOWLS_LIB=' + env : ' (set HOWLS_LIB, or install the howls-lib skill next to this one)')); process.exit(2); }
  return path.join(dir, name);
}

const SEMVER = /^(\d+)\.(\d+)\.(\d+)(?:-[0-9A-Za-z.-]+)?(?:\+[0-9A-Za-z.-]+)?$/;
const git = (...a) => { try { return execFileSync('git', a, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).trim(); } catch { return null; } };
const parse = (v) => { const m = v.match(SEMVER); return m ? [+m[1], +m[2], +m[3]] : null; };
const cmp = (a, b) => a[0] - b[0] || a[1] - b[1] || a[2] - b[2];

function lastTag() {
  const tags = (git('tag', '--merged', 'HEAD', '--sort=-v:refname') || '').split('\n');
  for (const t of tags) { const m = t.match(/^(.*?)(\d+\.\d+\.\d+)$/); if (m && !/[0-9]$/.test(m[1])) return { tag: t, prefix: m[1], version: m[2] }; }
  return null;
}

function read(f) { try { return fs.readFileSync(f, 'utf8'); } catch { return null; } }
function versionSources() {
  const out = [], add = (file, version, cmd) => out.push({ file, version, cmd });
  let t;
  if ((t = read('package.json'))) { try { const v = JSON.parse(t).version; if (v) add('package.json', v, 'npm version X --no-git-tag-version'); } catch {} }
  if ((t = read('pyproject.toml'))) { const m = t.match(/^\[(project|tool\.poetry)\][^[]*?^version\s*=\s*["']([^"']+)["']/ms); if (m) add('pyproject.toml', m[2], m[1] === 'project' ? 'uv version X  (or edit [project] version)' : 'poetry version X'); }
  if ((t = read('Cargo.toml'))) { const m = t.match(/^\[package\][^[]*?^version\s*=\s*"([^"]+)"/ms); if (m) add('Cargo.toml', m[1], 'cargo set-version X  (cargo-edit; or edit [package] version + cargo update -w)'); }
  if ((t = read('.claude-plugin/plugin.json'))) { try { const v = JSON.parse(t).version; if (v) add('.claude-plugin/plugin.json', v, 'edit "version" in .claude-plugin/plugin.json'); } catch {} }
  if ((t = read('VERSION'))) add('VERSION', t.trim(), "printf 'X\\n' > VERSION");
  for (const g of ['build.gradle', 'build.gradle.kts']) if ((t = read(g))) { const m = t.match(/^\s*version\s*=\s*["']([^"']+)["']/m); if (m) add(g, m[1], 'edit version in ' + g); }
  if (read('pom.xml') !== null) add('pom.xml', null, 'mvn versions:set -DnewVersion=X -DgenerateBackupPoms=false');
  return out;
}

function bumpOf(u) {
  const has = (s) => (u.sections[s] || []).length > 0;
  if (u.breaking) return ['major', 'BREAKING marker'];
  if (has('Removed')) return ['major', '### Removed (major only if public behavior; else pass X.Y.Z)'];
  for (const s of ['Added', 'Changed', 'Deprecated']) if (has(s)) return ['minor', '### ' + s];
  return ['patch', Object.keys(u.sections).map((s) => '### ' + s).join(', ') || 'bullets outside a section'];
}

function plan(explicit) {
  const lib = findLib('changelog.mjs');
  if (!fs.existsSync('CHANGELOG.md')) return { blocked: 'no CHANGELOG.md' };
  const r = spawnSync(process.execPath, [lib, 'read-unreleased', '--json'], { encoding: 'utf8' });
  if (r.status === 2 || !r.stdout) return { blocked: 'changelog.mjs failed: ' + (r.stderr || '').trim() };
  const u = JSON.parse(r.stdout);
  if (u.empty) return { blocked: 'nothing in [Unreleased]' };
  const tag = lastTag(), sources = versionSources();
  const fromSrc = sources.find((s) => s.version && parse(s.version));
  const current = tag ? tag.version : fromSrc ? fromSrc.version : '0.0.0';
  const prefix = tag ? tag.prefix : 'v';
  const cur = parse(current);
  let next, bump, reason;
  if (explicit) {
    const e = parse(explicit);
    if (!e) return { blocked: 'bad version ' + explicit };
    if (cmp(e, cur) <= 0) return { blocked: explicit + ' is not greater than current ' + current };
    next = explicit; bump = 'explicit'; reason = 'version given by the caller (say so in the notes)';
  } else {
    [bump, reason] = bumpOf(u);
    if (bump === 'major' && cur[0] === 0) { bump = 'minor'; reason += '; pre-1.0: major -> minor'; }
    next = bump === 'major' ? (cur[0] + 1) + '.0.0' : bump === 'minor' ? cur[0] + '.' + (cur[1] + 1) + '.0' : cur[0] + '.' + cur[1] + '.' + (cur[2] + 1);
  }
  const drift = sources.filter((s) => s.version && s.version !== current).map((s) => s.file + ' ' + s.version);
  return { u, tag, current, currentFrom: tag ? 'tag ' + tag.tag : fromSrc ? fromSrc.file : 'none (0.0.0 assumed)', next, newTag: prefix + next, bump, reason, sources, drift, lib };
}

function printPlan(p) {
  console.log('current: ' + p.current + ' (' + p.currentFrom + ')');
  console.log('proposed: ' + p.next + ' — ' + p.bump + ' because ' + p.reason);
  console.log('unreleased: ' + p.u.summary);
  console.log('version files: ' + (p.sources.length ? p.sources.map((s) => s.file + (s.version ? ' ' + s.version : '')).join(', ') : 'none found (check CLAUDE.md / README for a version rule)'));
  for (const s of p.sources) console.log('  bump: ' + s.cmd.replace(/\bX\b/g, p.next));
  if (p.drift.length) console.log('warning: version files differ from current: ' + p.drift.join(', '));
  console.log('tag: ' + p.newTag);
}

function mainBranch() {
  const head = git('symbolic-ref', '--quiet', '--short', 'refs/remotes/origin/HEAD');
  if (head) return head.replace(/^origin\//, '');
  return git('rev-parse', '--verify', '--quiet', 'refs/heads/main') ? 'main' : git('rev-parse', '--verify', '--quiet', 'refs/heads/master') ? 'master' : 'main';
}

function today() { const d = new Date(), p = (n) => String(n).padStart(2, '0'); return d.getFullYear() + '-' + p(d.getMonth() + 1) + '-' + p(d.getDate()); }

function sectionOf(text, version) { // finalized "## [X] - date" block, verbatim, without its heading
  const lines = text.split('\n');
  const i = lines.findIndex((l) => l.startsWith('## [' + version + ']'));
  let j = i + 1;
  while (j < lines.length && !/^##\s/.test(lines[j]) && !/^\[[^\]]+\]:\s*\S/.test(lines[j])) j++;
  return lines.slice(i + 1, j).join('\n').trim();
}

function main(argv) {
  const args = argv.filter((a) => !a.startsWith('--')), apply = argv.includes('--apply');
  const bad = argv.find((a) => a.startsWith('--') && a !== '--apply');
  if (argv.includes('-h') || argv.includes('--help')) { console.log(fs.readFileSync(fileURLToPath(import.meta.url), 'utf8').split('\n').slice(1).filter((l) => l.startsWith('//')).map((l) => l.slice(3)).join('\n')); return 0; }
  const [cmd, explicit] = args;
  if (bad || !['plan', 'cut'].includes(cmd) || args.length > 2 || (apply && cmd !== 'cut')) { console.error('release.mjs: usage: plan [X.Y.Z] | cut [X.Y.Z] [--apply] | --self-check'); return 2; }
  if (!git('rev-parse', '--git-dir')) { console.log('release: blocked — not a git repository'); return 1; }
  const p = plan(explicit);
  if (p.blocked) { console.log('release: blocked — ' + p.blocked); return 1; }
  printPlan(p);
  if (cmd === 'plan') { console.log('release: plan ' + p.newTag + ' (' + p.bump + ')'); return 0; }
  const branch = git('rev-parse', '--abbrev-ref', 'HEAD'), main = mainBranch();
  const blocks = [];
  if (git('status', '--porcelain')) blocks.push('working tree not clean');
  if (branch !== main) blocks.push('on ' + branch + ', not ' + main);
  if (git('rev-parse', '--verify', '--quiet', 'refs/tags/' + p.newTag)) blocks.push('tag ' + p.newTag + ' already exists');
  const notes = path.join('.howl', 'devops', 'releases', p.next + '.md');
  if (fs.existsSync(notes)) blocks.push(notes + ' already exists');
  if (blocks.length) { console.log('release: blocked — ' + blocks.join('; ')); return 1; }
  console.log('checks: clean tree, on ' + main + ', tag free (gate green + Gate 2 accepted: confirm with PM)');
  if (!apply) { console.log('release: cut ' + p.newTag + ' ready — rerun with --apply to write CHANGELOG.md + ' + notes); return 0; }
  const date = today();
  const r = spawnSync(process.execPath, [p.lib, 'cut', p.next, '--date', date], { encoding: 'utf8' });
  process.stdout.write(r.stdout || '');
  if (r.status !== 0) { console.log('release: blocked — changelog cut failed: ' + (r.stderr || r.stdout).trim()); return 1; }
  const prev = p.tag ? p.tag.tag : 'none';
  fs.mkdirSync(path.dirname(notes), { recursive: true });
  fs.writeFileSync(notes, [
    '# ' + p.newTag + ' — ' + date,
    'previous: ' + prev + ' · bump: ' + (p.bump === 'explicit' ? 'explicit (' + p.next + ')' : p.bump) + ' because ' + p.reason,
    '## Highlights', '<!-- fill: 2-5 user-facing lines drawn from the changelog -->',
    '## Changes', sectionOf(fs.readFileSync('CHANGELOG.md', 'utf8'), p.next),
    '## Upgrade notes', '<!-- fill: breaking changes, migrations, new env vars (names only); "none" if none -->', '',
  ].join('\n'));
  console.log('notes: ' + notes + ' (fill Highlights + Upgrade notes)');
  console.log('next (after the user OKs the diff): ' + (p.sources.length ? 'bump version files (above); ' : '') + 'git add -A && git commit -m "chore(release): ' + p.newTag + '" && git tag -a ' + p.newTag + ' -m "' + p.newTag + '"');
  console.log('release: ' + p.newTag + ' prepared (CHANGELOG + notes written; not committed, not tagged)');
  return 0;
}

function selfCheck() {
  const ok = (c, m) => { if (!c) { console.log('self-check: FAIL — ' + m); process.exit(1); } };
  process.env.HOWLS_LIB = path.dirname(findLib('changelog.mjs')); // children run from the resolved path
  const me = fileURLToPath(import.meta.url);
  const d = fs.mkdtempSync(path.join(os.tmpdir(), 'release-'));
  const sh = (...a) => execFileSync('git', a, { cwd: d, stdio: 'ignore', env: { ...process.env, GIT_AUTHOR_NAME: 't', GIT_AUTHOR_EMAIL: 't@t', GIT_COMMITTER_NAME: 't', GIT_COMMITTER_EMAIL: 't@t' } });
  const run = (...a) => spawnSync(process.execPath, [me, ...a], { cwd: d, encoding: 'utf8' });
  const last = (r) => r.stdout.trim().split('\n').pop();
  const cl = (body) => { fs.writeFileSync(path.join(d, 'CHANGELOG.md'), '# Changelog\n\n## [Unreleased]\n\n' + body + '\n## [0.3.1] - 2026-01-01\n\n- old\n'); };
  const commit = () => { sh('add', '-A'); sh('commit', '-qm', 'x'); };
  try {
    sh('init', '-q', '-b', 'main');
    cl(''); fs.writeFileSync(path.join(d, 'package.json'), '{"version": "0.3.1"}\n'); commit();
    let r = run('plan');
    ok(r.status === 1 && last(r) === 'release: blocked — nothing in [Unreleased]', 'empty: ' + r.stdout + r.stderr);
    cl('### Fixed\n\n- a fix\n'); commit();
    r = run('plan');
    ok(r.status === 0 && r.stdout.includes('current: 0.3.1 (package.json)') && last(r) === 'release: plan v0.3.2 (patch)', 'patch from package.json: ' + r.stdout);
    ok(r.stdout.includes('bump: npm version 0.3.2 --no-git-tag-version'), 'bump command printed');
    sh('tag', 'v0.3.1');
    cl('### Added\n\n- feat\n\n### Fixed\n\n- fix\n'); commit();
    ok(last(run('plan')) === 'release: plan v0.4.0 (minor)', 'minor');
    cl('### Changed\n\n- **BREAKING:** x\n'); commit();
    r = run('plan'); ok(last(r) === 'release: plan v0.4.0 (minor)' && r.stdout.includes('pre-1.0'), 'pre-1.0 major -> minor: ' + r.stdout);
    ok(run('plan', '0.3.0').status === 1, 'explicit lower -> blocked');
    ok(last(run('plan', '1.0.0')) === 'release: plan v1.0.0 (explicit)', 'explicit override');
    sh('tag', 'v1.2.3');
    ok(last(run('plan')) === 'release: plan v2.0.0 (major)', 'major after 1.0');
    sh('checkout', '-qb', 'feature');
    ok(/blocked — on feature, not main/.test(last(run('cut'))), 'branch check');
    sh('checkout', '-q', 'main');
    fs.writeFileSync(path.join(d, 'dirty'), 'x');
    ok(/working tree not clean/.test(last(run('cut'))), 'clean check');
    fs.rmSync(path.join(d, 'dirty'));
    const before = fs.readFileSync(path.join(d, 'CHANGELOG.md'), 'utf8');
    r = run('cut');
    ok(r.status === 0 && /ready — rerun with --apply/.test(last(r)) && fs.readFileSync(path.join(d, 'CHANGELOG.md'), 'utf8') === before, 'dry cut changes nothing');
    r = run('cut', '--apply');
    ok(r.status === 0 && last(r) === 'release: v2.0.0 prepared (CHANGELOG + notes written; not committed, not tagged)', 'cut: ' + r.stdout + r.stderr);
    const notes = fs.readFileSync(path.join(d, '.howl/devops/releases/2.0.0.md'), 'utf8');
    ok(/^# v2\.0\.0 — \d{4}-\d{2}-\d{2}\nprevious: v1\.2\.3 · bump: major because BREAKING marker\n/.test(notes) && notes.includes('## Changes\n### Changed\n\n- **BREAKING:** x\n## Upgrade notes'), 'notes: ' + notes);
    ok(/## \[Unreleased\]\n\n## \[2\.0\.0\] - /.test(fs.readFileSync(path.join(d, 'CHANGELOG.md'), 'utf8')), 'changelog cut');
    ok(!fs.existsSync(path.join(d, 'CHANGELOG.md.bak')), 'tracked clean changelog: no .bak');
    ok(run('plan', '--bogus').status === 2, 'bad flag -> 2');
  } finally { fs.rmSync(d, { recursive: true, force: true }); }
  console.log('self-check: ok (empty -> blocked, patch/minor/major, pre-1.0, explicit, tag prefix, branch + clean checks, dry vs --apply cut, notes)');
  return 0;
}

const isMain = process.argv[1] && fs.realpathSync(process.argv[1]) === fs.realpathSync(fileURLToPath(import.meta.url));
if (isMain) process.exit(process.argv[2] === '--self-check' ? selfCheck() : main(process.argv.slice(2)));
