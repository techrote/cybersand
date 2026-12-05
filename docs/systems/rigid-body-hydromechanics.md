---
title: Opt-in rigid-body hydromechanics
status: Current
document-kind: contract
scope: Pixelboats Renaissance candidate; bounded buoyancy, vessel loading and equipment; Draft/HOLD pending owner physical Windows evaluation
canonical-for: [rigid-body-hydromechanics]
last-reviewed: 2026-11-30
related-documents: [../architecture/rigid-body-and-cellular-coupling.md, physical-actor-rigs.md, ../operations/workbench-water-lab.md, ../architecture/wave-flow-v1.md]
---

# Opt-in rigid-body hydromechanics

## Status and ownership

Pixelboats uses ordinary Shared Workbench physical actors, native cellular Water
and the existing Rapier owner. Hydromechanics remains opt-in; actors without an
authored profile retain their existing material response. This contract
describes the Renaissance candidate source. Automated qualification and the
owner's physical Windows evaluation remain separate acceptance requirements.

Native C++ exclusively owns external Water and vessel-local compartments.
Godot owns copied controls, presentation and actual Rapier bodies. Native
receipts carry session, epoch, instance, generation and sample identity. No
separate ocean, per-cell physics object or velocity-based propulsion is used.

Sources: [pure wrench model](../../native/include/cybersand/hydromechanics.hpp),
[fixed-capacity geometry](../../native/include/cybersand/hydromechanics_geometry.hpp),
[native observations](../../godot/native_extension/workbench_hydromechanics.inc),
[prepared admission](../../godot/native_extension/workbench_granular_coupling.inc),
[response bridge](../../godot/scripts/workbench_physics_bridge.gd), and
[vessel runtime](../../godot/scripts/pixelboat_runtime.gd).

## Buoyancy and the displaced waterline

The adapter reconstructs the Water field from two exterior gauges beside the
complete compound silhouette on each horizontal row. It interpolates between
cell-centre rows and horizontally between the observed exterior points. Actual
Water is known wet; empty air, gas and other liquids are known absence of Water.
Terrain, foreign body masks and out-of-bounds positions are unknown. One unknown
side uses the opposite observed gauge as a bounded one-sided estimate. Two
unknown sides supply no inferred Water. Masked stored overlap never supplies lift.

Each rotated rectangle is clipped into horizontal interpolation bands and the
gauges' horizontal clamp regions. Fixed-capacity polygon moments integrate wet
area and first moments exactly for that bilinear row field. Equivalent
nonoverlapping rectangle covers therefore give equal lift and centre of
buoyancy within floating-point tolerance. Local coordinates avoid large-world
cancellation. This replaces the earlier cover-dependent midpoint volume rule.

Upward impulse is `density × wet_area × gravity × sampled_dt`; its first
moments supply torque around the actual sampled centre of mass. This gives
load-dependent draft and asymmetric pitching without an upright target. Pump
and Unweight change neither this Water gravity nor this buoyancy law.

This is a local cross-section reconstruction, not a pressure solver. Short
waves beneath a wide hull, narrow cavities, two blocked gauges and abrupt
surfaces remain approximations. One wall no longer automatically halves the
lift of a fully immersed hull. Existing overlap ejection can raise the adjacent
surface above the original authored waterline.

## Experimental free-surface planing correction (#940)

An optional immutable `planing` coefficient (0–1; absent means zero) adds
bounded pressure on actual exposed wet keel samples. The forward local
Water-relative point speed must exceed 18 cells/s and enter the surface;
reverse, inverted and separating surfaces contribute no planing. The term is
scaled by the partially immersed volume fraction, zero in air and at full
immersion, and limited to 45% of sampled hull weight as a per-step wrench
before the existing common resistance and capacity bounds. The normal
impulse and its moment join the existing resistance wrench, with separate
receipt fields `planing_impulse`, `planing_torque`, and `planing_coefficient`.
This is a planar uncalibrated approximation, not a validated planing-hull CFD
law or an upright servo. Initially only the new Rescue Runner enables 0.65;
auxiliary bodies and all five predecessor hulls retain their original model.
Native mathematical tests and prescribed native Water fixtures are separate
from sustained actual free-vessel qualification.

## Resistance, entry and material feedback

Only exposed perimeter samples contribute resistance; internal rectangle seams
are excluded. Point velocity includes translation and rotation about the COM.
Normal pressure combines linear and quadratic relative speed, tangential
resistance is smaller, and a downward-facing wet surface adds quadratic entry
resistance. Perimeter integration remains bounded midpoint sampling,
independently of exact volume integration.

Wave Water supplies approximate horizontal velocity from retained face flux,
quantity, solver substeps and sampled timestep. Inertial Water supplies its q16
velocity. Current Water has no comparable retained field and supplies zero
flow. On the experimental #940 successor, interpolation weights velocity by
observed Water occupancy: a dry endpoint contributes no liquid momentum, while
the independently interpolated wet extent still scales surface resistance. Two
dry endpoints yield zero flow. The polygon integrator rejects row bands
provably disjoint from each rectangle without changing the integrated field.
These changes are source implementations pending exact-source native and engine
qualification; no improvement in measured interactive performance is claimed.
These observations remain different approximations of different families;
inferred flow is bounded to two cells per sampled timestep.

