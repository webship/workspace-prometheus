import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import path from 'path';
import { spawnSync } from 'child_process';

import { register, assistantContext, PLATFORM, COMMANDS, AGENTS } from '../src/index';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const read = (f: string) => fs.readFileSync(path.join(PKG, f), 'utf8');
const manifest = JSON.parse(read('package.json')).workspacePlugin;

test('the manifest names the platform, and every file it names ships', () => {
  assert.strictEqual(manifest.name, PLATFORM);
  const named = [...manifest.commands.files, ...manifest.scripts.functions, ...manifest.scripts.args, ...manifest.scripts.machine,
    ...manifest.ai.agents, ...manifest.ai.skills, ...manifest.ai.commands, ...manifest.ai.prompts, ...manifest.features];
  for (const f of named) assert.ok(fs.existsSync(path.join(PKG, f)), `${f} is in the package`);
  assert.deepStrictEqual(manifest.commands.files.map((f: string) => path.basename(f)), COMMANDS);
  assert.deepStrictEqual(manifest.ai.agents.map((f: string) => path.basename(f, '.md')), AGENTS);
  assert.deepStrictEqual(manifest.commands.types, ['sites'], 'the commands go to sites folders only');
  const files: string[] = JSON.parse(read('package.json')).files;
  for (const f of named) assert.ok(files.includes(f.split('/')[0]), `${f} is published with the package`);
  // The machine files land side by side in core/scripts/plugins/prometheus/: no two may share a name.
  const names = manifest.scripts.machine.map((f: string) => path.basename(f));
  assert.strictEqual(new Set(names).size, names.length, 'the machine files have names of their own');
  assert.deepStrictEqual(names, ['site.feature'], 'the first feature of a server goes beside the functions');
});

