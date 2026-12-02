---
title: PixelFlyers flight and atmospheric qualification
status: Current
document-kind: evidence
scope: Dated Linux and Windows flight, material and integrated-world evidence, with explicit runtime identities and separate owner physical acceptance
canonical-for: [pixelflyers-flight-evidence]
last-reviewed: 2026-12-02
related-documents: [../../../../systems/pixelflyers-flight.md]
---

# Flight and atmospheric qualification — 30 November–1 December 2026

**Disposition: passed in the recorded platform and runtime scopes; mission remains Draft/HOLD.**
The original Linux [manifest](manifest.json) binds exact test/runtime source hashes, engine,
commands, host and result hashes. The canonical runs use pinned Godot 4.7; the earlier 4.7.2 witness is retained
in `prior-godot-4.7.2` and does not substitute for that pin. The test checkout's context commit is not
substituted for the exact local source hashes. Root integration may produce a
later commit without changing these tested files; if it changes them, rerun.

## Aerogenesis II specialist development checkpoint — 2 December 2026

The [Alpha development receipt](aerogenesis-002-alpha-development.json) binds
`e6ebd4420675c7ee25c1ce52cd597447d53416b7` script/test sources to the pinned Godot
4.7 engine, repaired Rapier runtime and the principal's compatible native
development build. All four lanes pass: force helper 7,477 assertions, actual
Rapier 100,720, native material flight 27,491 and the unchanged ten-aircraft
catalogue regression 55,364. This totals 191,052 assertions. The native extension
is explicitly a later principal integration build compiled with local GCC14;
this receipt does not reattest tracked runtime provenance or replace the final
hosted source-bound build.

The new witnesses measure local surface airflow during rotation, native linkage
and spar loss, partial propulsion loss, retained attached-skin drag, recoverable
progressive wing damage, actuator continuation and unpowered glide assistance.
The stock ZEPHYR's ten-second matched flights finish 319.88 cells higher in the
thermal and 372.82 cells lower in the downdraft than the calm reference. Its
finite propagated gust retires before the endpoint while leaving a 44.98-cell
forward-travel difference. These are actual body trajectories with zero engine
thrust and zero translational assistance. The same native aircraft and authored
profile run each weather case.

The stock ALBATROSS retains controllable bounded flight after two native wing
cuts: supported wing fraction changes from 1 to 0.9091, mass from 2.8 to 2.7230,
and six removed cells remain in the accounted outbox. Its peak attitude-target
error is 0.0981 rad during the fifteen-second witness. This qualifies a specific
recoverable damage case, not universal crash recovery or landing. Initial new
test expectations about tail support were corrected against actual native
topology; the original failure and reason are retained in the receipt. Existing
acceptance thresholds and catalogue coefficients remain unchanged.

The receipt keeps all catalogue endpoints and measured helper/physics timings.
The tests do not include the main cellular World, rendered application pacing,
Water or terrain landing, fragment adoption, Windows package execution or owner
physical acceptance. Those remain separate combined-host and delivery gates.

The subsequent [handling addendum](aerogenesis-002-handling-addendum.json) records
the optional 0–1 assistance scale, matched air-relative headwind/tailwind flights,
actual high-incidence recovery and the ordinary rig's COM/per-surface sampling.
The helper, actual Rapier, native material and catalogue lanes pass 7,515,
103,726, 37,724 and 55,364 assertions respectively. A separate 65-assertion test
executes the principal's actual `AircraftRig` and verifies central sampling after
ballast and native wing changes, rotating surface-point airflow and first-step
force integration. Its exact principal source hashes are recorded separately
from Alpha's worktree.

At equal initial airspeed, ±20-cells/s ambient wind changes ten-second ground
travel by the expected ±200 cells within 0.004 cells, while pitch and air-relative
motion agree. Zero assistance reproduces the manual disturbed-glide trajectory;
half/full assistance reduce accumulated pitch error from 3.0701 rad·s to
0.9817/0.5592 rad·s. The stock glider's main wing begins the stall witness at
1.07-rad incidence. Both held-target and nose-down cases recover naturally;
the tested bounded nose-down command begins sustained attached flow at step 9,
versus step 115 for the held-target case. This is one authored planar recovery
witness and does not claim calibrated aircraft behavior or a terrain landing.

