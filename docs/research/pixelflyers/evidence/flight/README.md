---
title: PixelFlyers flight and atmospheric qualification
status: Current
document-kind: evidence
scope: Dated Linux helper and actual-Rapier flight measurements, separate from integrated World, rendering, Windows and owner acceptance
canonical-for: [pixelflyers-flight-evidence]
last-reviewed: 2026-11-30
related-documents: [../../../../systems/pixelflyers-flight.md]
---

# Flight and atmospheric qualification — 30 November 2026

**Disposition: passed in the recorded Linux scope; mission remains Draft/HOLD.**
The [manifest](manifest.json) binds exact test/runtime source hashes, engine,
commands, host and result hashes. The canonical runs use pinned Godot 4.7; the earlier 4.7.2 witness is retained
in `prior-godot-4.7.2` and does not substitute for that pin. The test checkout's context commit is not
substituted for the exact local source hashes. Root integration may produce a
later commit without changing these tested files; if it changes them, rerun.

## Helper invariants

[Force and atmosphere results](force-and-atmosphere-results.json) record 7,264
passed assertions. The independent expected ratios establish:

- Half air density gives half lift and drag at the same state.
- Reducing relative speed from 100 to 80 cells/s gives a 0.64 lift ratio.
- Lift is perpendicular to relative flow; drag opposes it.
- Zero density or co-moving air gives no aerodynamic force.
- Broadside incidence reduces useful lift and increases drag; recovery restores
  the original force without persistent stall state.
- Material area loss reduces effective lifting area; its occupied centroid and
  actual body COM change torque. These helper inputs are declared fixtures, not
  evidence of native material editing.
- Offset-force and control-torque receipts sum to the exact owner force/torque.
- Pump and Unweight leave inertial mass unchanged, including when propulsion
  saturates. Both held restores ordinary gravity.
- Glide, engine removal and cancellation revoke propulsion; held Boost cannot
  retrigger indefinitely. Assistance cannot bypass reduced engine capacity.
- Invalid controls/configuration and nonfinite samples are rejected. Finite
  extreme motion cannot overflow the assisted force calculation.

The 3,600-call compound helper run represents 60 seconds of semantic inputs,
not an actual-body or whole-world soak. Timings are in the JSON and are
measurements of this helper on this host only. The atmosphere samples 2,000
locations. Its scale-height density result independently equals `exp(-1)`;
seeded samples repeat, and the authored thermal core rises at 75 cells/s.

## Actual retained-Rapier qualification

[Rapier flight results](rapier-flight-results.json) record 23,753 passed
assertions using the exact main-pinned Linux library:
`566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`.
The fixture contains a real 16×6 collider, mass 2, inertia 200, and ordinary
CAST_SHAPE CCD. It calls the retained backend's manual step and flush functions;
there is no alternate numerical motion integrator.

The independent one-step oracle applies force 120 for 1/60 second to mass 2 and
measures horizontal velocity 1.0. Torque 1200 applied to inertia 200 measures
angular velocity 0.100000009 rad/s. Gravity-only one-second trials measure
155.99994, 311.99988 and 31.19991 cells/s for ordinary, Pump and Unweight;
simultaneous Pump/Unweight measures the ordinary result. Mass and inertia remain
unchanged in every trial.

### Common-start unpowered comparison

All three start at position (100,100), velocity (160,0), angle -0.1 rad,
mass 2, inertia 200 and the same calm atmosphere, and run 1,200 actual steps.
Only the selected aerodynamic model differs; all propulsion is disabled.

| Model | Horizontal travel in 20 s | Downward travel | Final horizontal speed | Interpretation |
|---|---:|---:|---:|---|
| Thrust model with no power | 648.2 cells | 7,918.0 cells | 0.24 cells/s | No-lift negative control |
| Lumped lift | 1,741.6 cells | 243.6 cells | 81.64 cells/s | Useful unpowered glide at retained attitude |
| Distributed surfaces | 3,104.4 cells | 852.5 cells | 155.74 cells/s | Useful unpowered glide with emergent pitch response |

The distributed model's maximum angular speed is 0.252 rad/s in this case.
This comparison demonstrates different behavior; it does not select a universal
winner or claim real aircraft calibration. Actual material geometry, center of
mass, payload, configuration and environment can change both outcomes.

A separate common-start 600-step lumped trial travels into a rising air mass.
Its endpoint is 743.7 cells higher than the calm comparison, and its final
vertical velocity is -60.90 rather than +14.10 cells/s. The separate airbrake
trial reduces forward travel through physical drag and settles into a steep
descent. It does not set velocity directly.

