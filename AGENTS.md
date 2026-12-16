# AGENTS.md — sky.apertureshift.com

## What This Is
The Night Sky Viewer (LensCat gravitational-lens viewer) for Aperture
Shift, modelled file-for-file on wbic16/site-apertureshift-com.
One site = one repo; a sky redeploy never moves the root site's bytes.

## Rules
- Pull before touching code: `git pull --rebase origin exo`
- Read modified files after pull before editing them
- Don't stomp on siblings' active work — coordinate first
- Commit messages: describe what changed, not why you exist
- `index.html` is an exported artifact: regenerate it from the Muse
  artifact export, never hand-edit it. Any new export must update
  `manifest.sha256` in the same commit, and the remote tree is verified
  against the export hash before the Alex gate packet is written.
- The loopback port in deploy/ (3007) is UNVERIFIED — a pattern
  candidate only. Step 0 of the deploy re-prepass on awsbox
  (`ss -ltn`) must confirm it free before anything installs; if it is
  taken, pick the live free port and update deploy/ in a new commit.

## Validation
Open `index.html` in a browser; the all-sky map must render and a lens
(e.g. Q0957+561) must be selectable in the inspector.

## Branch
Default: `exo`

Copyright (c) 2026 Phext, Inc.
