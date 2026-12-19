#!/usr/bin/env bash

# Prometheus for the Webship Workspace: run the open-source metrics server (its official release,
# checked against the release's sha256sums) in a container, add the test setup of the step pack (a
# configuration that scrapes the server itself, a tiny made-up exporter and an address where nothing
# listens; rules with one alert firing, one pending and one inactive), run its own tools, and wire its
# step pack into the testing setup.
#
# Placed by `plugins.sh --install prometheus` in core/scripts/plugins/prometheus/functions/, where
# bootstrap sources it after the core's own functions. Everything runs in the project's container
# (DDEV by default), never on the host: the server is bin/prometheus (and its bin/promtool), its
# configuration prometheus.yml, its data data/; the web container runs it as a daemon on port 9090
# (and the made-up exporter of the test setup on port 9101). The router sends the project's address
# to the server.
#
# DDEV has no project type for Prometheus, so a Prometheus project is recognised by a file
# (.ddev/config.prometheus.yaml, written by the builder), and four names are the ones the core's tools
# look for:
#   set_prometheus_users          the default accounts: none        (cmd-tools-add-users.sh <project> prometheus)
#   add_prometheus_users          says there are none               (the same tool, and --add-users of the builder)
#   cancel_prometheus_users       says there are none               (cmd-tools-cancel-users.sh <project> prometheus)
#   testing_configure_prometheus  the step pack in the testing stack (cmd-tools-testing.sh <project>)

# The step pack a Prometheus project is tested with, the release line it is required at, and where
# the test setup comes from: the pack's site/ folder, from npm, or from the tarball or folder
# PROMETHEUS_STEPS_SOURCE names.
readonly PROMETHEUS_STEPS_PACKAGE='@webship-js/prometheus-steps';
readonly PROMETHEUS_STEPS_VERSION='^2.0.0';

# The release of the server a project is made with (the release the step pack was proven on; the pack
# is proven on the long-term-support line 3.13.7 too).
readonly PROMETHEUS_DEFAULT_RELEASE='3.17.0';

# The port the server listens on in the web container.
readonly PROMETHEUS_PORT='9090';

# The default accounts: none. The server has no accounts and no roles; the suite reads it as a visitor.
function set_prometheus_users() {
  users=();
}

# The server has no accounts: say so, and add nothing.
function add_prometheus_users() {
  echo "A Prometheus server has no accounts: nobody signs in, so there is nothing to add." ;
  return 0 ;
}

# The server has no accounts: say so, and remove nothing.
function cancel_prometheus_users() {
  echo "A Prometheus server has no accounts: nobody signs in, so there is nothing to remove." ;
  return 0 ;
}

# Is this folder a Prometheus project? The builder leaves .ddev/config.prometheus.yaml in it.
function prometheus_is_project() {
  [ -f "${1}/.ddev/config.prometheus.yaml" ] ;
}

# Was the test setup of the step pack added (--install)? It brings the made-up exporter and bin/site.mjs.
function prometheus_is_installed() {
  [ -f "${1}/exporter/exporter.mjs" ] && [ -f "${1}/bin/site.mjs" ] ;
}

# Go to the project a tool was asked about, or say why not.
function prometheus_enter_project() {
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}";
  if [ ! -d "${project_path}" ] ; then
    echo "No project ${PROJECT_NAME} in ${WORKSPACE_ROOT}/${doc_name}." ;
    return 1 ;
  fi
  if ! prometheus_is_project "${project_path}" ; then
    echo "${doc_name}/${PROJECT_NAME} is not a Prometheus project (it has no .ddev/config.prometheus.yaml)." ;
    return 1 ;
  fi
  cd "${project_path}" || return 1 ;
}

