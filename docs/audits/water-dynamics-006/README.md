---
title: Water Dynamics Renaissance 006 — source checkpoint
status: Planned
document-kind: evidence
scope: Draft Water Lab profiles, matched authored scenes, native comparison apparatus and unexecuted qualification
canonical-for: []
last-reviewed: 2026-12-05
related-documents: [../../operations/workbench-water-lab.md, ../../architecture/pressure-optimization.md, ../../architecture/wave-flow-v1.md]
---

# Water Dynamics Renaissance 006 — source checkpoint

Experimental / Draft / HOLD. Base: `05e8049054bc3b7ef8c87a809ffd1c57fcba972e` (accepted #920, includes #679).
No merge, Ready promotion, launch change, or alteration to #922/#929/#932/#923.

## Scope

Eleven new ordinary editable starts, the existing four retained; eleven explicit
profile requests in the Water Lab. PF controls use existing laws and numeric
pour bounds. Gas settings are retained in UI (native comparison gas is off).
Wave Fast Lip uses the #922 point; balanced lip is an experimental compromise,
not evidence of better feel. The adapter adds the narrow #922 high-rate spill
pool rule; no cell storage, core law, worker cap or terrain rectangle changes.
No global material interactions changed. Bulk PF retains its documented
absence of the Water per-cell reaction/mixing kernel.

Native files contain nonoverlapping rectangles derived from the same ordered
stamps as the interactive starts. Native benchmark uses real World ticks, not
an application or Rapier surrogate. Oil, vegetation, Sand and cavern geometry
are witnesses, not proof of support by every law. All timings and quantity
claims require executed evidence.

## Reproduction

Build the existing `native/bench/pf_renaissance_bench.cpp` driver with the
repository native source list and the same flags as the #920 audit. Run:

```sh
python tools/water_dynamics/run_comparison.py PATH_TO_BENCH fresh-output --scene gorge-006-canvas canal-006-canvas --workers 1 4 6 --ticks 600 --repeat 2
```

The full default matrix includes all eleven starts and eleven profiles; choose
`--fine 0 1` for a separate opt-in scheduling-geometry investigation. The
driver enforces quantity accounting at the final tick and at behavior samples.
Performance and spatial diagnostic lanes are separate. Upper-half and fixed source-region mass are net drawdown proxies, not actual
flux through an instrumented lip; centroid and bounding extent do not measure
wave velocity. Parcel velocity maxima are separate from grid flow. Record initial quantity, per-tick
active chunks/blocks, p50/p95/p99, ballistic occupancy, visible/overfill/parcel
ledger and raw logs. No cross-law hash equivalence is claimed. No numeric
acceptance threshold has been changed.

Godot authored recipe structural test:
`godot --headless --path godot --script res://tests/test_water_dynamics_gallery.gd`.
Actual application: use the Water Lab, select and Stage a profile, Load / reset
the same scene, confirm native readback, measure frame pacing and capture
concurrent native ledgers. Save before replacing a canvas. Compare only matched
gas policy and worker/core geometry. Runtime source-match is mandatory.

## Source-scoped CI campaign

The branch-local push workflow `water-dynamics-006-native.yml` checks the
canonical gallery and compiles the real native benchmark on Ubuntu 24.04.
It runs compact and large scenes across the eleven profiles and captures raw
timings, configuration, geometry and quantity records. The short campaign is
not a substitute for the full 600-tick counterbalanced matrix or actual
application qualification. Artifacts are CI-only; no published runtime,
production default, or merge authority is granted.

## Original campaign recovery (2026-12-05)

[Independent reduction and retained trade-offs](campaign-47511385100.md). Original five-job run passed at `f9c8c7efc1a0a17f0d01b30fcadb90cfb31efc03`; all five archives were downloaded and SHA-256 verified. Historical checkpoint below retains its original NOT RUN scope.

## Sustained comparative decision (2026-12-05)

See [frozen sustained decision and independent raw readback](sustained-decision-54f5c626.md). Original exact head passes all three campaigns; the existing owner ZIP remains the delivered candidate. New core sampling-prune trial is compile-time opt-in only and requires separate paired qualification.

## Status and handoffs

- Gallery and profile source: authored; engine compilation, stage/apply tests,
  native comparison, owner feel and Windows evaluator **NOT RUN** at this
  checkpoint. Local checkout blocked by DNS; Godot unavailable.
- No new performance or material-interaction claims. Prior #922 data is
  historical only; #929 publication holds remain separate.
- ObjectShard and vehicles: use existing coherent-body coupling; no new shape
  representation or impulses. Actual body impact qualification remains open.
- Megaflora: gallery Plant/Sand witnesses only; no botanical or sediment law.
- Cumulative/Web–Desktop: adopt individual reviewed changes only after
  source-matched runtime builds, save/restore and native/application tests.
- Salva remains independent.

Pending: application profile round trips, applied numeric readback, per-scene
discharge/crest/reflection instrumentation, cross-worker conservation,
source-matched runtime publication and portable Windows evaluator.
