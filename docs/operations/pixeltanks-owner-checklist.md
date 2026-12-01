---
title: PixelTanks physical owner checklist
status: Approved design
document-kind: guide
scope: Owner Windows evaluation of the sealed PixelTanks Draft/HOLD candidate
canonical-for: [pixeltanks-physical-owner-checklist]
last-reviewed: 2026-12-01
related-documents: [pixeltanks-evaluation.md, pixeltanks-programme.md]
---

# PixelTanks physical owner checklist

**Candidate disposition: Draft / HOLD.** Automated execution does not complete
this checklist. Record the experience on the intended physical Windows machine.

## Record the evaluated candidate

- Source commit from candidate-manifest.json:
- ZIP SHA-256 from the adjacent archive receipt:
- Evaluation date:
- Windows version:
- CPU / GPU / graphics driver:
- Display resolution and scale:
- Renderer shown in the launch log:
- Overall result: acceptable / acceptable with limitations / hold
- Principal issue or change needed:

Use the same extracted package throughout this evaluation. Start with
**Open PixelTanks.cmd**. The ordinary startup is paused. Build the chosen world,
then press **P** to play. The default sampled suspension is the production
configuration; physical wheels and links are experimental comparisons.

## Mechanical evaluation

| Test | Suggested action | Record what happened |
|---|---|---|
| A — Basic mobility | Drive SCOUT forward and reverse; brake on flat ground and cross the suspension obstacles. | Response, stopping, visible compression/rebound, camera comfort; unintended sticking or instability. |
| B — Fidelity comparison | Repeat the same obstacle with sampled suspension, physical wheels and the linked laboratory belt. | Progress and handling differences. An unfinished climb is a valid mechanical limit; exploding or non-finite bodies are defects. |
| C — Soft terrain | Drive through Sand, reverse and make several passes. Inspect the surface while paused. | Slip, displaced grains, persistent depressions and whether later passes change the route. Redistribution is modest; this is not a calibrated soil model. |
| D — Effective loading | Hold Left Ctrl, release, hold Space, then hold both. Repeat on a slope or loose surface. | Suspension/load changes and neutral simultaneous input. Release and focus changes must not leave loading latched. |
| E — Mass and suspension | Add ballast with B; trim Q/E; change ride height R/T; release a weight with G. | Actual acceleration and stability changes; a detached physical weight; no overlap explosion or missing mass. |
| F — Recovery | Aim at valid support and use X or C; reel V and pay out Z. Test another vehicle as a winch target. | Slack, tension, useful recovery, overload/support-loss release and absence of orphaned restraints. |
| G — Engineering | Run Bulldozing, Excavation and Crane Load from the experiment picker; continue in Tab equipment mode. | Real material movement, bucket custody and release, independent payload lift, support-leg usefulness and control clarity. |

Record each result as pass, issue, or not evaluated. A failed recovery from an
impossible geometry is different from a numerical failure. Record the geometry,
mass, input and simulation tick so that the case can be reproduced.

## World, authoring and continuation

| Test | Suggested action | Record what happened |
|---|---|---|
| H — Exploration | Select The Traverse at 1024 high × 8192 wide, then The Ascent at 2048 high × 4096 wide. | Construction time, useful route progress, camera/map operation, responsiveness and difficult or impassable locations. Automated evidence covers initial segments, not complete routes. |
| I — Authoring | Pause, paint a small Sand bank or hard obstacle, turn painting off and drive over it. Add another machine or an independent crate. | Native terrain and collision response, placement refusal in occupied space, fleet selection and parked machinery continuing to simulate. |
| J — Persistence | Save a modified world with ballast, equipment, cargo or a detached weight; close the application; launch again and reopen. | Terrain, native bucket inventory, vehicle positions and mass state retained. Reopen is paused; live hooks and recovery tethers intentionally release. |
| K — Physics Lab | Pause/step, run a preset, inspect the six graph modes, change rebuild parameters, and export a log. | Legible units, useful measured/model distinctions, bounded history, input focus and export location. |

For AMPHIBIAN, also try its transition laboratory: dry contact, partial immersion,
flotation, propulsion and shore exit. Observe pitch and control; this remains an
experimental vehicle even when its automated course passes.

## Performance on the intended hardware

Use 1920×1080 and record both **rendered FPS** and **semantic steps/s**. They
measure different work. Record the canvas, architecture, machine count, equipment,
material activity, selected native worker budget and whether the camera is moving. Compare one and four workers in separately rebuilt copies of the same environment; changing the control rebuilds the world, so save changes first. A quiet compact laboratory
does not establish large-world fleet performance.

Observe at least a few minutes of normal driving and equipment use. Note pauses,
input latency, increasing memory, obvious frame pacing problems and whether
motion remains comfortable. Export the session log at the end. Hosted CI values
do not establish a target-machine performance promise.

## Report and retain evidence

Keep this completed checklist, the archive receipt and candidate-manifest.json.
For an issue retain a screenshot, exported session JSON, the paused .pxt
continuation if possible, and the launcher's Logs folder. The launcher prints the
exact profile/log paths under
%LOCALAPPDATA%\CyberSand-PixelTanks-<source-prefix>.

A failed launch retains its runnable copy and prints its location. The automated
evaluator-smoke.pxt continuation is separate from your ordinary workshop.pxt save.

Owner assessment:

- What already feels useful:
- Most serious mechanical or usability defect:
- Smallest reproducible case:
- Performance observations:
- Accepted limitations:
- Recommended next mission:

Leave the PR in Draft/HOLD until the owner explicitly decides its next
disposition. No part of this checklist authorizes an automatic mainline merge.
