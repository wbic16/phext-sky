# sky.apertureshift.com — Night Sky Viewer

The **Night Sky Viewer**: a LensCat gravitational-lens viewer for
**Aperture Shift**, the light-field telescope. Every known confident
gravitational lens is a natural telescope already sitting in the light
field — it bends and magnifies light from behind it — so this viewer
plots the catalog on the celestial sphere and makes each lens findable
in seconds: an all-sky map, filters by type / grading / lens redshift,
and a per-lens inspector, plus a Light-Field Lab simulator.

- **`/`** — the viewer itself: one self-contained HTML file
  (`index.html`, byte-identical to the audited Muse artifact export;
  its SHA-256 is recorded in `manifest.sha256`).
- **Data** — the LensCat catalog
  (https://github.com/lenscat/lenscat): 2,309 confident lenses (2,308
  unique; the duplicate Einstein Cross entry reconciled) plus a
  4,000-system probable-candidate sample, embedded in the page at
  build time. Messy real-world redshift values (`?`, `-`, "measured")
  are carried honestly, not silently cleaned.

Deploying: see `deploy/README.md`. The deploy is gated — it runs only
after Alex's gate ruling, recorded in wbic16/xpt, and Will's one sudo
block (vhost install + certbot) inside that gate. Nothing in this repo
deploys itself.

MIT licensed — see `LICENSE`.

Copyright (c) 2026 Phext, Inc.
