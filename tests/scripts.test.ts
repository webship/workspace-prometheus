import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const FUNCTIONS = path.join(PKG, 'scripts', 'functions', 'fun-prometheus.sh');

// The cucumber.js webship-js scaffolds, as far as the testing hook reads it.
const SCAFFOLD = `module.exports = {
  default: {
    requireModule: ['tsx/cjs'],
    require: [
      'node_modules/webship-js/tests/step-definitions/**/*.js',          // Webship-js core step definitions.
      'tests/step-definitions/**/*.js',                                  // Your custom step definitions.
    ],
    paths: ['tests/features/**/*.feature'],
    worldParameters: {
      launchUrl: process.env.LAUNCH_URL || 'http://localhost:8080',
    },
  },
};
`;

/**
 * A project folder with the testing stack scaffolded, and the tooling folder the installer would have filled. A server
 * of this plugin has the builder's .ddev/config.prometheus.yaml and its serve script; `installed` says whether it was
 * built with --install (the test setup's made-up exporter and site script).
 */
function project(kind: 'prometheus' | 'drupal', installed = true) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'prometheus-plugin-'));
  const dir = path.join(root, 'dev', 'site1');
  fs.mkdirSync(path.join(dir, '.ddev'), { recursive: true });
  fs.writeFileSync(path.join(dir, '.ddev', 'config.yaml'), `name: site1\ntype: ${kind === 'drupal' ? 'drupal11' : 'generic'}\n`);
  if (kind === 'prometheus') {
    fs.writeFileSync(path.join(dir, '.ddev', 'config.prometheus.yaml'), 'web_environment:\n  - PROMETHEUS_RELEASE=3.17.0\n');
    fs.writeFileSync(path.join(dir, '.ddev', 'prometheus-serve.sh'), '#!/usr/bin/env bash\n');
    if (installed) {
      fs.mkdirSync(path.join(dir, 'exporter'), { recursive: true });
      fs.mkdirSync(path.join(dir, 'bin'), { recursive: true });
      fs.writeFileSync(path.join(dir, 'exporter', 'exporter.mjs'), '');
      fs.writeFileSync(path.join(dir, 'bin', 'site.mjs'), '');
    }
  }
  fs.writeFileSync(path.join(dir, 'cucumber.js'), SCAFFOLD);
  fs.writeFileSync(path.join(dir, 'package.json'), JSON.stringify({ name: 'site1', devDependencies: { 'webship-js': '^2.0.21' } }, null, 2));
  const scripts = path.join(root, 'core', 'scripts');
  const plugin = path.join(scripts, 'plugins', 'prometheus');
  fs.mkdirSync(plugin, { recursive: true });
  fs.copyFileSync(path.join(PKG, 'testing/site.feature'), path.join(plugin, 'site.feature'));
  return { root, dir, scripts };
}

/** Run bash with the plugin's functions sourced and `ddev` replaced by a recorder of its command lines. */
function bash(script: string, env: Record<string, string> = {}) {
  const fake = [
    'ddev() {',
    '  echo "ddev $*" >> "${DDEV_LOG:-/dev/null}" ;',
    '  if [ ! -t 0 ] ; then cat > /dev/null ; fi ;',
    '  return 0 ;',
    '}',
  ].join('\n');
  return spawnSync('bash', ['-c', `${fake}\nsource ${FUNCTIONS}\n${script}`], { encoding: 'utf8', env: { ...process.env, ...env } });
}