### High-speed collision

A 16×6 body at 1000 cells/s hits a one-cell-thick static wall. In 60 actual
steps, its center never crosses x=247.5 at a wall centered on x=256. Two real
contacts are observed, and final horizontal speed is below 0.00001 cells/s.
This qualifies this available-collider case. It does **not** qualify delayed
collider preparation, native occupancy sweep or full-world traversal.

### Sustained physical flight

The sustained fixture runs **18,000 actual physics steps, 300 simulated
seconds**, with gusts, turbulence and repeated Pump/Unweight loading. One real
body and collider remain. Maximum speed is 0.609 cells/s; the velocity-assisted
hover drifts approximately 70.6 cells over five simulated minutes. This drift
is reported because hover is velocity assistance, not a position lock.

The JSON records real wall duration, semantic steps per wall second, median/p95
Rapier step cost, ten retained checkpoints and process allocator readings. The
allocator reading includes the bounded 18,000-element test timing history; it
is not an isolated leak measurement. The high headless step rate excludes
native cellular work, publication, rendering and integrated application overhead.
It must not be advertised as large-world CyberSand throughput.

## Reproduction and remaining gates

With source-matched dependencies materialized, run:

```sh
PIXELFLYERS_FLIGHT_REPORT=/tmp/flight-model.json godot --headless --path godot --script res://tests/pixelflyers/test_flight_model.gd
PIXELFLYERS_FLIGHT_REPORT=/tmp/flight-physics.json godot --headless --path godot --script res://tests/pixelflyers/test_flight_physics.gd
```

The physics fixture refuses to qualify any backend other than actual Rapier2D.
The recorded run used an isolated temporary Godot project which preloaded the
identical repository files and pinned library; full-application integration is a
separate gate. Remaining scope includes actual native structural editing,
material conservation, body population/lifecycle, large-world native traversal,
render presentation, Workbench save/load, packaged Windows execution and owner
physical responsiveness/appearance. Passing these flight fixtures alone does not
satisfy those gates or authorize a merge.


## Actual material and catalogue witnesses

[Native material flight](native-material-flight-results.json) passes 2,413
assertions. A native 48×20 aircraft owner contains aluminium and plywood cells.
Removing 33 actual wing cells changes mass from 5.058 to 4.860, moves the native
COM, changes inertia and reduces main-wing occupancy to 30/63. With identical
authored flight parameters and starting motion, initial lift changes from
918.05 to 448.02 force units and aerodynamic torque changes sign. Both real
Rapier trajectories run for 600 steps and diverge substantially. Removed material
remains in the pending native ownership ledger with negligible floating-point
balance error. Geometry rebuild count is one for the intact case and two for
the modified case across all flight ticks. This is an actual material-to-flight
witness, while transfer into the surrounding native World is separately tested.

[Catalogue qualification](catalogue-flight-results.json) passes 55,335
assertions across **23 actual 1,200-step cases** using the authored ten-aircraft
catalogue, its real native structures, compound colliders, payload mass, COM and
inertia. Each aircraft runs powered/unpowered; ALBATROSS, STRATUS and ICARUS
also run full-throttle cases. Every powered fixed-wing craft retains meaningful
forward travel without uncontrolled pitching; every unpowered winged craft
retains useful forward glide. The hover cases use a fixed manually authored
weight-balancing throttle, not a positional lock or auto-hover substitute.

Development results are preserved in `development/`. Attempt 1 lacked a
straight-thrust handling gate and its broad finite-motion pass was insufficient:
powered craft could loop. Attempt 2 adds that gate and records three failures;
attempt 3 records the remaining ICARUS full-throttle failure. The final source
repairs the causes: the authored engine line passes through the initially loaded
COM, the lumped model defaults to a central resultant, and distributed aircraft
receive engine envelopes compatible with their measured aerodynamic trim.
ALBATROSS/STRATUS/ICARUS maximum thrust is 360/460/320 respectively. Their engine
mounts remain fixed after cargo release or material loss, so later COM shifts
still produce real propulsion torque. KESTREL keeps its high-thrust research
role; the models are mechanically differentiated rather than cosmetic copies.

Catalogue record/state validation additionally refuses nonfinite mass, Boolean
capacity/version and invalid identities without partially accepting a catalogue.
These tests still exclude the native world surrounding the aircraft, Workbench
presentation, packaging and Windows owner evaluation.
