---
title: Rapier Joint Machinery 001 — expanded mechanism and workload tranche
status: Draft
document-kind: research
scope: transmissions, native motion work, impact, semantic continuation, and matched scaling
last-reviewed: 2026-12-02
---

# RAPIER-JOINT-MACHINERY-001 — second implementation tranche

**Experimental / Draft-HOLD. Not production acceptance.** Retain the existing
selected repaired backend, one main-thread bridge owner, and native World.
This is a continuation of [the first tranche](README.md) in PR #858.

## Original engine evidence and corrective decision

Exact source `cca2fe887c2645605c129fa8fda1d85214d992b3` ran
[46781396591](https://github.com/techrote/cybersand/actions/runs/46781396591).
The pinned native Windows cross-build succeeded. Linux and Windows both
executed all seven 720-step cases and each reported 15,315 assertion
executions, with one failing assertion: **tether finite hanging extension**.
Neither complete platform suite passed. The six other cases reported no
failed assertions. The original logs are retained at
[Linux](https://github.com/techrote/cybersand/actions/runs/46781396591/job/143120235496)
and [Windows](https://github.com/techrote/cybersand/actions/runs/46781396591/job/143123080359).

Selected original measurements (model units, not owner machine timing):

| Original witness | Linux observation |
| --- | ---: |
| Loaded hinge final angle | -0.527613 rad |
| Reaction-wheel brake start / end | 0.99999985 / approximately zero rad/s |
| Four-bar maximum pin error | 0.0020199 cells |
| Free oscillator final span | 47.99991 cells |
| Guided suspension final span | 52.605 cells |
| Low-effort hinge saturation | 720 of 720 ticks |
| Tether final span | 10,832.069 cells — FAILED |

The original tether used 4 mass units, gravity 156, spring stiffness 60,
force ceiling 2,000, work ceiling 10,000 and damping 12. The falling
load accelerates faster than the available tensile impulse can absorb
under the absolute-work ceiling. This is not a joint solver failure.
Preserve that negative configuration and the 130-cell terminal acceptance
threshold; do not weaken it.

The successor uses damping 40 and work ceiling 100,000 with the same
2,000 force ceiling, rest length 90, geometry, load, step and acceptance.
An independently executed semi-implicit point-mass re-expression with
initial separation (24,70), dt=1/60, mass 4 and gravity 156 reproduced the
10,000-work-ceiling runaway (10,843.6 cells final span) and predicted
100.92 cells final span / 101.14 peak at work ceiling 100,000 with damping
40. This is not a new actual-engine result. Both physical platform gates
must pass without relaxed extension criteria.

## Mechanical synthesis

[Advanced fixture](../../../godot/scripts/joint_machinery/advanced_fixture.gd)
inherits the six original fixture types, body and joint creation, and
selected Rapier step ownership. Adds:

- Crank slider: radius 15, rod length 45, three pins and paired horizontal
  guides. A measured stroke and the analytic branch relationship
  x = r cos(theta) + sqrt(L² - r² sin²(theta)) are explicit witnesses.
- Loaded scissor: two equal crossed bars, actual midpoint/end pins, paired
  lower and upper guides, independently massive deck under gravity.
  Motion is driven through the base pin, not imposed deck height.
- Geared clutch: two separately pinned shafts and a three-body torque law.
  The generalized slip is omega_out + ratio*omega_in -
  (1+ratio)*omega_housing. Bounded equal/opposite angular impulse
  contributions include the housing reaction, the per-shaft torque limit,
  and the absolute impulse-work estimate. Engaged slip is reduced without
  imposing velocity. The open clutch transmits zero torque; it does not
  remove the shafts' physical pins. This is a ratio approximation, not
  teeth contact, backlash, a differential or a calibrated gearbox.
- Impact suspension: dynamic chassis and landing shoe under gravity, paired
  vertical grooves, point-applied spring/damper, actual collision with a
  static floor. The chassis is not allowed to collide with the floor in this
  isolated comparison; the shoe is the load path. The witness measures
  named apparatus contact exposure, compression, recovery, and chassis
  velocity-derived deceleration, not measured joint reaction.

All new mechanisms are EXPERIMENTAL pending real-engine evidence.
No new collision-heavy contact claim applies to the other nine isolated
mechanisms. They do not replace selected PixelTanks traction or add a
second terrain/physics owner.

## Motion-gated native material work

[Motion equipment](../../../godot/scripts/joint_machinery/motion_work_equipment.gd)
and [runtime](../../../godot/scripts/joint_machinery/motion_work_runtime.gd)
are opt-in derivatives of the donor. The ordinary Machinery Lab and default
Workshop do not instantiate them.

The actual blade lip's signed displacement, not commanded target or throttle
alone, earns two cells of proposal credit per traversed cell. Credit is capped
at four cells, is discarded on control release, reversal or pose discontinuity,
and is consumed when a native push is proposed, including blocked attempts.
Each proposal is at the current observed lip, bounded to four cells, radius
three and reach eight. Native World owns admission and all material movement,
mask handling, state and temperature transport. No grain is duplicated or
deleted by a separate GDScript material implementation.

Each native receipt must match the pending local request and its finite
budget. The inherited donor observer validates native custody before the
next coupled sample. A moved receipt can request a finite dissipative
reaction impulse at the actual blade lip. It is limited by per-cell
impulse, point velocity, inverse effective mass, force and absolute
impulse-work. The impulse never intentionally accelerates the blade along
its admitted direction. It is a declared resistance **proxy**, not a
calibrated cutting-energy law or closed native-grain momentum ledger.
It may add resistance to the normal cellular response; quantify that
additional effect before any production adoption. Transferred counts are
native authority, not proxy-generated counts. There is no stored credit
or live pending receipt across reconstruction.

The registered live test uses matched granular native worlds with actual
Sand and movable Stone. It compares held tool while stationary, driving
without tool activation, and driven tool activation, native material counts,
receipts, application-point impulse, and one actual native and Rapier step
per semantic tick. The complete live material inventory is checked by
material ID. Exact state/temperature tuple conservation remains the
unchanged native transfer implementation's previously tested property;
the new live test does not independently compare all thermal/state tuples
during ordinary evolving material kernels.

## Semantic reconstruction

[Semantic state](../../../godot/scripts/joint_machinery/semantic_state.gd)
captures versioned semantic part IDs, authored size, mass, inertia, COM,
gravity, fixed/sleep status, position, rotation and motion, released topology,
and the semantic clock. It validates the whole record and actual pin/guide
geometry against a freshly authored private specimen before any state write.
Unknown IDs, nonfinite/out-of-envelope motion, wrong geometry or ratings,
disconnected endpoints and repeated restoration are refused. The current
owner remains live until the candidate succeeds.

The reconstructed owner has new process-local node and physics identities.
The historical semantic clock is reported as an explicit restored offset
separate from the fresh bridge's actual step count. No opaque Rapier solver
cache, transient controller receipt, or unsupported arbitrary graph is
serialized. The physical floor is part of the authored specimen, not an
independently movable payload. This is public-state continuation, not
bit-identical deterministic replay. This component-specific experiment
does not supersede RAPIER-STATE-CONTINUITY-001.

## Articulated populations

[Population apparatus](../../../godot/scripts/joint_machinery/population.gd)
compares 8, 32 and 128 identical authored bodies across seven conditions:

| Condition | Joint inventory |
| --- | ---: |
| Independent | 0 |
| Pairs | N/2 |
| Chain of eight-link groups | 7N/8 |
| Articulated trees | 7N/8 |
| Closed loops | N |
| Sleeping closed loops | N |
| Powered pairs | N/2 |

All active topologies receive the same initial translational and alternating
angular velocities. Sleeping loops explicitly start sleeping and must stay
asleep through the measured window. Powered pairs add bounded rotary control.
Each of 21 cases has 60 warmup steps and 300 measurement steps, with real
bridge step counts and complete retirement. The receipts separate solver,
controller, observation, and observation-inclusive step timing; include
p50/p95/p99/mean and observed throughput, body/joint counts, active/sleeping
counts, constraint error, creation/destruction cost and engine allocator
observations when available. The runner also records process RSS; engine
allocator measurements are not equivalent to process RSS. Populations are
contact-free and graphical work is disabled; this is not a native-coupled
or rendered throughput measurement. No new 128-body target hardware
performance guarantee or production capacity change.

## Qualification campaign

Registered before execution:

| Suite | Scope |
| --- | --- |
| joint_machinery | Original 7 cases, 5,040 primary actual steps plus releases; corrected tether rating |
| joint_machinery_advanced | 4 mechanisms, 2,880 primary actual steps; 5 repeated continuation cases, 1,800 further steps and 10 fresh reconstructions |
| joint_machinery_population | 21 cases, 7,560 actual steps, 6,300 measured timing samples |
| joint_machinery_native | 2 matched live native/rigid cases, 2,040 coupled steps |

The exact-source Linux and native Windows workflow runs all four suites
separately and validates case identities, complete actual steps, minimum
assertion counts, terminal receipt and emitted-file equality. Original logs
and negative results are retained. No new engine pass is asserted by this
document. Cloud qualification is not physical owner acceptance.

## Operation

Launch `godot --path godot res://joint_machinery.tscn` with the matching
runtime. The new four apparatuses have manual targets and demos, the gear
has a clutch control, the landing specimen has actual floor contact, and
the save/reconstruct controls build a private replacement rather than
rewinding the live space. The native-work lab button opens the new
`res://joint_machinery_native.tscn` derivative. For bulldozer motion work,
hold the tool control while applying actual drive; idle demand cannot
purchase transfers. Esc returns to the Mechanical Workbench. The prior
nine Machinery Lab specimens remain available.

## Remaining gates

Real-engine candidate execution, any necessary tuning or corrective
engineering, graphical scene/control witnesses, independently extracted
portable Windows evaluator qualification, and owner physical evaluation
remain outstanding. The population suite is contact-free; contact-heavy and
mixed native-material population sweeps, memory retention across long soaks,
broader active suspension and true force-calibrated material interaction are
still research. No new production backend, simulation owner, per-cell
colliders, soil law or save-schema change. No automatic merge.