The [rotational drag correction](aerogenesis-002-drag-budget.json) preserves a
demonstrated negative result: an admitted high-drag off-centre surface increased
actual Rapier kinetic energy from 9.0000 to 66.5983 authored energy units in one
step when its drag budget used linear mass alone. Including actual rotational
response in the point effective mass changes that endpoint to 2.0880. The same
actual-body test source fails before the correction and passes after it. The
four retained suites pass 204,338 assertions; all 23 catalogue endpoints, 14
native material/weather/stall endpoints and 10 other directly recorded Rapier
endpoints compare exactly unchanged. This qualifies the discrete isolated-drag
defect and its correction without changing catalogue coefficients or loosening
existing acceptance thresholds.

The [ordinary glider-launch receipt](aerogenesis-002-ordinary-glider-launch.json)
adds the actual production CLI, full 8192×1024 Thermal Frontier and ordinary
native/Rapier host. Its 1,715 checks pass against fourteen source files and
engine/native/Rapier hashes that remain unchanged during execution. The stock
ZEPHYR travels 785.31 cells in the first 360 physical steps, encounters rising
air reaching −42.10 cells/s, and retains its material structure. Its engine and
translational assistance remain zero. Live owner controls then run 120 steps
at half assistance and 60 in manual; the common weather clock reaches nine
seconds and both production-launch and focused-headless owners fully retire.
The source-hash overlay uses the principal integration worktree and its same
GCC14 development native build; this is not a final hosted exact-commit or
physical Windows acceptance claim. The 31.72-second elapsed run includes two
launcher constructions and teardown, not a rendering-FPS measurement.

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


## Pinned Windows evidence review — source 72f2a1b

