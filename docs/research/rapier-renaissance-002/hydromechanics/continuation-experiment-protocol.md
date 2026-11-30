---
title: Native Water continuation and bounded wake experiment protocol
status: Current
document-kind: reference
canonical-for: [rr002-hydromechanics-continuation-experiment-protocol]
scope: Prospective causal protocol for isolated research variants; results are recorded separately
last-reviewed: 2026-11-30
related-documents: [README.md, native-active-environments.md, source-models.md]
---

# Continuation and boundary-sampling controls

This checkpoint records the next experiments before execution. It does not turn predictions into observations. Previous [dry-mask evidence](native-active-environments.md) establishes redundant work and a later material-state difference, but its differing mask protocols continue after reactivation. The computational cross-review correctly identified that this does not isolate the idle prefix.

**Execution follow-up:** this prospective protocol is preserved. Completed [continuation-phase findings](continuation-phase-findings.md) and [surface/wake/property findings](surface-and-wake-controls.md) record the actual observations, a failed research build and the gated first wake attempt separately.

## Common-suffix native World experiment

All four conditions start from the same accepted-main native source, world cells, transient mask and seed/configuration. At semantic tick 240, four full Water cells are inserted at x=80…83, y=159 above the settled pool. The dry body mask remains 28 cells away from Water. The bounded run ends after tick 359. All writes use the normal native APIs, with no Godot or Rapier.

| Protocol | Idle prefix, ticks 0…239 | Active suffix, ticks 240…359 | Causal use |
|---|---|---|---|
| `static` | Clear and reinstall identical mask each tick | Same repeated installation | Original repeated control |
| `static_retained` | Install once, then reset contact observations only | Same retained mask | Original retained control |
| `static_to_retained` | Repeated installation | Retain mask | Compare with `static_retained` under a common active suffix |
| `retained_to_static` | Retain mask | Repeated installation | Compare with `static` under a common active suffix |

Capture the prefix content/physical hashes, cumulative Wave rounds, per-tick content hashes after warm-up, exact final cell changes from the common initial world, retained face flux and all existing quantity/contact diagnostics. The reduction computes differing cells, differing material/state/temperature fields, Water quantity L1 distance, spatial first-moment differences and the first divergent tick. Full per-cell differences remain available rather than reducing the conclusion to one hash.

Per-tick cell-content hashing is outside the timer but can perturb cache state. These runs investigate causality; do not directly compare their timings with the earlier lightly instrumented benchmark. The runner records that limitation.

## Explicit Wave-phase intervention

Accepted-main [`world_wave.inc`](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/src/world_wave.inc) returns before advancing `state.round` when no Wave tasks exist. A live round advances this phase and the diagnostic round count. The phase participates in integer transfer rounding and other continuation choices, including bounded spill selection. Thus physically idle extra work can change a future computational trajectory without changing current material contents.

The research [patcher](../../../../tools/rapier_renaissance_002/hydromechanics/wave_phase_intervention.py) copies native source into a separate build directory and adds only an explicitly guarded phase getter/setter. It records original and patched file hashes and exact insertions. Repository native source and accepted binaries remain unchanged. This is a distinct diagnostic runtime, not an accepted rebuild or proposed production API.

First run the instrumented variant with reset `-1`, which reads but does not change the phase. Compare its cell/flux/physical results with the unchanged-source diagnostic. Then set only `state.round` to the same declared value in all four arms immediately before the common material insertion. Do not reset diagnostics, cells, retained flux, wake eligibility, caches, random state or material scheduling. Record actual phase before/after/final values.

If common-suffix differences disappear when this one state variable is aligned, the phase is sufficient to account for those differences in this bounded fixture. If they remain, inspect wake/cache eligibility and ongoing boundary work. Either outcome is narrower than a claim that retained masks are a semantics-preserving production optimisation. A production successor must decide which simulation clock should own the phase and qualify contact, pressure, flux, activity and persistence contracts.

## Supplementary native surface and wake controls

The [surface probe](../../../../tools/rapier_renaissance_002/hydromechanics/hydro_surface_probe.gd) uses the exact source-matched Pixelboats diagnostic native, fixed Current Water and no Rapier or native tick. It compares wet versus dry frame cavities, equivalent solid covers in moving/rotating poses, resistance-only kinetic-energy change, density and timestep/capacity controls. These cases test the observation and force model without Wave feedback. A dry cavity is not a declared trapped-air compartment.

The [wake-order probe](../../../../tools/rapier_renaissance_002/hydromechanics/hydro_wake_order_probe.gd) represents the same 128×64 solid as one rectangle or eight vertical rectangles traversed in opposing orders. Current controls disable wake; Wave controls permit the existing bounded preparation-time feedback. All use the same pose, velocity, mass, inertia and union mask, with no World tick or Rapier step. Record actual changed face coordinates and flux, not only wake counts. This asks whether bounded feedback depends on an incidental proxy traversal order; it does not claim reciprocal fluid/body momentum conservation.

## Backend property readback

The structural reviewer requested actual body mass, inertia, local COM, effective gravity, damping and sleep state in the trajectory apparatus. A small `--readback-only` mode creates the four equivalent covers, advances two physical steps and records these properties after the first step. The existing long-trajectory records remain unchanged. This supplementary observation can strengthen their common-body-property control without pretending the readbacks were present in the earlier raw data.
