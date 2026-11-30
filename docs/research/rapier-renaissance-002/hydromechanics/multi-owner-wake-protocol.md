---
title: Pre-execution protocol for the global bounded wake workload
status: Current
document-kind: reference
canonical-for: [rr002-hydro-multi-owner-wake-protocol]
scope: Source-derived prediction and prepared native apparatus; native execution remains separately reported
last-reviewed: 2026-11-30
related-documents: [README.md, surface-and-wake-controls.md, requirements-and-opportunities.md]
---

# An equivalent cover can consume the global wake budget differently

This protocol and its numerical predictions were recorded before running the new multi-owner native apparatus. The existing single-owner replay matches all twelve retained native records. The next discriminating question is whether internal proxy seams consume the shared candidate-attempt budget sufficiently to alter which physical owners receive feedback. This is a prediction at this checkpoint, not a newly measured multi-body result.

## Fixed workload and causal contrast

Eight separate 32×16 solids occupy a fixed pool, at x = 64, 144, 224, 304 and y = 136, 184. Every owner has mass 20, inertia `20*(32²+16²)/12`, angle and angular velocity zero. The uniform initial Water is stationary and each body's already occupied cells are Empty before the measured preparation, so displacement/ejection is excluded. The exact same eight solids are represented either as one rectangle each or eight adjacent 4×16 columns each.

Both covers have identical exterior wake candidate positions in this geometry. The single cover visits 48 candidates per owner. The column cover visits 160: 48 exterior Water faces and 112 attempts at internal blocked seams. Neither reaches its 64-eligible-face budget. Eight single covers use 384 attempts, while eight column covers would require 1,280, exceeding the unchanged global 1,024-attempt budget. The native source walks the owner array in ID order and stops when that shared bound is reached. [Source traversal](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/native_extension/water_driver_coupling.inc)

The native sample has eight physical owners and either eight or 64 proxies. Those counts fit the source's default authored eight-actor/64-body/64-proxy budgets, although this direct native fixture does not launch the authored application. Native maximum capacity is separately 4,096 owners/proxies with at most eight proxies per compound owner; that limit is not a throughput claim. [Authored capacity](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/scripts/workbench_sandbox_capacity.gd) · [Native admission](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/native_extension/workbench_granular_coupling.inc)

## Recorded source-model predictions

The [model](../../../../tools/rapier_renaissance_002/hydromechanics/multi_owner_wake_model.py) composes the verified single-owner source replay for spatially separated bodies. Seven cases and 25 mathematical checks pass; their [metadata](evidence/multi-owner-prediction-02/multi-owner-metadata.json) explicitly has no observed native raw input. The [complete predictions](evidence/multi-owner-prediction-02/multi-owner-predictions.json.gz) retain all predicted face fluxes and force observations.

| Condition | Predicted changed faces by owner visitation order | Predicted consequence |
|---|---|---|
| Current, either cover | 0, 0, 0, 0, 0, 0, 0, 0 | Equal stationary-field resistance, no feedback |
| Wave, one rectangle per body | 48, 48, 48, 48, 48, 48, 48, 48 | Every owner receives the same full boundary pass |
| Wave, eight columns per body | 48, 48, 48, 48, 48, 48, 22, 0 | Final owner is unvisited; penultimate feedback is partial |
| Wave, columns, reversed owner IDs | Same visitation counts, different physical recipients | Allocation follows owner order, not spatial need |
| Wave, columns, first six physical bodies stationary | 0, 0, 0, 0, 0, 0, 22, 0 | Stationary bodies still consume attempts before zero impulse is discovered |
| Same velocities, reversed owner IDs | 48, 48, 0, 0, 0, 0, 0, 0 | The two moving bodies receive full feedback when visited first |

The two source-model resistance levels at speed 20 are approximately −1.6755942 with complete feedback and −1.7920 without the right-side sampled feedback. All owners still receive their hydromechanical *observations*; the budget bounds the feedback-writing pass. A missed wake pass is not a missing buoyancy response. The solids are fully submerged for the instrument, and this mass/area pair is not claimed to be at floating equilibrium.

The stationary-prefix control concerns prescribed zero point velocity in initially stationary Water. It does not establish that simply skipping sleeping or motionless bodies would be safe in flowing Water: a stationary boundary may still need to resist and alter a moving fluid.

## Planned native observation and interpretation

The prepared [native probe](../../../../tools/rapier_renaissance_002/hydromechanics/hydro_multi_owner_wake_probe.gd) uses the same source-matched supplementary diagnostic library, no Rapier and no native World tick. It records every owner's physical identity, every local nonzero face flux, response components, exact Boolean union-mask hash, global budget diagnostics and unchanged Water quantity. It requires zero overlap displacement/correction and inactive wrench caps. Reversing owner IDs preserves physical instance identity and position, so changed recipients can be identified directly.

Use the ordinary adapter runner with this probe after the coordinated application timing interval. Then rerun `multi_owner_wake_model.py` with `--observed` pointing to the new JSONL. That independent comparison checks every recorded face and the response/mean-flow values against the previously recorded prediction. Preserve any parse, admission or mismatch failure as evidence rather than silently changing the predicted rule.

A positive result would support a bounded geometry-derived allocation investigation, not a production budget increase. Candidate evaluation must keep the total work bound while testing spatial coverage, fairness among owners, relative fluid motion, rotation and active materials. The larger unresolved requirement is to define what a truncated feedback pass should mean physically and how authoring/telemetry should expose it.
