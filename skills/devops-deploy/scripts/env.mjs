#!/usr/bin/env node
// env.mjs — resolves one environment from .howl/config.yaml envs.<env> (devops-deploy ## Config owns the meaning).
//   env.mjs <env> [--json]                  deploy command, url, resolved health target
//   env.mjs <env> --field deploy|url|health print one raw value (exit 1 when empty) — for scripts
//   env.mjs --self-check
// health: a path is appended to url; a value starting with "http" is used as is; no health -> url (shallow check).
// Reads the config through howls-lib howl-config.mjs. Exit 0 env configured · 1 env (or field) missing · 2 bad call.
// Last line: "env: <env> ok" | "env: <env> not configured (configured: …)" | "env: <env> no url".
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { spawnSync } from 'node:child_process';
import { fileURLToPath, pathToFileURL } from 'node:url';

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

export function resolveEnv(e) {
  const url = e && e.url ? String(e.url) : null, h = e && e.health ? String(e.health) : null;
  let health = null;
  if (h && /^https?:\/\//i.test(h)) health = h;
  else if (url) health = h ? url.replace(/\/+$/, '') + '/' + h.replace(/^\/+/, '') : url;
  return { deploy: e && e.deploy ? String(e.deploy) : null, url, health, shallow: !h && !!url };
}

async function main(argv) {
  let name = null, field = null, json = false, dir = '.';
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--json') json = true;
    else if (a === '--field') field = argv[++i];
    else if (a === '--dir') dir = argv[++i];
    else if (a === '-h' || a === '--help') { console.log(fs.readFileSync(fileURLToPath(import.meta.url), 'utf8').split('\n').slice(1).filter((l) => l.startsWith('//')).map((l) => l.slice(3)).join('\n')); return 0; }
    else if (!a.startsWith('-') && !name) name = a;
    else { console.error('env.mjs: unexpected ' + a); return 2; }
  }
  if (!name || (field !== null && !['deploy', 'url', 'health'].includes(field)) || !dir) { console.error('env.mjs: usage: env.mjs <env> [--json | --field deploy|url|health]'); return 2; }
  const { loadConfig } = await import(pathToFileURL(findLib('howl-config.mjs')).href);
  let r;
  try { r = loadConfig(dir); } catch (e) { console.error('env.mjs: ' + e.message); return 1; }
  const envs = (r.config && r.config.envs) || {};
  const e = envs[name];
  const res = resolveEnv(e);
  for (const v of [res.url, res.health]) if (v && !/^https?:\/\/[^\s]+$/i.test(v)) { console.error('env.mjs: url/health must be http(s)://… — got ' + JSON.stringify(v)); return 2; }
  if (field) { if (!e || !res[field]) return 1; console.log(res[field]); return 0; }
  if (json) { console.log(JSON.stringify({ env: name, configured: !!e, config: r.file, ...res })); return e ? 0 : 1; }
  if (!e) { console.log('env: ' + name + ' not configured (configured: ' + (Object.keys(envs).join(', ') || 'none') + (r.file ? '' : '; no .howl/config.yaml') + ')'); return 1; }
  console.log('deploy: ' + (res.deploy || '(none — run detect-deploy.sh, confirm with the user)'));
  console.log('url: ' + (res.url || '(none)'));
  console.log('health: ' + (res.health ? res.health + (res.shallow ? ' (shallow: no health path)' : '') : '(none)'));
  console.log('env: ' + name + (res.url ? ' ok' : ' no url'));
  return 0;
}

function selfCheck() {
  const ok = (c, m) => { if (!c) { console.log('self-check: FAIL — ' + m); process.exit(1); } };
  ok(resolveEnv({ url: 'https://a.example/', health: '/health' }).health === 'https://a.example/health', 'path joined');
  ok(resolveEnv({ url: 'https://a.example', health: 'https://b.example/hz' }).health === 'https://b.example/hz', 'absolute kept');
  ok(resolveEnv({ url: 'https://a.example' }).shallow, 'shallow');
  ok(resolveEnv({ deploy: 'make d' }).health === null, 'no url');
  process.env.HOWLS_LIB = path.dirname(findLib('howl-config.mjs')); // children run from the resolved path
  const d = fs.mkdtempSync(path.join(os.tmpdir(), 'env-mjs-'));
  try {
    fs.mkdirSync(path.join(d, '.howl'));
    fs.writeFileSync(path.join(d, '.howl/config.yaml'), 'envs:\n  test: {deploy: "make deploy-test", url: "https://t.example", health: health}\n  prod:\n    deploy: make deploy-prod\n');
    const me = fileURLToPath(import.meta.url);
    const run = (...a) => spawnSync(process.execPath, [me, ...a], { cwd: d, encoding: 'utf8' });
    let r = run('test');
    ok(r.status === 0 && r.stdout.includes('health: https://t.example/health') && r.stdout.trim().endsWith('env: test ok'), 'test: ' + r.stdout + r.stderr);
    ok(run('test', '--field', 'deploy').stdout.trim() === 'make deploy-test', 'field');
    ok(run('prod', '--field', 'url').status === 1, 'empty field -> 1');
    r = run('prod'); ok(r.status === 0 && r.stdout.trim().endsWith('env: prod no url'), 'no url: ' + r.stdout);
    r = run('qa'); ok(r.status === 1 && r.stdout.includes('configured: test, prod'), 'missing env: ' + r.stdout);
    ok(run().status === 2, 'bad call -> 2');
  } finally { fs.rmSync(d, { recursive: true, force: true }); }
  console.log('self-check: ok (health path/absolute/shallow, CLI env, --field, missing env/url, bad call)');
  return 0;
}

const isMain = process.argv[1] && fs.realpathSync(process.argv[1]) === fs.realpathSync(fileURLToPath(import.meta.url));
if (isMain) process.exit(process.argv[2] === '--self-check' ? selfCheck() : await main(process.argv.slice(2)));