test('a server has no accounts: the list is empty, and the core\'s tools add and remove nothing', () => {
  const p = project('prometheus');
  const log = path.join(p.root, 'ddev.log');
  const env = { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1', DDEV_LOG: log };
  const list = bash('users=(x) ; set_prometheus_users ; echo "${#users[@]}"', env);
  assert.strictEqual(list.status, 0, list.stderr);
  assert.strictEqual(list.stdout.trim(), '0', 'the list is empty');
  const add = bash('set_prometheus_users ; add_prometheus_users', env);
  assert.strictEqual(add.status, 0, add.stderr);
  assert.match(add.stdout, /has no accounts: nobody signs in, so there is nothing to add/);
  const cancel = bash('set_prometheus_users ; distribution_name=prometheus ; declare -f cancel_${distribution_name}_users > /dev/null && cancel_${distribution_name}_users', env);
  assert.strictEqual(cancel.status, 0, cancel.stderr);
  assert.match(cancel.stdout, /nothing to remove/);
  assert.ok(!fs.existsSync(log), 'nothing ran in the container');
});

test('the builder refuses a release that is not one and a bad name, before it changes anything', () => {
  const p = project('prometheus');
  const env = { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', DDEV_LOG: path.join(p.root, 'ddev.log') };
  const fn = 'trim_project_name() { : ; } ; drop_database() { echo dropped ; } ; ddev_nodejs_version() { echo 24 ; } ; ddev_up() { : ; } ;';
  const tag = bash(`${fn} prometheus_build`, { ...env, PROJECT_NAME: 'site2', SERVER_VERSION: 'latest' });
  assert.notStrictEqual(tag.status, 0);
  assert.match(tag.stdout, /takes a release of the server such as 3\.17\.0/);
  const name = bash(`${fn} prometheus_build`, { ...env, PROJECT_NAME: 'My_Site' });
  assert.notStrictEqual(name.status, 0);
  assert.match(name.stdout, /must be small letters, digits and dashes/);
  for (const r of [tag, name]) assert.doesNotMatch(r.stdout, /dropped/, 'nothing was dropped');
});

test('the container overlay serves the server, and with the test setup the made-up exporter too', () => {
  for (const installed of ['yes', 'no']) {
    const p = project('prometheus', false);
    const r = bash(`prometheus_write_ddev_config "${p.dir}" 3.17.0 ${installed}`);
    assert.strictEqual(r.status, 0, r.stderr);
    const config = fs.readFileSync(path.join(p.dir, '.ddev', 'config.prometheus.yaml'), 'utf8');
    assert.match(config, /- name: prometheus\n    command: "bash \/var\/www\/html\/\.ddev\/prometheus-serve\.sh"/);
    if (installed === 'yes') assert.match(config, /- name: exporter\n/);
    else assert.doesNotMatch(config, /- name: exporter\n/);
    assert.match(config, /PROMETHEUS_RELEASE=3\.17\.0/);
    const serve = fs.readFileSync(path.join(p.dir, '.ddev', 'prometheus-serve.sh'), 'utf8');
    assert.match(serve, /exec bin\/prometheus --config\.file=prometheus\.yml/);
    const r2 = spawnSync('bash', ['-n', path.join(p.dir, '.ddev', 'prometheus-serve.sh')], { encoding: 'utf8' });
    assert.strictEqual(r2.status, 0, r2.stderr);
  }
});

test('a server built without --install scrapes itself', () => {
  const p = project('prometheus', false);
  const r = bash(`prometheus_write_plain_config "${p.dir}"`);
  assert.strictEqual(r.status, 0, r.stderr);
  assert.match(fs.readFileSync(path.join(p.dir, 'prometheus.yml'), 'utf8'), /job_name: self\n    static_configs:\n      - targets: \['127\.0\.0\.1:9090'\]/);
});

test('the testing hook adds the pack, the tags, an empty users registry and the address, once', () => {
  const p = project('prometheus');
  const env = { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1' };
  const first = bash(`testing_configure_prometheus "${p.dir}"`, env);
  assert.strictEqual(first.status, 0, first.stderr + first.stdout);
  const pkg = JSON.parse(fs.readFileSync(path.join(p.dir, 'package.json'), 'utf8'));
  assert.strictEqual(pkg.devDependencies['@webship-js/prometheus-steps'], '^2.0.0');
  const cucumber = fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8');
  assert.match(cucumber, /'node_modules\/webship-js\/tests\/step-definitions\/\*\*\/\*\.js',.*\n\s+'node_modules\/@webship-js\/prometheus-steps\/tests\/step-definitions\/\*\*\/\*\.js',/, 'the pack after webship-js');
  assert.match(cucumber, /tags: process\.env\.CUCUMBER_TAGS \|\| 'not @wip and not @must-fail',/, 'the must-fail assertions are out of a normal run');
  assert.match(cucumber, /users: \{\},/, 'an empty users registry');
  assert.match(cucumber, /process\.env\.LAUNCH_URL \|\| 'https:\/\/site1\.ddev\.site'/, 'the address of the server');
  const feature = fs.readFileSync(path.join(p.dir, 'tests', 'features', 'site.feature'), 'utf8');
  assert.match(feature, /Given I am on the query page/, 'a first feature');
  // A second run adds nothing and resets nothing.
  const again = bash(`testing_configure_prometheus "${p.dir}"`, env);
  assert.strictEqual(again.status, 0, again.stderr);
  assert.strictEqual(fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8'), cucumber, 'the second run changes nothing in cucumber.js');
});

test('a server built without --install: the hook says its first feature needs the test setup', () => {
  const p = project('prometheus', false);
  const r = bash(`testing_configure_prometheus "${p.dir}"`, { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1' });
  assert.strictEqual(r.status, 0, r.stderr);
  assert.match(r.stdout, /built without --install/);
});

test('the testing hook leaves a project of another platform alone', () => {
  const p = project('drupal');
  const r = bash(`testing_configure_prometheus "${p.dir}"`, { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1' });
  assert.strictEqual(r.status, 0, r.stderr);
  assert.strictEqual(fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8'), SCAFFOLD);
  assert.strictEqual(r.stdout, '');
});