# What the container tool is told about the server: the router sends the project's address to the
# server on port 9090, which the web container runs as a daemon; with the test setup, the made-up
# exporter is a second daemon. The web container is capped at 1 GB (the server takes about 150 MB).
function prometheus_write_ddev_config() {
  local project_path="$1" release="$2" installed="$3";
  mkdir -p "${project_path}/.ddev" || return 1 ;
  {
    cat <<YAMLEOF
# Prometheus in this project. Written by the Prometheus builder of the workspace; build again rather
# than editing by hand. The web container serves no files of its own: the router sends ports 80 and
# 443 of the project's address to the server on port ${PROMETHEUS_PORT}, which the web container runs
# as a daemon.
web_extra_exposed_ports:
  - name: prometheus
    container_port: ${PROMETHEUS_PORT}
    http_port: 80
    https_port: 443
web_extra_daemons:
  - name: prometheus
    command: "bash /var/www/html/.ddev/prometheus-serve.sh"
    directory: /var/www/html
YAMLEOF
    if [ "${installed}" == 'yes' ] ; then
      cat <<'YAMLEOF'
  - name: exporter
    command: "node /var/www/html/exporter/exporter.mjs"
    directory: /var/www/html
YAMLEOF
    fi
    cat <<YAMLEOF
web_environment:
  - PROMETHEUS_RELEASE=${release}
YAMLEOF
  } > "${project_path}/.ddev/config.prometheus.yaml" ;
  cat > "${project_path}/.ddev/docker-compose.prometheus-memory.yaml" <<'YAMLEOF'
# A memory cap, so a build on a shared machine never takes more than its share.
# Written by the Prometheus builder of the workspace.
services:
  web:
    mem_limit: 1g
YAMLEOF
  cat > "${project_path}/.ddev/prometheus-serve.sh" <<'SHEOF'
#!/usr/bin/env bash
# Serves the metrics server on port 9090, with its configuration prometheus.yml and its data in
# data/ (kept a day). It waits for the binary rather than fail. Written by the Prometheus builder of
# the workspace.
cd /var/www/html && [ -x bin/prometheus ] || { sleep 5; exit 1; }
exec bin/prometheus --config.file=prometheus.yml --storage.tsdb.path=data --storage.tsdb.retention.time=1d \
  --web.listen-address=0.0.0.0:9090 --web.external-url="https://${DDEV_HOSTNAME%%,*}/"
SHEOF
  chmod +x "${project_path}/.ddev/prometheus-serve.sh" ;
}

# The configuration of a server built without --install: it scrapes itself only.
function prometheus_write_plain_config() {
  local project_path="$1" ;
  cat > "${project_path}/prometheus.yml" <<'YAMLEOF'
# The configuration of this server: it scrapes itself. Add your jobs and rule files; reload with
# cmd-tools-prometheus-cli.sh <name> --reload. Written by the Prometheus builder of the workspace.
global:
  scrape_interval: 15s
  evaluation_interval: 15s

scrape_configs:
  - job_name: self
    static_configs:
      - targets: ['127.0.0.1:9090']
YAMLEOF
}

# A command in the web container, with stdin closed: an open stdin pipe keeps some tools waiting for
# input when a builder runs in the background.
function prometheus_exec() {
  ddev exec "$*" < /dev/null ;
}

# The release of the server in the project.
function prometheus_release() {
  prometheus_exec 'cd /var/www/html && bin/prometheus --version 2>&1 | head -n 1' 2>/dev/null | awk '{print $3}' | tr -d '\r' ;
}

# Start the server (and the exporter) again.
function prometheus_restart() {
  ddev exec "supervisorctl restart webextradaemons:prometheus >/dev/null 2>&1; supervisorctl restart webextradaemons:exporter >/dev/null 2>&1; true" < /dev/null ;
}

# Load the configuration and the rules again, without a restart (the server reloads on SIGHUP).
function prometheus_reload() {
  ddev exec "supervisorctl signal HUP webextradaemons:prometheus" < /dev/null > /dev/null ;
}

