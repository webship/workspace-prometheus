#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The Prometheus project in this workspace.')
parser.add_argument('-p', '--promtool',
                    default="_none_",
                    help='A command of the server\'s promtool in the web container, with its arguments. A value that starts with a dash is joined to the flag with =. Example: --promtool "check config prometheus.yml"')
parser.add_argument('-q', '--query',
                    default="_none_",
                    help='Ask the server for an expression through its HTTP API and print the answer. Example: --query "up == 0"')
parser.add_argument('--reload',
                    action='store_true',
                    default=False,
                    help='Check the configuration, then load it and the rules again without a restart.')
parser.add_argument('-r', '--restart',
                    action='store_true',
                    default=False,
                    help='Start the server (and the made-up exporter of the test setup) again.')
parser.add_argument('--logs',
                    action='store_true',
                    default=False,
                    help='Show the end of the web container\'s log.')
parser.add_argument('--counts',
                    action='store_true',
                    default=False,
                    help='Say what the server holds (its targets and their health, its rules and their states), to compare test runs.')
ARGEOF