The [extracted review record](windows-72f2-flight-review.json) binds this review
to source `72f2a1b7022e3a3a71c061ba2c25fd018b4847d7` and the
[successful original Windows job](https://github.com/techrote/cybersand/actions/runs/46554436424/job/142328315778).
Godot is **4.7 stable**, with the recorded Windows Rapier and native DLL hashes.
The native hash is identical at the beginning and end of the host suite.
Actual flight physics passes 23,753 assertions; the expanded actual Workbench
host passes 239 checks. The record includes both original per-suite log hashes.

The common-start unpowered comparison repeats the earlier results: after
1,200 physical steps, the no-lift control travels 648.197 cells horizontally
and falls 7,917.963; lumped lift travels 1,741.578 and falls 243.597; distributed
surfaces travel 3,104.421 and fall 852.489. Lumped lift acts at COM and retains
the initial attitude, while the distributed craft changes pitch and reaches
0.251962 rad/s maximum angular speed. These are useful differences between
the retained game-scale approximations, not calibrated real-aircraft glide
ratios or evidence that one model is universally superior.

### Actual native-terrain contact

Four fresh 512×512 host cases launch an ordinary material WISP at 4,000 cells/s
and then use its stock flight forces. The x/y clear controls cross the future
wall location. The x/y one-cell Wall controls include eight real terrain
colliders and retain the seven actual aircraft shapes. Measured travel in one
step is 66.510/66.538 cells, beyond the complete 38/11-cell aircraft extent.
The maximum leading edges are 255.97557 and 256.19974 against a wall occupying
[256,257]. Neither aircraft crosses its far face. The vertical case includes
**0.19974 cell of penetration**; this is not a zero-penetration result.

The wall cases rebound with finite velocities rather than being stopped by a
test-authored velocity assignment. Six actual native and physical steps occur
in each case, with five loop pose observations, a final bounds observation,
and no missing observed publication. This qualifies combined native material
response and Rapier shape CCD against available terrain, not delayed collider
preparation or every collision orientation.

### Actual mixed World operation

The enclosed AEROLAB runs **6,000 physical and 6,001 native steps**, keeping one
session and physical epoch. Four aircraft and one actual detached material
fragment remain as five rigid bodies with 17 body shapes. There are 5,997
observed completed states, no missing observed poses, no faults and a maximum
speed of 253.910 cells/s. NIMBUS releases all 256 owned Water cells; its ledger
closes with zero stock and no collection. This is finite-stock dispensing
during sustained operation, not continuous emission for all 6,000 steps.

The 100 simulated seconds take **115.889308 wall seconds**, or 51.773542 semantic
steps/s on this hosted Windows worker. Observed worker-step median/p95/p99 is
7.049/8.169/8.760 ms; the corresponding Rapier durations are 0.119/0.167/0.190 ms.
Mutable-terrain colliders change from 50 to 60 while body shapes stay at 17.
Godot tracked allocation grows by 3,388,202 bytes, including bounded fixture
history and caches; this is not RSS or proof of an asymptotic memory plateau.
The result qualifies integrated operation, not continuous airborne flight for
every aircraft, rendered 60 FPS, or performance on the owner's Windows PC.

## Ten-aircraft compatibility preflight — 1 December 2026

[The scoped preflight record](mixed-population-compatibility-2026-12-01.json)
retains a **Godot 4.7.2 compatibility run**, separately from the pinned 4.7
qualification above. The updated actual-Rapier suite passed **95,783 assertions**
with no failures. Its existing 18,000-step flight witness remains unchanged.
The additional case admits all ten catalogue aircraft through production
`AircraftRig.configure`, including their native material geometry, payload mass,
compound colliders and selected flight model. Each aircraft samples a separately
seeded gust field. The test uses hover or attitude assistance and bounded
Pump, Unweight, Brace and Boost input sequences.

Across **1,800 shared physics steps / 30 simulated seconds**, the ten aircraft
receive 18,000 production updates. Actual backend counts remain **10 bodies,
42 shapes and zero joints**; teardown returns all three counts exactly to their
zero baseline. Every step checks finite physical state, unchanged per-aircraft
mass and inertia, and the configured acceleration/torque limits. The largest
observed speed is 640.052 cells/s and angular speed is 0.55746 rad/s.

The mixed case takes 8.365268 wall seconds on the constrained shared Linux host;
the whole suite takes 12.933061 seconds. Median/p95 ten-aircraft update batches
are 2.646/5.829 ms, including the fixture's assertions. Median/p95 Rapier step
and query flush costs are 0.227/4.427 ms. The record retains maximum wall-latency
samples and six population checkpoints; these are measured shared-host timings,
not isolated aerodynamic costs or an owner-PC performance prediction.

This case has no cellular World, terrain, rendering or intended aircraft-to-
aircraft contact. It does not qualify a ten-aircraft integrated World. Its
allocator readings are Godot tracked allocation, not process RSS. The terminal
record binds test, flight, atmosphere, rig, catalogue and Rapier hashes; the
complete local application tree and native runtime hash were not independently
captured in this compatibility record. The required pinned Godot 4.7, source-
bound CI execution remains a separate gate.

## Reproduction and remaining gates

With source-matched dependencies materialized, run:

```sh
PIXELFLYERS_FLIGHT_REPORT=/tmp/flight-model.json godot --headless --path godot --script res://tests/pixelflyers/test_flight_model.gd
PIXELFLYERS_FLIGHT_REPORT=/tmp/flight-physics.json godot --headless --path godot --script res://tests/pixelflyers/test_flight_physics.gd
```

The physics fixture refuses to qualify any backend other than actual Rapier2D.
The force/physics/catalogue fixtures use an isolated temporary Godot project
preloading identical repository files and the pinned library. The live cargo
and route fixtures run the actual repository AircraftRig in its project. Native
structural editing and explicit World transfer are qualified below. Integrated
body population/lifecycle, large-world native traversal, render presentation,
Workbench save/load, packaged Windows execution and owner physical evaluation
remain separate gates. Passing these fixtures does not authorize a merge.


## Actual material and catalogue witnesses

[Native material flight](native-material-flight-results.json) passes 4,227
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

A third case removes those same 33 cells **during flight at step 180**, replaces
actual Rapier colliders at an inactive-space boundary, updates mass/COM/inertia,
and continues to step 900. Origin, orientation and angular velocity are continuous.
Maximum surviving material-point velocity error is 0.000003815 cells/s. The native
outbox owns removed mass 0.198. Assigning pending parcels their pre-cut rigid-field
velocity closes linear/angular momentum accounting within 0.00003412/0.00001624,
including each square cell's spin inertia. This oracle does **not** claim that
later at-rest World deposition preserves momentum. The damaged path changes
substantially and remains finite; post-damage stability is not promised. Exactly
two geometry builds occur across the complete 900-step run.

[Catalogue qualification](catalogue-flight-results.json) passes 55,360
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
Limitations match Workbench's array contract; environmental reaction opt-in is a
strict Boolean, false by default. These catalogue cases exclude the surrounding
native World, Workbench presentation, packaging and Windows owner evaluation.

## Live cargo and acknowledgement boundaries

[Live flight mass results](live-flight-mass-results.json) pass **1,550 checks**
through actual AircraftRig, Rapier, PayloadOwner and native cellular World. The
body rotates at 1.3 rad/s while Water leaves its compartment. The first four-cell
transfer changes mass 5.248 to 5.216; further release/collection updates actual
Rapier mass, inertia and COM. Surviving material-point velocity stays continuous
within 0.000016 cells/s. Accepted transfers do not change body origin/orientation.

This discovered an integration defect: the worker wrapped its one-million-value
counter, while the aircraft treated zero as stale forever. At 60 samples/second
that occurs after about 4 hours 38 minutes. The corrected owner uses the worker's
modular freshness rule. The test injects near-boundary serials; it is **not** a
four-hour soak. Actual transfers across 999998, 999999, 0, 1 and 2 now remain
consistent. Duplicates, out-of-range values, pre-wrap packets and ambiguous
half-window packets cannot restore old stock or change physical state. The
initial failure remains in `development/live-mass-before-wrap-fix.json`.

A second native witness delivers two removed wing cells in split batches. The
second actual worker receipt combines an old acknowledgement with a newly
delivered parcel. The aircraft settles only the parcel still owned by its
outbox. Both materials exist in native World cells, the outbox drains, exactly
two cells are released, and neither body mass nor released material is debited
twice. Later repeated receipts remain safe.

The actual rig continues through clear, crosswind, thermal, storm and shear
fields after cargo changes. Assistance-only hover consumes finite energy.
Exhaustion disables manual and assisted propulsion; cancellation clears sustained
force/torque and held controls. This excludes World/body contact and rendered
Workbench operation. Emitted whole cells start at rest under the transfer contract.

## Force-only route calibration

[Flight route results](flight-route-results.json) pass **5,113 checks** with
actual AircraftRig, native aircraft geometry and Rapier, using precise SKYLINE
and STRATOS atmosphere configurations. They provide reproducible inputs for
the separate full-host traversal qualification:

| Route | Explicit setup; W held throughout | Steps | Destination | Peak speed |
|---|---|---:|---|---:|
| SKYLINE reduced thrust | KESTREL, default spawn, max thrust 210, trim 0.20, manual | 1,732 | (7901.73, 169.24) | 265.66 cells/s |
| SKYLINE high speed | KESTREL, authored initial y=280, stock thrust 2100, trim 0.74, altitude assistance | 550 | (7911.07, 260.84) | 846.86 cells/s |
| STRATOS vertical | HELIX, default spawn, stock thrust, ordinary gravity, attitude assistance | 265 | (482.72, 197.64) | 549.01 cells/s |

These routes do not use pose steering, velocity writes, Boost or global-gravity
changes. The first explicitly reduces thrust for a longer traversal; it is not
a stock maximum-speed result. The high-speed route stays at y=260.29–280.0 while
sampling the ridge updraft. The vertical route rises more than 1,500 cells through
changing density and wind shear. Every semantic step is checked against authored
Wall rectangles expanded by the complete aircraft box. That is a route-planning
approximation, not proof of native collider availability or collision correctness.
These fixtures do not allocate the large native worlds. Only full-host witnesses
can qualify traversal, region activity, publication and terrain/material contact.

## Opt-in Water hydromechanics and PELICAN calibration

The reviewed companion hydromechanical core is selectively ported from
`59913b22bfd2bd653718c95fc203d3cb18967d03`, without boat controls or Water drivers.
`hydromechanics-native-build.json` binds the clean 119-file native source roster
at `6aa0e3d8e4787a6924067dd9af0f7f8e838348a0` to the diagnostic Linux runtime
`8225d836469c391130b58601938e7993f6024e0f66d650da82c69485a5cdf9c6`.
The build records GCC 14.2 toolchain drift; it is not a pinned release build.

`native-hydromechanics-properties.json` records **6,019 passing checks** in both
normal and ASAN/UBSAN executions. LeakSanitizer is explicitly unavailable under
the executor's ptrace environment; its failed invocation is retained and is not
reported as a leak pass.

The actual Water calibration uses native material geometry, the actual
AircraftRig, native CurrentWater and Rapier, with no scripted position changes.
Nine cases each run at least 600 physical steps. The initial narrow pontoon
produced buoyancy but allowed a nose-down attitude; that result remains in
`development/hydro-narrow-pontoon.json`. Authoring a real 44 by 8 cell pontoon,
while preserving loaded mass **5.024** and fluid density **0.02**, produced the
following measured results in the **31,533-check** calibration retained as
`development/hydro-broad-pontoon-calibration.json`:

| Actual physical case | End position y | End attitude, radians | Physical mass |
|---|---:|---:|---:|
| Native legacy Water response, same broad pontoon | 236.00, basin floor | −0.000015 | 5.024 |
| Opted-in broad pontoon | 118.65, floating | 0.0534 | 5.024 |
| All 352 pontoon cells removed | 129.92 | 0.4560 | 3.577 |
| Two additional mass units of ballast | 121.17 | 0.0852 | 7.024 |
| Unweight held, same inertial mass | 116.78 | −0.0300 | 5.024 |

All wet cases retain exactly **15,177,600 native Water quantity units** before
and after. Removed pontoon cells remain explicitly owned by the native material
outbox. Full-immersion measurements change from **614** occupied cells to **262**
after float removal. The copied hydrostatic impulses follow those actual areas.
The entry/exit sequence first floats for 600 steps, then uses bounded rotational
control and ordinary aircraft thrust; it leaves the water by step **730** and
records 30 dry steps. This is a force-driven recovery witness, not a conventional
seaplane takeoff certification. Effective air density is zero in these isolated
Water experiments, and flooding/trapped air are absent.

The current test adds explicit outcome assertions and source-hash stability
checks beyond that calibration. Its final exact-source run is tracked separately
from the retained development results. The entire readback call, including
ordinary contact processing, took approximately 77–90 microseconds at the median
and 120–158 microseconds at p95 across the wet opted-in calibration cases. These
are observed Linux executor measurements, not owner-hardware frame-rate claims.

See `docs/systems/pixelflyers-hydromechanics.md` for force ownership, approximation
limits, and the single-application receipt contract.


## Compound geometry and flight controls — qualification pending

A targeted extension to `test_material_flight.gd` closes a previously uncovered
combination. The original live wing-removal case used constant wind and no
propulsion; the sustained hover case exercised gusts and loading controls with
unchanged geometry; the general Boost stress case evaluated forces without a
physical body.

The new `compound_geometry_controls_storm` case executes 900 actual Rapier steps
with the existing native material aircraft. After 180 completed steps, it removes
the same 33 real wing cells while Boost and Pump are active, then exercises
Unweight, simultaneous Pump/Unweight, and Brace in a seed-17 storm sampled from
the production atmosphere. It preserves the original pose, material-point
velocity, mass ledger, aerodynamic-change and exactly-two geometry-rebuild
oracles. Every physical force step is compared with the independent current-mass
`F*dt/m` and `torque*dt/I` equations, including base gravity. Loading controls
must not change actual inertial mass or inertia. The independent force tolerances
are the existing one-step flight-physics tolerances, 0.002 cells/s and 0.001 rad/s;
no existing assertion is weakened.

Geometry force snapshots use a separate instance of the production evaluator so
inspection does not consume extra Boost/control timesteps on the actual flown
model. The direct Rapier material fixture also uses the production custom mass
synchronization helper after creation and the admitted geometry edit. The strict
first-impulse and payload-transition suites remain independent tests of the
production rig's own synchronization call sites.

This extension is prepared source, pending isolated Linux and extracted Windows
execution. Its terminal report retains the existing suite/prefix and records the
new case, control overlap, changing wind samples, maximum step-oracle errors,
exact source hashes and bounded trace. It does not allocate the main cellular
World or claim rendered Workbench, full-world traversal, environmental transfer
or owner-hardware performance.