# Wait until the server is ready on its own port.
function prometheus_wait() {
  local attempt ;
  for attempt in $(seq 1 90) ; do
    if ddev exec "curl -fsS -o /dev/null http://127.0.0.1:${PROMETHEUS_PORT}/-/ready" < /dev/null > /dev/null 2>&1 ; then
      return 0 ;
    fi
    sleep 2 ;
  done
  echo "The server did not answer; the last lines of the web container:" ;
  ddev logs -s web --tail 40 < /dev/null 2>&1 | tail -40 ;
  return 1 ;
}

# The release for the container's architecture, checked against the release's own sha256sums: the
# server and its promtool are kept, nothing else.
function prometheus_fetch_binary() {
  local release="$1" ;
  prometheus_exec "set -e; mkdir -p /var/www/html/bin; cd /var/www/html/bin; case \"\$(uname -m)\" in x86_64) arch=amd64 ;; aarch64) arch=arm64 ;; *) echo \"No release for \$(uname -m)\" >&2; exit 1 ;; esac; \
dir=prometheus-${release}.linux-\${arch}; tgz=\${dir}.tar.gz; base=https://github.com/prometheus/prometheus/releases/download/v${release}; \
curl -fsSL -o \"\$tgz\" \"\$base/\$tgz\"; curl -fsSL -o sha256sums.txt \"\$base/sha256sums.txt\"; \
grep \" \$tgz\$\" sha256sums.txt | sha256sum -c - >/dev/null; tar -xzf \"\$tgz\" --strip-components=1 \"\$dir/prometheus\" \"\$dir/promtool\"; rm -f \"\$tgz\" sha256sums.txt; chmod +x prometheus promtool" ;
}

# The test setup of the step pack (its site/ folder) into .webship-test-setup/ of the project: from the
# tarball or folder PROMETHEUS_STEPS_SOURCE names, else from npm at the release line of this plugin
# (npm runs in the web container).
function prometheus_fetch_test_setup() {
  local project_path="$1" dir="$1/.webship-test-setup" ;
  rm -rf "${dir}" && mkdir -p "${dir}" || return 1 ;
  if [ -n "${PROMETHEUS_STEPS_SOURCE:-}" ] && [ -d "${PROMETHEUS_STEPS_SOURCE}/site" ] ; then
    cp -a "${PROMETHEUS_STEPS_SOURCE}/site/." "${dir}/" || return 1 ;
  elif [ -n "${PROMETHEUS_STEPS_SOURCE:-}" ] && [ -f "${PROMETHEUS_STEPS_SOURCE}" ] ; then
    tar -xzf "${PROMETHEUS_STEPS_SOURCE}" -C "${dir}" --strip-components=2 package/site || return 1 ;
  else
    ddev exec "cd /tmp && rm -f webship-js-prometheus-steps-*.tgz && npm pack --silent '${PROMETHEUS_STEPS_PACKAGE}@${PROMETHEUS_STEPS_VERSION}' > /dev/null && tar -xzf webship-js-prometheus-steps-*.tgz -C /var/www/html/.webship-test-setup --strip-components=2 package/site && rm -f webship-js-prometheus-steps-*.tgz" < /dev/null || return 1 ;
  fi
  [ -f "${dir}/prometheus.yml" ] && [ -f "${dir}/bin/site.mjs" ] || { echo "The test setup of ${PROMETHEUS_STEPS_PACKAGE} has no prometheus.yml or bin/site.mjs." ; return 1 ; } ;
}

# Add the test setup of the step pack: its configuration, rules, file of targets, made-up exporter and
# site script (bin/site.mjs: the counts and the wait).
function prometheus_add_test_setup() {
  local project_path="$1" ;
  prometheus_fetch_test_setup "${project_path}" || { echo "The test setup could not be fetched from ${PROMETHEUS_STEPS_PACKAGE}." ; return 1 ; } ;
  mkdir -p "${project_path}/bin" || return 1 ;
  rm -rf "${project_path}/rules" "${project_path}/targets" "${project_path}/exporter" ;
  cp "${project_path}/.webship-test-setup/prometheus.yml" "${project_path}/prometheus.yml" || return 1 ;
  cp -a "${project_path}/.webship-test-setup/rules" "${project_path}/.webship-test-setup/targets" "${project_path}/.webship-test-setup/exporter" "${project_path}/" || return 1 ;
  cp "${project_path}/.webship-test-setup/bin/site.mjs" "${project_path}/bin/site.mjs" || return 1 ;
  rm -rf "${project_path}/.webship-test-setup" ;
}