The resistance limiter avoids overshooting kinetic energy in the sampled
mean-flow frame. A separate capacity bounds one result to `mass × 32`, using
the greater of linear impulse and torque divided by radius of gyration. The
receipt reports these scales. Nonuniform flow may supply energy; exact coupled
energy and momentum conservation are not claimed.

Existing native overlap, relocation, ejection and booked ballistic Water retain
their owners. Bounded Wave wake feedback modifies retained flux once during
accepted preparation, without creating quantity. Repeated pure readback does
not advance the world or spend another impulse. The legacy constant Water
boundary push is suppressed only for opted-in owners; other materials retain
their existing response.

## Vessel definitions and controls

[The shared profile](../../godot/scripts/pixelboat_profile.gd) supplies Workboat,
Light Skiff, Heavy Barge, Experimental Hydrocraft and Flooding Test Vessel. It
centralizes six nonoverlapping hull rectangles, mass, inertia, thrust, torque,
attachments and capacities. Hull centroid/inertia derive from real geometry.

Each vessel has five real bodies and ten native rectangle proxies: a compound
hull, two payloads, an anchor and a drogue. Eight actual PinJoint2D joints
initially carry the four equipment bodies. Released equipment retains its mass,
identity and velocity, and is never also counted in hull mass.

| Control | Physical effect |
| --- | --- |
| W / Up | Slew forward body-axis thrust |
| S / Down | Slew reverse thrust, with 55% forward authority |
| A/D / Left/Right | Independent anticlockwise/clockwise pitch torque |
| Left Ctrl | Pump: ramp attached-vessel effective gravity toward 2.5× |
| Space | Unweight: ramp attached-vessel effective gravity toward 0.2× |
| Ctrl and Space | Immediate neutral effective gravity |
| Left Shift | Brace: bounded angular-velocity damping torque |
| F | Kick: bounded stern impulse with cooldown |
| X | Deploy/retract laboratory or physical anchor |
| B | Cycle persistent actual ballast in four increments, then empty |
| Q / E | Move ballast fore/aft, changing actual COM and inertia |
| G | Release one of two physical payloads |
| C | Deploy/retrieve the physical drogue |
| V | Toggle bilge pumping, independently of Ctrl Pump |

Digital thrust and steering are admitted as independent bounded axes. Holding
W with A/D retains full requested thrust; the boat admission path does not
apply the ordinary actor's radial movement normalization. Keyboard input owns
only axes with pressed directional keys, preserving other supplied analogue
components and the existing gamepad capability buttons. Other actor and flight
input contracts retain their previous normalization.

The stern propulsor uses a native 3 × 3 unmasked Water probe at its authored
outboard foot. Air gives no normal thrust. The deeper foot avoids ordinary
equipped-vessel trim leaving the propulsor mostly dry. Probe observations expire
after two semantic advances. Steering remains deliberate player torque in air;
neutral steering gives no angle correction. Brace damps spin without locking
orientation. Kick is a distinct impulse and can act in air.

Pump/Unweight apply additional force to the hull and currently carried gear.
Detached bodies and cellular materials keep normal gravity. Inertial mass and
inertia do not change. Release, focus loss, pause, reset and cancellation clear
held actions and unconsumed constant forces/torques without erasing momentum.
Each force installation lasts one ordinary Rapier step.

The Lab's persistent `base_gravity_multiplier` (0.1–4) sets neutral effective
weight. Pump and Unweight are absolute configured targets; simultaneous input
returns to that configured neutral (normally 1), not their product. Focus loss
clears held targets while preserving authored neutral weight. `angular_damping`
(0–4, default 0.04) changes the actual hull's Rapier damping property.
`anchor_offset_x` (±24 cells) and `anchor_offset_y` (±12) move the actual local
tether fitting. Changing a loaded attachment can deliberately excite/break a
constraint. All four settings persist; older saves resolve their default values.

## Mass, ballast, trim and flooding

[The mass model](../../godot/scripts/pixelboat_mass.gd) calculates actual hull
mass, weighted COM and parallel-axis inertia from dry hull, ballast and owned
Water. Separate equipment masses are excluded. Telemetry distinguishes hull
properties from attached assembly properties. Unchanged properties are not
reinstalled each tick.

Ballast addition/removal transfers from/to a deliberate comoving laboratory
reservoir. Internal redistribution preserves linear and COM-frame spin angular
momentum, invariant under a uniform translational velocity offset. The collider
origin remains fixed during the instantaneous mass-map update; it does not
resolve actuator movement or positional recoil. This approximation is not an
exact global orbital-angular-momentum model of an internal moving weight.

