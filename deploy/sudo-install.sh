#!/usr/bin/env bash
# sky.apertureshift.com — Will's ONE sudo block for the gated deploy.
#
# Run ON awsbox, as root (sudo), ONLY after:
#   (a) Alex's gate ruling has cleared this deploy and is recorded in
#       wbic16/xpt, and
#   (b) deploy-remote.sh has printed CONTAINER_OK (container answering
#       on its loopback port), and
#   (c) the step-0 re-prepass has confirmed the container's loopback
#       port free on the box and the vhost below matches it.
#
# What it does, in order:
#   1. Backs up any existing sky vhost (rollback source; first run:
#      there is none, and the backup step records that).
#   2. Creates the ACME docroot and installs the HTTP bootstrap vhost.
#   3. nginx -t — MUST print "test is successful" before the reload
#      line runs. This script stops on any test failure (set -e) and
#      leaves the running nginx configuration untouched.
#   4. Issues the Let's Encrypt certificate for sky.apertureshift.com
#      via certbot webroot (DNS already resolves to this box).
#   5. Installs the HTTPS vhost, nginx -t again, reloads.
#
# It never touches the apertureshift.com vhost, container, or docroot.
set -euo pipefail

STAGE="/home/wbic16/sky-apertureshift-deploy"
ACME_ROOT="/sites/web/sky.apertureshift.com"
ENABLED="/etc/nginx/sites-enabled/sky.apertureshift.com"

# 1. backup (rollback source)
if [ -f "${ENABLED}" ]; then
  cp "${ENABLED}" "${STAGE}/sky.apertureshift.com.vhost.orig"
  echo "backup: existing sky vhost saved to ${STAGE}/sky.apertureshift.com.vhost.orig"
else
  echo "no existing sky vhost (first install) - rollback is removal, see sudo-rollback.sh"
fi

# 2. ACME docroot + HTTP bootstrap vhost
mkdir -p "${ACME_ROOT}/.well-known/acme-challenge"
cp "${STAGE}/sky.apertureshift.com.vhost.http" "${ENABLED}"

# 3. test, then reload — do not proceed if the test does not print successful
nginx -t
systemctl reload nginx
echo "bootstrap vhost live on port 80"

# 4. certificate (HTTP-01 via the bootstrap vhost's ACME root)
certbot certonly --webroot -w "${ACME_ROOT}" -d sky.apertureshift.com \
  --non-interactive --agree-tos
echo "certificate issued for sky.apertureshift.com"

# 5. HTTPS vhost, test, reload
cp "${STAGE}/sky.apertureshift.com.vhost" "${ENABLED}"
nginx -t
systemctl reload nginx
echo "SUDO_INSTALL_OK: https://sky.apertureshift.com should now serve the container"