# Build a Prometheus project from nothing: the container, the release, and with --install the test
# setup of the step pack, served.
function prometheus_build() {
  trim_project_name ;
  local release="${SERVER_VERSION:-${PROMETHEUS_DEFAULT_RELEASE}}" ;
  if ! [[ "${release}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] ; then
    echo "--server-version takes a release of the server such as ${PROMETHEUS_DEFAULT_RELEASE}, not \"${release}\"." ;
    exit 1 ;
  fi
  if ! [[ "${PROJECT_NAME}" =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?$ ]] ; then
    echo "The project name \"${PROJECT_NAME}\" must be small letters, digits and dashes: it is the host name of the server." ;
    exit 1 ;
  fi
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;

  cd ${WORKSPACE_ROOT}/${doc_name} || exit 1 ;

  drop_database ;
  rm -rf "${PROJECT_NAME}" ;
  mkdir -p "${PROJECT_NAME}" ;
  cd "${project_path}" || exit 1 ;

  # A generic web server with no database container: the server keeps its data in files of its own.
  ddev config --project-type=generic --webserver-type=generic --docroot="" --project-name=${PROJECT_NAME} \
    --omit-containers=db --nodejs-version=$(ddev_nodejs_version) < /dev/null || exit 1 ;
  prometheus_write_ddev_config "${project_path}" "${release}" "${INSTALL}" || exit 1 ;
  mkdir -p bin ;
  if [ "${INSTALL}" == 'yes' ] ; then
    prometheus_add_test_setup "${project_path}" || exit 1 ;
  else
    prometheus_write_plain_config "${project_path}" || exit 1 ;
  fi
  ddev_up start -y || exit 1 ;

  echo "Fetching the server's release ${release} (checked against the release's sha256sums)." ;
  prometheus_fetch_binary "${release}" || { echo "The release ${release} could not be fetched." ; exit 1 ; } ;
  prometheus_restart ;
  prometheus_wait || exit 1 ;

  if [ "${INSTALL}" == 'yes' ] ; then
    prometheus_exec 'cd /var/www/html && node --no-warnings bin/site.mjs wait' || exit 1 ;
    if [ "${ADD_USERS}" == 'yes' ] ; then
      add_prometheus_users ;
    fi
    echo "${doc_name} ${PROJECT_NAME} has been built and is served: Prometheus $(prometheus_release), the test setup of ${PROMETHEUS_STEPS_PACKAGE}." ;
  else
    echo "${doc_name} ${PROJECT_NAME} has been built and is served: Prometheus $(prometheus_release), scraping itself (add your jobs to prometheus.yml, then cmd-tools-prometheus-cli.sh ${PROJECT_NAME} --reload)." ;
  fi
  echo "Go to https://${PROJECT_NAME}.ddev.site" ;

  if [ "${LAUNCH}" == 'yes' ] ; then
    ddev launch ;
  fi

  cd ${WORKSPACE_ROOT}/${doc_name};
}

# What the server holds, one line each: its targets and their health, the dropped targets, its rules
# and their states.
function prometheus_counts() {
  prometheus_exec 'cd /var/www/html && node --no-warnings bin/site.mjs counts' ;
}

# What cmd-tools-prometheus-cli.sh does: the first of --promtool, --query, --reload, --restart, --logs,
# --counts that was asked for; with none of them, what the server is.
function prometheus_cli_tool() {
  trim_project_name ;
  prometheus_enter_project || exit 1 ;

  if ! ddev describe -j 2>/dev/null | grep -q '"status":"running"' ; then
    ddev start -y < /dev/null || exit 1 ;
  fi

  if [ ! "${PROMTOOL}" == '_none_' ] ; then
    # Unquoted on purpose: --promtool "check config prometheus.yml" is a command and its arguments.
    prometheus_exec "cd /var/www/html && bin/promtool ${PROMTOOL}" ;
    exit $? ;
  fi

  if [ ! "${QUERY}" == '_none_' ] ; then
    local expression ;
    expression="$(printf '%s' "${QUERY}" | python3 -c 'import sys, urllib.parse; print(urllib.parse.quote(sys.stdin.read(), safe=""))')" ;
    prometheus_exec "curl -fsS 'http://127.0.0.1:${PROMETHEUS_PORT}/api/v1/query?query=${expression}'" ;
    local rc=$? ; echo "" ; exit ${rc} ;
  fi

  if [ "${RELOAD}" == 'yes' ] ; then
    prometheus_exec "cd /var/www/html && bin/promtool check config prometheus.yml" || { echo "The configuration has an error: the server keeps the one it has." ; exit 1 ; } ;
    prometheus_reload || exit 1 ;
    echo "Prometheus $(prometheus_release): the configuration and the rules were loaded again." ;
  elif [ "${RESTART}" == 'yes' ] ; then
    prometheus_restart ;
    prometheus_wait || exit 1 ;
    echo "Prometheus $(prometheus_release): served again at https://${PROJECT_NAME}.ddev.site" ;
  elif [ "${LOGS}" == 'yes' ] ; then
    ddev logs -s web --tail 100 < /dev/null ;
  elif [ "${COUNTS}" == 'yes' ] ; then
    if ! prometheus_is_installed . ; then echo "${doc_name}/${PROJECT_NAME} was built without --install: it has no test setup." ; exit 1 ; fi
    prometheus_counts || exit 1 ;
  else
    echo "${doc_name}/${PROJECT_NAME}: Prometheus $(prometheus_release) at https://${PROJECT_NAME}.ddev.site" ;
    echo "" ;
    if prometheus_is_installed . ; then echo "Test setup: ${PROMETHEUS_STEPS_PACKAGE}" ; else echo "Test setup: none (the server scrapes itself)" ; fi
    echo "Served: $(ddev exec "curl -fsS -o /dev/null http://127.0.0.1:${PROMETHEUS_PORT}/-/ready" < /dev/null > /dev/null 2>&1 && echo 'ready' || echo 'not ready: serve it again with --restart')" ;
    if prometheus_is_installed . ; then
      echo "Holds:" ;
      prometheus_counts ;
    fi
  fi
  cd ${WORKSPACE_ROOT}/${doc_name};
}

# The step pack in the testing stack of a Prometheus project. The core's testing_configure calls this
# in the project folder once webship-js is scaffolded and before the dependencies are installed; for a
# project that is not Prometheus it changes nothing.
#
# It adds the pack to package.json, lists its step definitions in cucumber.js after webship-js's own,
# gives cucumber.js the tags that keep the pack's assertions that must fail out of a normal run, an
# empty users registry (the server has no accounts) and the server's address, and writes a first
# feature when the project has none of its own. Every part is skipped when it is already there, so a
# second run adds what the first missed and never resets a suite.
function testing_configure_prometheus() {
  local project_path="$1";
  prometheus_is_project "${project_path}" || return 0 ;
  if [ ! -f "${project_path}/cucumber.js" ] || [ ! -f "${project_path}/package.json" ] ; then
    echo "  Prometheus: cucumber.js is not here yet — run the testing setup again once webship-js is scaffolded." ;
    return 1 ;
  fi

  echo "Adding the Prometheus step pack (${PROMETHEUS_STEPS_PACKAGE} ${PROMETHEUS_STEPS_VERSION}).";
  local site_name ;
  site_name="$(sed -n 's/^name:[[:space:]]*"\{0,1\}\([A-Za-z0-9._-]*\)"\{0,1\}[[:space:]]*$/\1/p' "${project_path}/.ddev/config.yaml" | head -n 1)" ;

  python3 - "${project_path}" "${PROMETHEUS_STEPS_PACKAGE}" "${PROMETHEUS_STEPS_VERSION}" "https://${site_name:-${PROJECT_NAME}}.ddev.site" <<'PYEOF' || return 1
import json, os, re, sys

project, pack, version, address = sys.argv[1:5]

# package.json: the pack as a dev dependency, at the release line this plugin was proven on.
pkg_file = project + '/package.json'
pkg = json.load(open(pkg_file))
if pack not in pkg.get('dependencies', {}) and pack not in pkg.get('devDependencies', {}):
    pkg.setdefault('devDependencies', {})[pack] = version
    open(pkg_file, 'w').write(json.dumps(pkg, indent=2) + '\n')
    print('  package.json: %s %s' % (pack, version))

cucumber_file = project + '/cucumber.js'
src = open(cucumber_file).read()
before = src

if ('node_modules/%s/' % pack) not in src:
    line = "'node_modules/%s/tests/step-definitions/**/*.js'," % pack
    core = re.search(r"^([ \t]*)'node_modules/webship-js/tests/step-definitions/[^']*',.*$", src, re.M)
    opening = re.search(r"^([ \t]*)require:[ \t]*\[[ \t]*$", src, re.M)
    if core:
        src = src[:core.end()] + '\n' + core.group(1) + line + src[core.end():]
    elif opening:
        src = src[:opening.end()] + '\n' + opening.group(1) + '  ' + line + src[opening.end():]
    else:
        sys.exit("  cucumber.js has no require list this can add to. Add this line to it:\n    " + line)
    print('  %s: the step definitions of %s' % (os.path.basename(cucumber_file), pack))

if not re.search(r"^[ \t]*tags:", src, re.M):
    default = re.search(r"^([ \t]*)default:[ \t]*\{[ \t]*$", src, re.M)
    if default:
        pad = default.group(1) + '  '
        block = [
            pad + "// The pack's assertions that must fail are no part of a normal run.",
            pad + "tags: process.env.CUCUMBER_TAGS || 'not @wip and not @must-fail',",
        ]
        src = src[:default.end()] + '\n' + '\n'.join(block) + src[default.end():]
        print('  %s: the tags that keep the assertions that must fail out of a normal run' % os.path.basename(cucumber_file))

world = re.search(r"^([ \t]*)worldParameters:[ \t]*\{[ \t]*$", src, re.M)
if not world:
    sys.exit("  cucumber.js has no worldParameters block to add the users registry to.")
if not re.search(r"^[ \t]*users:[ \t]*\{", src, re.M):
    pad = world.group(1) + '  '
    src = src[:world.end()] + '\n' + pad + '// The metrics server has no accounts: the suite reads it as a visitor.\n' + pad + 'users: {},' + src[world.end():]
    print('  %s: an empty users registry (the server has no accounts)' % os.path.basename(cucumber_file))

# The address the suite opens when LAUNCH_URL is not set: the placeholder of the scaffold becomes the server's.
placeholder = "process.env.LAUNCH_URL || 'http://localhost:8080'"
if placeholder in src:
    src = src.replace(placeholder, "process.env.LAUNCH_URL || '%s'" % address)
    print('  %s: the address of the server (%s)' % (os.path.basename(cucumber_file), address))

if src != before:
    open(cucumber_file, 'w').write(src)
PYEOF

  # A first feature, when the project has none for the server yet.
  local feature="${WORKSPACE_SCRIPTS}/plugins/prometheus/site.feature" ;
  if [ -f "${feature}" ] && [ ! -f "${project_path}/tests/features/site.feature" ] ; then
    mkdir -p "${project_path}/tests/features" && cp "${feature}" "${project_path}/tests/features/site.feature" \
      && echo "  tests/features/site.feature: a first feature for the query page, the alerts, the targets and an API check" ;
  fi
  if ! prometheus_is_installed "${project_path}" ; then
    echo "  the server was built without --install: it has none of the step pack's test setup, and site.feature needs it" ;
  fi
}
