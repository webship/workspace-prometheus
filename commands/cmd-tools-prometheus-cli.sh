#!/usr/bin/env bash

# Installed by the Prometheus plugin (plugins.sh --install prometheus); __WORKSPACE__ is the workspace it was installed into.
#
# The tools of a Prometheus server of this workspace, in its container: what the server is, a command of its promtool,
# a query, a reload of its configuration, a restart, the log, and what it holds.

# Bootstrap.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

distribution_name="prometheus";

ARGPARSE_DESCRIPTION="The tools of a Prometheus server of __WORKSPACE__: status, promtool, a query, the reload, the log, the counts"
source ${WORKSPACE_SCRIPTS}/plugins/prometheus/args/arg-prometheus-cli.sh || exit 1 ;

shift $#;

prometheus_cli_tool ;
