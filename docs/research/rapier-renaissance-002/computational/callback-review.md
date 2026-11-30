---
title: RR002 independent callback-cadence evidence review
status: Current
document-kind: reference
scope: Six ordinary-Workbench runs, retained state/work agreement and inclusive timing interpretation
related-documents: [README.md, cross-review.md, interface-inventory.md]
last-reviewed: 2026-11-30
---

# Callback cadence changes wall throughput while retaining observed semantics

The principal's `callback-cadence-01` campaign compares the existing Engine Lab
callback control at 60, 120 and 240 Hz, with two mirrored-order repetitions and
the main-loop cap fixed at 240. Each run completes the same 600 measured physical
steps after the same warm-up. This is different from the preceding experiment
that changed only the main-loop maximum FPS.

## Independent equality check

The [independent reducer](../../../../tools/rapier_renaissance_002/computational/review_application_campaign.py)
read all six raw records and retained their SHA-256 identities in
[callback-independent-review.json](evidence/callback-independent-review.json).
All six selected 600-step traces are exactly equal, including:

- All 24 bodies' recorded positions, rotations, linear/angular velocities and
  reported sleeping flags at every completed step.
- Every retained response action for all 24 bodies, with all 86,400 body ages
  equal to zero and all 3,600 response batches explicitly associated with their
  observed snapshot/epoch.
- Native tick and consumed/completed sample clocks, material phase-job/scanned
  counters, contacts, displacement and unresolved outcomes.
- Newly captured Wave work fields: ticks, rounds, last tasks/solved chunks,
  active/resident chunk counts, Water quantities/cell counts, capacity refusals
  and completed tick.

The combined selected trace hash is
`ab066a034b1627c8e62280578baacd5eb6acc0f44fe930a5f2bc0bfc2fb95c29`.
The preceding narrower review, before adding Wave fields, produced
`cadc3549c6359f9cb95a31ee684bb3a982038f5ec7e23ea3af76913f58a0add4`;
those hashes intentionally describe different selections. Worker-participation
and storage observations are not silently called physical state. This comparison
does not include a full native cell-state digest, hidden caches or cross-platform
replay, so it is an observed-trace agreement result rather than complete-state
equivalence.

## Timing and resource observations

Values below list both independent runs rather than presenting a two-run sample
as a population estimate. The last column is average occupied cores over the
whole Godot process, including startup, admission, warm-up and teardown; it is
not measured-window CPU utilization.

| Requested callback Hz | Completed physical steps/s | Native-call median, ms | Native-completion to physical-completion median, ms | Whole-process CPU/wall |
|---:|---|---|---|---|
| 60 | 28.87, 29.85 | 11.345, 11.559 | 16.451, 16.373 | 1.371, 1.347 |
| 120 | 37.13, 33.33 | 11.205, 12.447 | 9.863, 11.373 | 1.501, 1.494 |
| 240 | 34.52, 35.74 | 13.212, 13.586 | 10.402, 9.101 | 1.618, 1.614 |

Across the six runs, publication itself has a median interval of 1.341–1.431 ms;
publication completion to the next native-call start is 1.808–2.029 ms. These
new endpoint observations separate part of the earlier physical-completion to
native-start interval, without identifying every operation inside it. In
particular native preparation of the next sample can occur before the timed
native material tick begins.

The native-completion to physical-completion interval is inclusive of coupling
result capture/publication, Main-thread processing, owner/callback gates and the
Rapier transaction. It is not a pure sleep or synchronization timer. The
algebraic adjacent-step clock partition is retained in the independent reduction;
adding marginal medians is not a valid way to reconstruct its total median.

## Supported interpretation

The accepted
[`engine_lab_set_rapier_hz`](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/main.gd#L5566-L5570)
changes `Engine.physics_ticks_per_second`. The bridge's
[`fixed_delta`](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/rapier_physics_bridge.gd#L164-L172)
uses the unchanged project tick-rate setting, preserving 1/60 second per actual
manual simulation step here. Higher callback rate changes opportunities to
consume ready work and therefore wall-clock simulation speed; it does not make
the physical timestep smaller in this experiment.

The controlled intervention, lower inclusive completion gap and exact selected
trace agreement support an application callback/scheduling contribution to the
roughly 30-step/s baseline. They do not establish the fraction attributable to
each gate or demonstrate a pure physics-engine capacity limit. The 120 and
240 Hz completion ranges overlap, and the higher rate incurs more whole-process
CPU demand in these runs. No best production callback setting is selected.

Windows owner hardware, rendered frame pacing, input-to-display latency and
long-running mixed edits remain separate qualification questions. The
longitudinal and residency instruments require their own completed-step,
epoch and sampling checks before applying these conclusions to longer sessions.
