---
name: prometheus-scenarios
description: Write webship-js scenarios for a Prometheus server in the Webship Workspace from phrases that exist — the Prometheus step pack's steps by area (the query page with an expression, its table and graph, the time range, stacked or not, the series and their values, no data and the server's error; the alerts with their states, filters and details; the status pages with the targets and their health, the service discovery, the rules, the database status, the runtime, flags and configuration; checks through the HTTP API with an expression's value above or below a number, a pool's targets and an alert's state), the traps found on a real server, and three features that pass on a server built with the test setup. Use when writing or fixing a scenario for a server, choosing a step for a metric, an alert or a target, or turning a manual check of a dashboard into a feature.
---

# prometheus-scenarios

Scenarios for a server built with the Prometheus plugin (`bash cmd-prometheus-project.sh <site> --install`, the test
setup of the step pack) in a container-based workspace (DDEV by default), tested with webship-js and
`@webship-js/prometheus-steps` once `bash cmd-tools-testing.sh <site>` set the project up. Every phrase below exists in
the pack or in webship-js; a scenario names no platform.

## No accounts

The server has no accounts: a scenario opens a page, or asks the HTTP API. Never create an account in a suite, and
never call the server's admin API.

## The query page

```gherkin
Given I am on the query page
Given I open the query page with the expression "up"
When I enter the expression "webship_test_temperature_celsius"
When I run the query
When I run the query with the Enter key
When I run the expression "webship_test_queue_depth{job=\"webship-exporter\"}"
When I show the "Graph" view of the query
Then the "Table" view of the query should be shown
Then the query should return 2 series
Then the query should return at least 4 series
Then the query should return no data
Then the query should fail with "parse error"
Then the query result should list the series "up{job=\"self\"}"
Then the query result should not list the series "up{job=\"nowhere\"}"
Then the series "webship_test_queue_depth{queue=\"mail\"}" should show the value "7"
Then the series "webship_test_temperature_celsius{room=\"lab\"}" should show a value below 30
When I set the graph range to "15m"
When I widen the graph range
When I narrow the graph range
Then the graph range should be "30m"
When I show the series stacked
Then the series should be shown unstacked
Then the graph should draw 2 series
Then the link of the query should hold the expression "up"
```

## The alerts

```gherkin
Given I am on the alerts page
Then the alert "WebshipTestQueueTooLong" should be firing
Then the alert "WebshipTestQueueGrowing" should be pending
Then the alert "WebshipTestExporterDown" should be inactive
Then the alert "WebshipTestQueueTooLong" should have 1 active instance
Then the rule group "webship-test-alerts" should count 2 firing alerts
Then the rule group "webship-test-alerts" should come from the file "rules/webship-test.rules.yml"
When I filter the alerts by the state "pending"
When I filter the alerts by "TargetMissing"
Then the alert "WebshipTestQueueGrowing" should be listed
Then the alert "WebshipTestQueueTooLong" should not be listed
When I open the alert "WebshipTestQueueTooLong"
Then the alert "WebshipTestQueueTooLong" should have the label "severity=\"warning\""
Then the alert "WebshipTestQueueTooLong" should have the summary "The mail queue holds"
```

## The status pages

```gherkin
When I choose "Target health" in the Status menu
Given I am on the "Service discovery" status page
Then the "Rule health" status page should be shown
Then the target "127.0.0.1:9101" of the pool "webship-exporter" should be up
Then the target "127.0.0.1:9102" of the pool "webship-missing" should be down
Then the target "127.0.0.1:9102" of the pool "webship-missing" should show the error "connection refused"
Then the target "127.0.0.1:9101" of the pool "webship-file" should have the label "env=\"test\""
Then the pool "webship-missing" should show "0 / 1 up"
When I filter the targets by the health "down"
When I filter the targets by "9101"
Then the pool "self" should not be listed
Then the pool "webship-exporter" should have dropped the target "127.0.0.1:9103"
Then the rule group "webship-test-records" should hold 1 rule
Then the rule "job:webship_test_requests:rate1m" should be healthy
Then the status entry "Configuration Reload" should be "Successful"
Then the database head should hold at least 20 "Number of Series"
Then the database status "Top 10 label names with value count" should list "__name__"
Then the loaded configuration should hold "job_name: webship-exporter"
```

## Checks through the HTTP API

```gherkin
Then the metrics server should be ready
Then the metrics server should be healthy
Then the configuration of the metrics server should have loaded
Then the expression "webship_test_queue_depth{job=\"webship-exporter\", queue=\"mail\"}" should be above 5
Then the expression "count(up)" should be equal to 4
Then the expression "up" should return 4 series
Then the expression "webship_test_queue_depth{queue=\"lost\"}" should return no series
Then the expression "webship_test_build_info" should return a series with the label "version=\"1.0.0\""
When I wait until the expression "job:webship_test_requests:rate1m{job=\"webship-exporter\"}" is above 0
Then the pool "webship-missing" should have 1 target down
Then the server should report the alert "WebshipTestQueueGrowing" as pending
```

## Traps found on a real server

- An alert with `for: 1h` turns from pending to firing after an hour: a test rule that must stay pending needs a longer
  `for` (the test setup's is a year).
- Two jobs that scrape the same target give two series of each metric: select one with its `job` label.
- An inactive alert has no badge on the alerts page; the group's card counts it.
- The graph view has no "Result series" line: the pack counts the lines of its legend.
- A rate needs two scrapes in its window: wait for it before reading it.
- The browser logs the server's 400 for an expression that does not parse: that scenario carries `@js-off`.
- Every page has the same title: the pages are known by their address.

## Examples

Three whole features that pass on a server built with `--install`:

- [`examples/query.feature`](examples/query.feature): an expression, its table, its graph and its time range.
- [`examples/alerts.feature`](examples/alerts.feature): the alerts and their states, a filter and an alert's details.
- [`examples/checks.feature`](examples/checks.feature): the targets and checks through the HTTP API.

Copy them into `tests/features/` of a project of a server built with `--install` and run them:

```bash
bash cmd-tools-testing.sh <site> --run --path tests/features/alerts.feature
```

## The book

For any automated functional testing in this work (a Gherkin feature, a step definition, choosing a
step, a test run and its failures), read the book *Automated Functional Testing Recipes* first.

- **Where.** Use the first that exists: `.claude/automated-functional-testing-recipes/` in the project,
  `~/.claude/automated-functional-testing-recipes/` (installed by webship/webship-js-ai-agent,
  webship/webship-js-skills or webship/ai-agents), or
  https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes
- **How.** Its `README.md` first, then the chapter that matches the task (one file per chapter,
  named by its subject), not the single complete file.
- **Which wins.** The installed webship-js package and the step pack are the source of truth for
  step phrasing. When they differ from the book, follow them and say so.
- **For Prometheus.** Start with `ch07-waiting-dynamic-content.md` (waiting on the server's own signals, never on the clock),
  `ch27-testing-spa.md` (a single-page app) and `ch11-api-testing-recipes.md` (checks through the HTTP API).
