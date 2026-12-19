#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The name of the project: its folder, its DDEV project and its host name.')
parser.add_argument('-i', '--install',
                    action='store_true',
                    default=False,
                    help='Add the test setup of the step pack: a configuration that scrapes the server itself, a tiny made-up exporter and an address where nothing listens, and rules with one alert firing, one pending and one inactive. Without it the server scraping itself only.')
parser.add_argument('-a', '--add-users',
                    action='store_true',
                    default=False,
                    help='Accepted for the Build menu: the server has no accounts, so nothing is added.')
parser.add_argument('-v', '--server-version',
                    default="",
                    help='The release of the server, 3.17.0 (the current one) by default; the step pack is proven on the long-term-support line 3.13.7 too. Example: --server-version 3.13.7')
parser.add_argument('-l', '--launch',
                    action='store_true',
                    default=False,
                    help='Open the server in a browser when it is ready.')
ARGEOF
