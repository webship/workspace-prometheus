#!/usr/bin/env bash

# workspace-name: Prometheus (the metrics server, with the test setup)

# Installed by the Prometheus plugin (plugins.sh --install prometheus); __WORKSPACE__ is the workspace it was installed into.
#
# Build a Prometheus server, the open-source metrics server (its web UI, its HTTP API, its alerting rules), in
# containers: the official release, checked against the release's sha256sums, served from a generic project at
# https://<name>.ddev.site with its data in files of its own. With --install the test setup of the step pack (a
# configuration that scrapes the server itself, a tiny made-up exporter and an address where nothing listens; rules
# with one alert firing, one pending and one inactive). The server has no accounts.

# Bootstrap.
# Find the workspace tooling from this script, so a fresh clone needs no setup.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

# Distribution.
distribution_name="prometheus";
distribution_title="Prometheus";
distribution_webroot="";

ARGPARSE_DESCRIPTION="Build a ${distribution_title} project in __WORKSPACE__"
# The args file comes with the plugin: core/scripts/plugins/prometheus/ is where plugins.sh --install puts it.
source ${WORKSPACE_SCRIPTS}/plugins/prometheus/args/arg-prometheus.sh || exit 1 ;

shift $#;

prometheus_build ;
