# @webship.co/workspace-prometheus

<!-- links:start -->
**Links:** [npm](https://www.npmjs.com/package/@webship.co/workspace-prometheus) · [GitHub](https://github.com/webship/workspace-prometheus) · [Issues](https://github.com/webship/workspace-prometheus/issues) · [Releases](https://github.com/webship/workspace-prometheus/releases) · [Webship Workspace](https://webship.co/docs/webship-workspace/1.0.x)
<!-- links:end -->

Prometheus for the [Webship Workspace](https://github.com/webship/workspace) dashboard: a builder that makes a real
Prometheus server in containers (the open-source metrics server from its official release, checked against the
release's sha256sums, and the test setup of the step pack: a configuration that scrapes the server itself, a tiny
made-up exporter and an address where nothing listens, and rules with one alert firing, one pending and one inactive),
a tool that runs promtool, a query, a reload, a restart, the log and the counts on a server, the
[Prometheus step pack](https://github.com/webship/prometheus-steps) wired into the workspace's testing setup, and its
AI items (two agents, a skill, a command and two prompts), each listed in the workspace folder of its kind.

The workspace is container-based (DDEV by default): a server is a row like any other, so the row menus the core draws
(start, stop, launch, clone, remove, tests) work on it unchanged. The plugin claims its servers with a file of its own
(`.ddev/config.prometheus.yaml`), so the Tests menu of the row asks the plugin for its test users, and a server has
none (see [No accounts](#no-accounts)).

It is made from the reference platform plugin, `@webship.co/workspace-wordpress`, and runs its server the way the
workspace's other single-binary plugins run their apps: a generic project whose web container serves the release as a
daemon.

## Install

```bash
cd ~/workspace
bash core/scripts/plugins.sh --require @webship.co/workspace-prometheus --with-needs   # npm install into the dashboard
bash core/scripts/plugins.sh --activate prometheus --with-needs                        # plugins.prometheus in settings.yml
bash core/scripts/plugins.sh --install prometheus                                      # commands, functions, args, AI items
bash core/scripts/plugins.sh --configure prometheus                                    # nothing to configure: it has no settings file
```

Or the same steps with the core's command line, from the workspace: `webship-workspace plugin require prometheus --with-needs`, then `plugin activate`, `plugin install` (and `plugin configure`) with the same name.

The same four steps are buttons on the dashboard's **Settings → Plugins** page. `--install` is idempotent.
`--uninstall` removes what it placed; an AI item you edited stays. `--remove prometheus` then takes the package out of
the dashboard.

Everything the plugin carries lands in the folder it belongs to, when that folder is an active workspace folder:

| What | Lands in |
| --- | --- |
| `cmd-prometheus-project.sh`, `cmd-tools-prometheus-cli.sh` | every active sites folder: `dev/`, `test/`, `sandboxes/`, `demos/` |
| The agents `prometheus-site-builder`, `prometheus-tester` | `ai-agents/` |
| The skill `prometheus-scenarios` | `ai-skills/` |
| The command `/prometheus-test` | `ai-commands/` |
| The prompts `prometheus-build-and-test`, `prometheus-scenarios-for-an-area` | `ai-prompts/` |

There they are listed like any other item of the folder, and installed into Claude Code from there.

## What it needs

A workspace starts empty, so the manifest says what else this plugin needs (`needs`):

- one sites folder, for the builder and the tool: `dev`, `test`, `sandboxes`, `demos` (`dev` is the one added when none is there). The folder also carries `cmd-tools-testing.sh` and the Users tools this plugin's hooks answer to.
- `ai-agents`, `ai-skills`, `ai-commands` and `ai-prompts`: the AI folders its agents, its skill, its command and its prompts are placed in.

`--require` says so, `--activate` and `--install` stop until the workspace has them, and `--with-needs` adds what is missing first:

```bash
bash core/scripts/plugins.sh --activate prometheus --with-needs   # dev and the four AI folders are required, activated and installed first
bash core/scripts/plugins.sh --install prometheus
```

Everything the builder runs for a server runs in containers, through the container tool the workspace already
needs: the download of the release (checked against its sha256sums), npm (which fetches the test setup from the step
pack's package), the server, its promtool and the made-up exporter run in the web container. The plugin asks for no
command of its own on the machine. Its servers run on DDEV, the workspace's default runtime; the builder does not offer
the other runtimes of the workspace yet.

A server is one web container with Node.js 24 (for the made-up exporter), capped at 1 GB (the server takes about
150 MB), and no database container.

## What the package holds

| Path | What it is |
| --- | --- |
| `commands/cmd-prometheus-project.sh` | The builder, in the Build list as **Prometheus (the metrics server, with the test setup)**, installed into every sites folder |
| `commands/cmd-tools-prometheus-cli.sh` | The run of a server: what it is, its promtool, a query, a reload, a restart, its log, what it holds |
| `scripts/functions/fun-prometheus.sh` | The bash functions behind both, sourced by bootstrap once installed; the names the core's tools look for (`set_prometheus_users`, `add_prometheus_users`, `cancel_prometheus_users`, `testing_configure_prometheus`) |
| `scripts/args/arg-prometheus.sh`, `arg-prometheus-cli.sh` | Their argparse; the Build form draws the builder's flags from the first |
| `testing/site.feature` | The first feature a server gets when testing is set up |
| `ai/agents/prometheus-site-builder.md` | The agent that builds and maintains servers with these commands |
| `ai/agents/prometheus-tester.md` | The agent that writes and runs scenarios with the Prometheus step pack |
| `ai/skills/prometheus-scenarios/` | The skill: the step pack's phrases by area, the traps found on a real server, three example features |
| `ai/commands/prometheus-test.md` | The slash command `/prometheus-test <site>`: set up, match every step, run, report |
| `ai/prompts/prometheus-build-and-test.md`, `prometheus-scenarios-for-an-area.md` | Two prompts: whole launch commands for a new session |
| `src/index.ts` | `register(api)`: what the assistant is told about Prometheus here |
| `features/prometheus.feature` | Scenarios for the dashboard's own browser suite |

The test setup itself (`site/` of `@webship-js/prometheus-steps`) is not copied here: the builder takes it from the
step pack's package at the release line it pins (`^2.0.0`), so the server the workspace builds is the one the pack's
CI proves. `PROMETHEUS_STEPS_SOURCE=<a package tarball or a checkout of the pack>` takes it from there instead.

The `workspacePlugin` block in `package.json` is the manifest the installer reads.

## What is different from a CMS

A metrics server ships no content and has no accounts, and DDEV has no project type for it. The plugin keeps the shape
of the reference and changes only this:

| | WordPress (the reference) | Prometheus |
| --- | --- | --- |
| Project | `--project-type=wordpress` | `--project-type=generic --webserver-type=generic`, no database container |
| Recognised by | The DDEV project type | The file `.ddev/config.prometheus.yaml`: the server (and with `--install` the made-up exporter) as daemons of the web container, the router's port, the release, and the plugin's claim on the project |
| Getting the code | `wp core download` | The official release for the container's architecture, checked against its sha256sums (only `prometheus` and `promtool` are kept) |
| Install | `wp core install` | The configuration: the test setup of the step pack with `--install`, else the server scraping itself |
| Database | MariaDB | None: the server keeps its data in `data/` (a day) |
| Accounts | WP-CLI | None: the server has no accounts |
| Removing it | `ddev delete` | The same |
| Tests menu of the row | Reads the project type | The plugin's claim: the core asks the plugin's list (`prometheus`), which is empty |

No public domain and no account anywhere: the server answers at `https://<name>.ddev.site` through the container
tool's router. Prometheus is under the Apache-2.0 licence.

## No accounts

The server has no accounts: nobody signs in. `set_prometheus_users` gives an empty list, so **Add the test users** and
**Cancel the test users** of the row's Tests menu (and `bash cmd-tools-add-users.sh prometheussite prometheus`) say so and
change nothing. `--add-users` of the builder is accepted for the Build form and adds nothing.

## The commands

Run them from a sites folder. `--help` is safe on both.

### Build a server

```bash
cd ~/workspace/dev
bash cmd-prometheus-project.sh prometheussite --install                              # the current release, 3.17.0, with the test setup
bash cmd-prometheus-project.sh prometheussite --server-version 3.13.7 --install      # the long-term-support line
bash cmd-prometheus-project.sh prometheusbare                                        # the server scraping itself: add your jobs
```

| Flag | What it does |
| --- | --- |
| `--install` | The test setup of the step pack: `prometheus.yml` with four jobs (the server itself, the made-up exporter with a second address dropped by relabelling, the exporter from a file of targets, an address where nothing listens), the rules (an alert that fires, one pending for a year, one inactive, one on the missing target, a recording rule), and the made-up exporter as a second daemon. Without it the server scraping itself |
| `--server-version <X.Y.Z>` | The release of the server, `3.17.0` (the current one) by default; the step pack is proven on the long-term-support line `3.13.7` too |
| `--add-users` | Accepted, and adds nothing: the server has no accounts |
| `--launch` | Open the server when it is ready |

The server answers at `https://prometheussite.ddev.site`. A project of the same name is deleted first. A build takes
under a minute (the download of the release, about 120 MB).

### Work on a server

```bash
bash cmd-tools-prometheus-cli.sh prometheussite                                             # release, address, ready, what it holds
bash cmd-tools-prometheus-cli.sh prometheussite --promtool "check config prometheus.yml"    # promtool in the web container
bash cmd-tools-prometheus-cli.sh prometheussite --query "up == 0"                           # an expression through the HTTP API
bash cmd-tools-prometheus-cli.sh prometheussite --reload                                    # check the configuration, then load it and the rules again
bash cmd-tools-prometheus-cli.sh prometheussite --restart                                   # the server (and the exporter) started again
bash cmd-tools-prometheus-cli.sh prometheussite --logs                                      # the end of the web container's log
bash cmd-tools-prometheus-cli.sh prometheussite --counts                                    # its targets and rules, to compare test runs
```

A value of `--promtool` that starts with a dash is joined to the flag with `=`, or the tool takes it for an option of
its own.

### Test a server

```bash
bash cmd-tools-testing.sh prometheussite                  # webship-js, the step pack, the address, a first feature
bash cmd-tools-testing.sh prometheussite --run            # run the suite in the container
bash cmd-tools-testing.sh prometheussite --run --path tests/features/site.feature
```

`cmd-tools-testing.sh` is the workspace's own. For a server it also adds `@webship-js/prometheus-steps` to
`package.json`, lists its step definitions in `cucumber.js` after webship-js's own, writes an empty users registry,
the tags that keep the pack's assertions that must fail out of a normal run, and the server's address in place of the
starter's `http://localhost:8080`. It places `tests/features/site.feature` when the project has none.
Run it again and it adds what is missing and keeps what you changed.

A scenario of your own reads like this one, from the step pack's phrases (the skill `prometheus-scenarios` lists them
by area):

```gherkin
Feature: The mail queue
  Scenario: The queue is too long and the alert fires
    Given I am on the query page
    When I run the expression "webship_test_queue_depth{job=\"webship-exporter\", queue=\"mail\"}"
    Then the query should return 1 series
    And the series "webship_test_queue_depth{queue=\"mail\"}" should show a value above 5
    Given I am on the alerts page
    Then the alert "WebshipTestQueueTooLong" should be firing
    And the expression "webship_test_queue_depth{job=\"webship-exporter\", queue=\"mail\"}" should be above 5
```

`tests/features/site.feature` and the features of the step pack pass on a server built with `--install`.

## The AI items

`ai/` in the package holds one folder per kind, the manifest's `ai` block names each item, and `--install` places
it in the workspace folder of that kind.

| Kind | Item | Use it to |
| --- | --- | --- |
| Agent | `prometheus-site-builder` | Build, maintain or remove a server with the commands above, in containers only |
| Agent | `prometheus-tester` | Set the testing stack up, look at the server in the Playwright MCP browser first, write scenarios from the pack's steps and run them; it never writes a platform name into a step phrase |
| Skill | `prometheus-scenarios` | Write a scenario from phrases that exist: the pack's steps by area, the traps found on a real server, and three features that pass on a server with the test setup |
| Command | `/prometheus-test <site> [feature or @tag]` | Run the suite of a server from inside a session: set up when missing, match every step, run, report what failed and why |
| Prompt | `prometheus-build-and-test` | Start a session that builds a server, says what it is, sets the testing stack up and runs the first feature |
| Prompt | `prometheus-scenarios-for-an-area` | Start a session that writes and runs the scenarios of one area of a server |

After `--install` each is in its folder on the dashboard. **Install** there puts an agent, a skill or a command
into Claude Code (`~/.claude/agents`, `~/.claude/skills`, `~/.claude/commands`), or from the command line:

```bash
cd ~/workspace/ai-agents   && bash cmd-tools-ai-items.sh prometheus-tester --install
cd ~/workspace/ai-skills   && bash cmd-tools-ai-items.sh prometheus-scenarios --install
cd ~/workspace/ai-commands && bash cmd-tools-ai-items.sh prometheus-test --install
```

A prompt is not installed: it is the whole `claude …` launch command of a new session, and the dashboard's
**New screen** form lists it as a template. By hand, fill the placeholders in and run the command of the file from
the folder it names.

The items are written for any AI CLI, with Claude Code as the default shape: the frontmatter and the file layout
are Claude Code's, the body of each item is plain Markdown that names no tool or feature of one CLI, a command says
in words what its arguments are, and the text between the triple quotes of a prompt can be given to another AI CLI
as it is.

Every step phrase the items show is checked against the definitions of the step pack and of webship-js
(`tests/fixtures/step-definitions.txt`), and every command and flag against the plugin's own.

## Develop it

```bash
npm install     # builds dist/ (TypeScript)
npm run lint
npm test        # the manifest, the commands, the AI items, the functions against a scaffolded project
```

CI runs the same on Node.js 24 and 26, parses every shell script, and runs the plugin's `features/prometheus.feature`
against a dashboard with this plugin installed (`webship/workspace/.github/workflows/plugin-browser-suite.yml`).

## Languages

The strings this plugin draws are in `i18n/en.json`, written from the sources by the core's extractor, and translated in `i18n/ar.json`, which the manifest's `translations` ships. On a dashboard drawn in Arabic the plugin's menus, pages and settings labels are in Arabic; an older dashboard shows the English text.

After changing a text a person reads, run `WORKSPACE_APP=<core>/core/workspace-app npm run i18n` and add its translation to each catalog: `npm test` fails on a string that is not in the catalogs.

## Sponsor

Webship-js, its step packs, Webship Workspace and its plugins are free and open source. If they help your team, please [sponsor Webship](https://webship.co/sponsor). Sponsorship keeps them working with every new release of the platforms they test.
