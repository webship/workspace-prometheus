/**
 * Prometheus for Webship Workspace: a platform plugin.
 *
 * What the package carries is placed by the installer from the manifest: the builder and the CLI tool in the sites
 * folders, their functions and argparse under core/scripts/plugins/prometheus/ (with the first feature of a server),
 * and its AI items (ai/ in this package) in the folder of their kind: the agents in AI Agents, the skill in AI Skills,
 * the command in AI Commands, the prompts in AI Prompts. The dashboard needs nothing drawn for it: the builder is in
 * the Build list because it is a cmd-*-project.sh, the row menus are the core's, the AI items are listed like any
 * other. What register() adds is what the assistant is told.
 *
 * Everything the dashboard is asked for goes through `api`; this package requires nothing from the dashboard's own
 * files, so it can be installed from npm and removed without a trace.
 */

import type { PluginApi } from '@webship.co/workspace-plugin-api';

/**
 * The plugin's name. A Prometheus server is a DDEV project of type generic: the plugin claims it with
 * .ddev/config.prometheus.yaml, and the core's tools call its functions under prometheus.
 */
export const PLATFORM = 'prometheus';

/** The commands the installer places in every sites folder. */
export const COMMANDS = ['cmd-prometheus-project.sh', 'cmd-tools-prometheus-cli.sh'];

/** The agents the installer places in the AI Agents folder. */
export const AGENTS = ['prometheus-site-builder', 'prometheus-tester'];

/** The skill the installer places in the AI Skills folder (a folder each, with its SKILL.md). */
export const SKILLS = ['prometheus-scenarios'];

/** The slash command the installer places in the AI Commands folder. */
export const AI_COMMANDS = ['prometheus-test'];

/** The prompts the installer places in the AI Prompts folder: each a whole launch command for a new session. */
export const PROMPTS = ['prometheus-build-and-test', 'prometheus-scenarios-for-an-area'];

/** What the assistant is told about Prometheus in this workspace. */
export function assistantContext(): string {
  return [
    'Prometheus (a plugin, @webship.co/workspace-prometheus): a server of the open-source metrics server (its web UI, its HTTP API and its alerting rules) is built with',
    '`bash cmd-prometheus-project.sh <name> --install` from a sites folder (dev, test, sandboxes, demos):',
    'the official release (3.17.0 by default, with `--server-version`; the long-term-support line 3.13.7 works too), checked against the release\'s sha256sums,',
    'served as a daemon of a DDEV project of type generic (no database container; the web container capped at 1 GB) at https://<name>.ddev.site.',
    '`--install` adds the test setup of the step pack @webship-js/prometheus-steps (a configuration that scrapes the server itself, a tiny made-up exporter and an address where nothing listens,',
    'and rules with one alert firing, one pending and one inactive); without it the server scrapes itself only.',
    'The server has no accounts: nobody signs in, and --add-users adds nothing.',
    '`bash cmd-tools-prometheus-cli.sh <name>` says what the server is; `--promtool "<command>"` runs its promtool in the web container,',
    '`--query "<expression>"` asks its HTTP API, `--reload` checks and loads the configuration again, `--restart` starts it again, `--logs` shows its log, `--counts` lists its targets and rules.',
    '`bash cmd-tools-testing.sh <name>` sets up webship-js with the Prometheus step pack; `--run` runs the suite.',
    `For Prometheus work, hand over to the agents ${AGENTS.map((a) => `\`${a}\``).join(' and ')}.`,
    `The plugin also places the skill ${SKILLS.map((a) => `\`${a}\``).join(', ')} (the step pack's phrases, by area) in ai-skills/,`,
    `the command ${AI_COMMANDS.map((a) => `\`/${a} <site>\``).join(', ')} in ai-commands/ and the prompts ${PROMPTS.map((a) => `\`${a}\``).join(' and ')} in ai-prompts/.`,
    'Only the open-source server: never a hosted service or a sign-in to any vendor.',
  ].join(' ');
}

export function register(api: PluginApi): void {
  api.addAssistantContext(assistantContext);
}