test('every command finds the workspace by itself, names its folder, and sources its args from where the installer puts them', () => {
  for (const f of manifest.commands.files) {
    const src = read(f);
    assert.match(src, /^#!\/usr\/bin\/env bash/, `${f} is a bash script`);
    assert.match(src, /WORKSPACE_SCRIPTS="\$\{WORKSPACE_SCRIPTS:-\$\(cd "\$\(dirname "\$\{BASH_SOURCE\[0\]\}"\)\/\.\.\/core\/scripts" && pwd\)\}"/, `${f} locates the tooling from its own path`);
    assert.match(src, /workspace\.__WORKSPACE__\.settings\.yml/, `${f} loads the settings of the folder it is installed into`);
    assert.match(src, /source \$\{WORKSPACE_SCRIPTS\}\/plugins\/prometheus\/args\/arg-[a-z-]+\.sh \|\| exit 1 ;/, `${f} reads its arguments from the plugin's args`);
    assert.match(src, /^distribution_name="prometheus";$/m, `${f}: the user list of the core's tools is prometheus`);
    const last = src.trim().split('\n').pop() as string;
    assert.match(read('scripts/functions/fun-prometheus.sh'), new RegExp(`^function ${last.replace(/ ;$/, '')}\\(\\)`, 'm'), `${f} ends by calling a function the plugin defines`);
  }
  assert.match(read('commands/cmd-prometheus-project.sh'), /^# workspace-name: Prometheus/m, 'the builder carries the name the Build list shows');
  assert.doesNotMatch(read('commands/cmd-tools-prometheus-cli.sh'), /^# workspace-name:/m, 'a tool is not a builder');
});

test('every shell script parses', () => {
  for (const f of [...manifest.commands.files, ...manifest.scripts.functions, ...manifest.scripts.args]) {
    const r = spawnSync('bash', ['-n', path.join(PKG, f)], { encoding: 'utf8' });
    assert.strictEqual(r.status, 0, `${f}: ${r.stderr}`);
  }
});

test('the claim file is the plugin\'s own name, and is a real overlay of the container tool: the server as a daemon', () => {
  const src = read('scripts/functions/fun-prometheus.sh');
  assert.match(src, /\.ddev\/config\.prometheus\.yaml/, 'the file the core reads as the plugin\'s claim (#490): config.<plugin>.yaml');
  assert.match(src, /^web_extra_exposed_ports:\n  - name: prometheus\n    container_port: \$\{PROMETHEUS_PORT\}$/m, 'the router sends the address to the server');
  assert.match(src, /^web_extra_daemons:\n  - name: prometheus\n/m, 'the server runs as a daemon of the web container');
  assert.match(src, /^  - name: exporter\n    command: "node \/var\/www\/html\/exporter\/exporter\.mjs"$/m, 'with the test setup, the made-up exporter is a second daemon');
  assert.match(src, /^  - PROMETHEUS_RELEASE=\$\{release\}$/m, 'the web container is told the release');
  assert.match(src, /mem_limit: 1g/, 'the web container has a memory cap');
  assert.match(src, /^function set_prometheus_users\(\) \{/m, 'the claim names a plugin with a user list: set_<plugin>_users');
});

test('the functions carry the names the core\'s tools look for, and build the server the way the step pack proved', () => {
  const src = read('scripts/functions/fun-prometheus.sh');
  for (const fn of ['set_prometheus_users', 'add_prometheus_users', 'cancel_prometheus_users', 'testing_configure_prometheus', 'prometheus_build', 'prometheus_cli_tool']) {
    assert.match(src, new RegExp(`^function ${fn}\\(\\) \\{`, 'm'), `${fn} is defined`);
  }
  assert.match(src, /--project-type=generic --webserver-type=generic --docroot=""/, 'a generic project (DDEV has no type for the server)');
  assert.match(src, /--omit-containers=db/, 'no database container');
  assert.match(src, /--nodejs-version=\$\(ddev_nodejs_version\)/, 'the project carries the Node.js of the workspace rule');
  assert.match(src, /readonly PROMETHEUS_DEFAULT_RELEASE='3\.17\.0';/, 'the current release');
  assert.match(src, /grep \\" \\\$tgz\\\$\\" sha256sums\.txt \| sha256sum -c -/, 'the release is checked against its sha256sums');
  assert.match(src, /exec bin\/prometheus --config\.file=prometheus\.yml --storage\.tsdb\.path=data --storage\.tsdb\.retention\.time=1d/, 'the server with its configuration, its data kept a day');
  assert.match(src, /npm pack --silent '\$\{PROMETHEUS_STEPS_PACKAGE\}@\$\{PROMETHEUS_STEPS_VERSION\}'/, 'the test setup comes from the step pack at its release line');
  assert.match(src, /supervisorctl signal HUP webextradaemons:prometheus/, 'a reload is a SIGHUP to the server, no restart');
  assert.match(src, /bin\/promtool check config prometheus\.yml/, 'the configuration is checked before a reload');
  assert.doesNotMatch(src, /ddev stop -y/, 'ddev stop takes no -y');
});

test('the help of --promtool says how to give options alone, and shows a command', () => {
  assert.match(read('scripts/args/arg-prometheus-cli.sh'), /A value that starts with a dash is joined to the flag with =\. Example: --promtool "check config prometheus\.yml"/);
  assert.ok(read('README.md').includes('--promtool "check config prometheus.yml"'), 'the README shows it');
  assert.ok(read('ai/agents/prometheus-site-builder.md').includes('--promtool "check config prometheus.yml"'), 'the site-builder agent shows it');
});

test('each agent is a definition the AI Agents folder can list: named after its file, described, on the fable model', () => {
  for (const f of manifest.ai.agents) {
    const src = read(f);
    const head = src.split('\n---\n')[0];
    assert.match(head, /^---\n/, `${f} opens with frontmatter`);
    assert.match(head, new RegExp(`^name: ${path.basename(f, '.md')}$`, 'm'));
    assert.match(head, /^description: .{80,}$/m, `${f} says when to use it`);
    assert.match(head, /^model: fable$/m);
    assert.match(head, /^tools:\n(  - \S+\n?)+/m);
    assert.match(src, /cmd-tools-testing\.sh|cmd-prometheus-project\.sh/, `${f} names the plugin's commands`);
  }
  const tester = read('ai/agents/prometheus-tester.md');
  assert.match(tester, /Never create or delete an account in a suite/);
  assert.match(tester, /No platform name in a step phrase/);
  assert.match(tester, /Playwright MCP browser first/);
});

test('register() adds the assistant context and nothing else', () => {
  const calls: string[] = [];
  const api: any = { name: 'prometheus', addAssistantContext: (fn: () => string) => calls.push(fn()) };
  register(api);
  assert.strictEqual(calls.length, 1);
  assert.strictEqual(calls[0], assistantContext());
  for (const c of COMMANDS) assert.ok(calls[0].includes(c), `the assistant is told about ${c}`);
  for (const a of AGENTS) assert.ok(calls[0].includes(a), `the assistant is told about ${a}`);
});

test('the docs say container-based, name only what ships, and carry no personal value', () => {
  const docs = ['README.md', ...manifest.ai.agents, 'scripts/functions/fun-prometheus.sh'];
  for (const f of docs) {
    const src = read(f);
    assert.doesNotMatch(src, /DDEV-only/i, `${f}: the workspace is container-based, DDEV by default`);
    assert.doesNotMatch(src, /\/home\/(?!YOUR_USER)[a-z]/, `${f} carries no personal path`);
    const mails = src.match(/[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[a-z]{2,}/g) || [];
    for (const m of mails) assert.match(m, /@example\.(com|org)$/, `${f}: ${m} is not an example address`);
  }
  for (const c of COMMANDS) assert.ok(read('README.md').includes(c), `the README lists ${c}`);
});