[Native flooding](../../godot/native_extension/pixelboat_flooding.inc) owns two
14 × 6 cellular compartments, 168 cells total. Submerged valves remove actual
external quantity before admitting it. Bilge discharge places quantity in
available external capacity before removing it internally. Rates/work are
bounded; blocked discharge retains Water. Internal settling changes COM and
inertia. This is a bounded moving reservoir, not general moving-world, hull
fracture or trapped-air pressure infrastructure.

Absolute receipts replace the Water mass contribution. Generation/revision
deduplication prevents repeated addition; cumulative transfer counters account
for skipped observations. Momentum uses estimated inlet flow and a comoving
outlet, in the previous COM's translating frame. Representative transfer points
are approximate. Exact Water quantity ownership is stronger than this
approximate fluid/rigid momentum coupling.

After full packet identity validation, mass receipts are delivered independently
of force admission. A refused old wrench cannot suppress newer owned Water.
Small delayed mass/inertia changes (at most 5%, with at most 0.25-cell COM travel)
permit conservatively scaled/rebased forces within existing age/travel bounds.
Large jumps refuse the old force until a fresh sample arrives.

## Anchor, drogue and payload lifecycle

[Equipment](../../godot/scripts/pixelboat_equipment.gd) uses a unilateral
implicit spring-damper tether with slack, bounded force and optional breakage.
The laboratory anchor attaches to a fixed world point while permitting hull
rotation and slack movement. A physical anchor releases its carried body and
receives equal/opposite forces at real attachment points. These force tethers
are not reported as additional Rapier joints.

The released drogue's resistance depends on its own actual wet fraction and
relative flow, expiring with stale observations. Reversal can unload the
tether. Retrieval reels to the authored carry point; only nearby bodies can be
reattached. Two stow joints are rebuilt at the retained pose without teleporting.
A broken tether leaves its real body present. Payload release removes two stow
joints without changing body velocity or duplicating mass. Reset closes all
five bodies and remaining joints through the ordinary actor lifecycle.

Live payload release is supported. Replenishing payloads or growing the body
roster requires a fresh prepared vessel; no live refill or fictitious inventory
is exposed.

## Parameters, persistence and capacity

Water density (default 0.02, range 0.002–0.08), drag (0–4), entry multiplier
(0–4), geometry and probe belong to a prepared owner; changing them requires
fresh preparation. Bounded runtime parameters allow live thrust, torque,
gravity, ballast, trim, Brace, Kick, tether, drogue, reel and flooding changes.
Complete candidates are validated before mutation, including vessel ballast limits.

Boat preparation reserves complete permitted ballast and all 168 Water cells
at the selected density within the native mass limit 100 and inertia limit
1,000,000. Oversized generic Workbench multipliers are refused at preparation
instead of allowing a later valid valve or ballast action to exceed capacity.
Restored aggregate properties are validated before changing any actual body.

Voyage capture pauses/drains native work, completes the latest Water receipt
through `prepare_pixelboat_checkpoint`, then captures retained poses/velocities
and value-only vessel state. The paired native checkpoint owns compartment
grids/counters. Restore installs mass/COM before its first native sample,
reconstructs apparatus and establishes receipt counters without replaying old
ingress. Held manoeuvres are not persisted. Wet-actor removal while preserving
the external world is refused until Water is discharged. Full reset discards
the complete paired world/compartment state.

Current equipment saves retain each detached body's bounded 0.2-second release
grace. Mature bodies resume collision immediately after restore. Older saves
without this optional field keep the earlier short-grace fallback. Restowing
one device does not reintroduce exclusions against mature detached payloads.

Admission allows eight nonoverlapping rectangles within a 128 × 128 envelope,
192 interpolation rows and 7,680 integrated volume pieces. Polygons have
12-vertex fixed buffers; perimeter sampling is bounded at 256 samples per
rectangle. Pure native workspace has no tick-time allocation. Capacity failures
are explicit refusals, not silently omitted force components.

The `displaced-volume/wet-surface-v1` receipt reports wet/total area, wetted
perimeter, estimated flow, buoyancy/resistance impulses and torques, limit
scales, propulsor wetness, unknown gauges and one-sided rows. Volume method is
`exact-bilinear-row-polygon-moments`; `volume_samples` counts polygon pieces.
Body/joint instrumentation counts actual objects, with force-tether loads separate.

## Qualification routes and limits

Regression routes are the
[standalone model/geometry witnesses](../../native/tests/test_hydromechanics.cpp),
[native wall/cover fixture](../../godot/tests/test_pixelboats_hydro_geometry.gd),
[inherited native/Rapier witnesses](../../godot/tests/test_pixelboats_hydromechanics.gd),
[advanced mechanics fixture](../../godot/tests/test_pixelboats_renaissance_mechanics.gd),
and [Workbench gameplay](../../godot/tests/test_pixelboats_workbench.gd).

They separate dry/wet propulsion, effective weight from inertia, Galilean
invariance, delayed loading, real equipment topology and compound operation.
A 1,800-step compound segment is 30 simulated seconds, not a long-duration soak.
Headless Linux and diagnostic compiler results do not establish Windows
performance or perceived quality. Owner physical evaluation remains the gate.
