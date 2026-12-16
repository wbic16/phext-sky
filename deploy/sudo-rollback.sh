#!/usr/bin/env bash
# sky.apertureshift.com — rollback block. Run ON awsbox as root (sudo).
#
# Restores the pre-publish state for sky.apertureshift.com ONLY:
# the root site apertureshift.com is untouched at every step.
#   - If sudo-install.sh saved a previous sky vhost backup, restore it.
#   - Otherwise (first install) remove the sky vhost entirely, which
#     returns sky to the box's default vhost (the pre-publish state:
#     HTTP 404 / default certificate).
# nginx -t MUST print "test is successful" before the reload runs;
# this script stops on any test failure (set -e).
set -euo pipefail

STAGE="/home/wbic16/sky-apertureshift-deploy"
ENABLED="/etc/nginx/sites-enabled/sky.apertureshift.com"

if [ -f "${STAGE}/sky.apertureshift.com.vhost.orig" ]; then
  cp "${STAGE}/sky.apertureshift.com.vhost.orig" "${ENABLED}"
  echo "restored previous sky vhost from backup"
else
  rm -f "${ENABLED}"
  echo "removed sky vhost (first-install rollback)"
fi
nginx -t
systemctl reload nginx
echo "vhost rollback done"

cat <<'MSG'

Remaining rollback steps (agent account, no sudo):
  systemctl --user stop sky-apertureshift-web.service
  systemctl --user disable sky-apertureshift-web.service

Optional, only when fully retiring the subdomain (root, destructive):
  sudo certbot delete --cert-name sky.apertureshift.com
MSG
