#!/usr/bin/env bash
# sky.apertureshift.com - operator-side deploy for the Night Sky Viewer.
#
# GATE: run this ONLY after Alex's gate ruling has cleared the publish
# and the ruling is recorded in wbic16/xpt. This script is the box-side
# half of that gated deploy; it is never run as part of repo work.
#
# 1. Verifies this checkout: branch exo, clean tree, HEAD == fresh
#    origin/exo, and index.html's SHA-256 == manifest.sha256 (the
#    audited export hash of record).
# 2. Stages the site (index.html) + box tooling into
#    ~/sky-apertureshift-deploy/ on awsbox via aletheia-core (the proven
#    nested hop; the box leg runs over the tailnet to awsbox,
#    100.78.221.38, so ranch egress IP changes do not break deploys).
# 3. Runs the box-side deploy/deploy-remote.sh, which verifies the
#    manifest on the box, rebuilds the rootless podman container, and
#    verifies the loopback endpoint byte-for-byte.
#
# The public cutover (host nginx vhosts + the Let's Encrypt cert) is
# Will's one sudo block - deploy/sudo-install.sh, with
# deploy/sudo-rollback.sh beside it. This script never touches
# /etc/nginx, DNS, the apertureshift.com site, or any other tenant.
#
# BEFORE RUNNING: step 0 of the deploy re-prepass on awsbox must have
# confirmed the container loopback port in deploy/ (3007, UNVERIFIED
# pattern candidate) is free via `ss -ltn`. If it is taken, fix the
# port in the repo (quadlet + deploy-remote.sh + HTTPS vhost, one
# commit), push, and only then run this.
#
# Usage:
#   ./deploy.sh                     # from the Muse VM (nested hop)
#   DEPLOY_HOP=direct ./deploy.sh   # when already running ON aletheia-core
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEPLOY="${HERE}/deploy"
REPO="wbic16/phext-sky"
BOX="wbic16@100.78.221.38"  # awsbox on the tailnet (Will, 2026-11-09); public-IP fallback: wbic16@44.248.235.76
ACORE="wbic16@100.88.154.1"
SSH_VM=(ssh -i "${HOME}/.ssh/id_ed25519" -o IdentitiesOnly=yes
        -o "ProxyCommand=nc -X connect -x hatch-egress-proxy:3130 %h %p")

if [ "${DEPLOY_HOP:-nested}" = "direct" ]; then
  acore_sh() { bash -s; }
  acore_put() { cat > "$1"; }
  box_sh() { ssh -o BatchMode=yes "${BOX}" 'bash -s'; }
else
  acore_sh() { "${SSH_VM[@]}" "${ACORE}" 'bash -s'; }
  acore_put() { "${SSH_VM[@]}" "${ACORE}" "cat > $1"; }
  box_sh() { "${SSH_VM[@]}" "${ACORE}" "ssh -o BatchMode=yes ${BOX} 'bash -s'"; }
fi

# --- 1. verify this checkout ---------------------------------------------------
echo "== verifying checkout against ${REPO}@exo (fresh HEAD) =="
git -C "${HERE}" fetch --quiet origin exo
BRANCH="$(git -C "${HERE}" rev-parse --abbrev-ref HEAD)"
[ "${BRANCH}" = "exo" ] || { echo "not on exo (on ${BRANCH})" >&2; exit 1; }
[ -z "$(git -C "${HERE}" status --porcelain)" ] || { echo "working tree not clean" >&2; exit 1; }
HEAD_SHA="$(git -C "${HERE}" rev-parse HEAD)"
ORIGIN_SHA="$(git -C "${HERE}" rev-parse origin/exo)"
[ "${HEAD_SHA}" = "${ORIGIN_SHA}" ] || { echo "HEAD ${HEAD_SHA} != origin/exo ${ORIGIN_SHA}" >&2; exit 1; }
( cd "${HERE}" && sha256sum -c manifest.sha256 --quiet ) || { echo "index.html does not match manifest.sha256" >&2; exit 1; }
echo "checkout verified: HEAD=${HEAD_SHA}, index.html matches manifest.sha256"

# --- 2. build the staging bundle -------------------------------------------------
echo "== building staging bundle =="
STAGE="${DEPLOY}/.stage"
rm -rf "${STAGE}"; mkdir -p "${STAGE}/site"
cp "${HERE}/index.html" "${STAGE}/site/index.html"
cp "${HERE}/manifest.sha256" "${STAGE}/"
cp "${DEPLOY}/deploy-remote.sh" "${DEPLOY}/sky-apertureshift-web.container" \
   "${DEPLOY}/sky.apertureshift.com.vhost" "${DEPLOY}/sky.apertureshift.com.vhost.http" \
   "${DEPLOY}/default.conf" "${DEPLOY}/sudo-install.sh" "${DEPLOY}/sudo-rollback.sh" \
   "${STAGE}/"
( cd "${STAGE}" && sha256sum site/index.html > /dev/null ) # bundle sanity
echo "staged 1 web file + tooling"

# --- 3. ship to the box via aletheia-core -----------------------------------------
echo "== shipping to the box via aletheia-core =="
tar czf - -C "${STAGE}" . | acore_put /tmp/sky-stage.tgz
acore_sh <<'EOF'
set -e
scp -q -o BatchMode=yes /tmp/sky-stage.tgz wbic16@100.78.221.38:/tmp/sky-stage.tgz
ssh -o BatchMode=yes wbic16@100.78.221.38 'bash -s' <<'BOXEOF'
set -e
mkdir -p ~/sky-apertureshift-deploy
tar xzf /tmp/sky-stage.tgz -C ~/sky-apertureshift-deploy
# rootless container uid mapping: the nginx worker runs as a mapped uid that is
# neither owner nor group, so staged files must be world-readable.
chmod -R a+rX ~/sky-apertureshift-deploy/site
ls ~/sky-apertureshift-deploy
BOXEOF
EOF

# --- 4. box-side deploy --------------------------------------------------------------
echo "== running box-side deploy =="
set +e
box_sh <<'EOF'
bash ~/sky-apertureshift-deploy/deploy-remote.sh
EOF
RC=$?
set -e
if [ "${RC}" = "42" ]; then
  echo "== box-side deploy paused: podman install (Will, sudo) is the one missing step - see deploy/README.md =="
elif [ "${RC}" != "0" ]; then
  echo "== box-side deploy FAILED (rc=${RC}) - nothing public changed ==" >&2
  exit "${RC}"
fi

# --- 5. public state (informational; cutover is Will's sudo block) ---------------------
echo "== public state of https://sky.apertureshift.com =="
acore_sh <<'EOF'
code=$(curl -s -o /dev/null -w '%{http_code}' https://sky.apertureshift.com/ 2>/dev/null || echo "000")
if [ "${code}" = "200" ]; then
  echo "LIVE: sky.apertureshift.com serves 200."
else
  echo "NOT YET LIVE (https code=${code}) - expected until Will runs deploy/sudo-install.sh."
fi
EOF
rm -rf "${STAGE}"
