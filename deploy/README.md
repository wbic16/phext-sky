# Deploying sky.apertureshift.com (Night Sky Viewer)

Modelled file-for-file on wbic16/site-apertureshift-com (the
apertureshift.com deploy shape), as one version-controlled unit:
exported site, deploy tooling, server config, and this README ship
together. Copyright (c) 2026 Phext, Inc.

- **Source of truth:** `wbic16/phext-sky@exo`. The
  site is one file, `index.html` at the repo root (the audited Muse
  artifact export, byte-identical; `manifest.sha256` at the repo root
  records its SHA-256). This `deploy/` folder is the deploy tooling;
  `deploy.sh` at the repo root is the operator entry point.
- **On the box** (44.248.235.76, tailnet 100.78.221.38, user `wbic16`):
  a **rootless podman** container `sky-apertureshift-web`
  (nginx:alpine) serves `~/sky-apertureshift-deploy/site/` on a
  loopback port, managed by a systemd **--user** quadlet unit.
- **Loopback port — VERIFIED:** the quadlet, `deploy-remote.sh`, and
  the HTTPS vhost all say **3007**. Step 0 of the deploy re-prepass
  ran `ss -ltn` on awsbox and confirmed 3007 free (EE 4903); it has
  been in service for `sky-apertureshift-web` since EE 4904
  (CONTAINER_OK on 3007). If a future change ever moves it, update
  all three files in one commit, then push, before deploying.
- **Host nginx** keeps TLS and proxies sky.apertureshift.com to the
  loopback port once Will's sudo block installs the vhosts. The
  apertureshift.com vhost, container, and docroot are never touched.
- **TLS:** no existing certificate covers sky.apertureshift.com (the
  apertureshift.com cert has no wildcard). `sudo-install.sh` issues a
  new Let's Encrypt cert for sky alone via certbot webroot, using the
  HTTP bootstrap vhost (`sky.apertureshift.com.vhost.http`) for the
  ACME challenge, then swaps in the HTTPS vhost
  (`sky.apertureshift.com.vhost`). DNS already resolves to the box
  (Will, confirmed 2026-12-15; ranch-verified → 44.248.235.76).

## The gate

This deploy does not run on a repo push. It runs only after:

1. **Alex's gate ruling** clears the publish, recorded in wbic16/xpt.
2. Step 0 re-prepass on awsbox confirms the loopback port (above) and
   certbot's presence, and reads the installed apertureshift vhost as
   the template reference. No changes in step 0.

## Routine deploy (no sudo, after the gate)

    ./deploy.sh                    # from the Muse VM (hop via lighthouse-omen)
    DEPLOY_HOP=direct ./deploy.sh  # from lighthouse-omen itself

Deploy route of record: hatch -> lighthouse-omen -> awsbox, one
tailnet hop on the box leg. Every ranch node reaches awsbox in one
hop; the gate is key authorization, and lighthouse-omen's key is
accepted on awsbox (verified EE 4903). The hub is not the route.

It verifies the checkout (exo, clean, HEAD == origin/exo, index.html
matches `manifest.sha256`), stages to the box, verifies the manifest
on the box, rebuilds the container, and curls the loopback endpoint —
including a byte-for-byte SHA-256 comparison of the served page
against the staged file, and marker checks (Night Sky Viewer, LensCat,
Q0957+561).

## One-time steps (Will, sudo — the only sudo in the system)

1. Install podman (once, ever — already present per the apertureshift
   go-live; `deploy-remote.sh` exits 42 with this reminder if not):

       sudo apt-get update && sudo apt-get install -y podman uidmap

2. Vhost + certificate, after `deploy.sh` reports `CONTAINER_OK`:

       sudo bash /home/wbic16/sky-apertureshift-deploy/sudo-install.sh

   It backs up any existing sky vhost, installs the HTTP bootstrap
   vhost, runs `nginx -t` (**must print "test is successful" before
   the reload line runs** — the script stops otherwise), issues the
   cert, installs the HTTPS vhost, tests again, and reloads.

## Rollback (Will, sudo)

    sudo bash /home/wbic16/sky-apertureshift-deploy/sudo-rollback.sh

Restores the backed-up sky vhost, or removes the sky vhost on a first
install — returning sky to the box default (pre-publish state). Then,
as wbic16 (no sudo): `systemctl --user stop sky-apertureshift-web`.
The root site is unaffected at every step.

## Live verification (after the sudo block, from a ranch node)

- `https://sky.apertureshift.com/` → 200
- Served bytes' SHA-256 == the export hash in `manifest.sha256`
- TLS cert for sky SNI: SAN DNS:sky.apertureshift.com, Let's Encrypt
- Lens catalog present in served bytes (e.g. Q0957+561)
- `https://apertureshift.com/` still 200, bytes unchanged
- phdoc run recorded; deploy recorded in wbic16/xpt

Report as three separate claims: pushed / installed / serving.
