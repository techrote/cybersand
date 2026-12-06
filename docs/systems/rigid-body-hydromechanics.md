---
title: Opt-in rigid-body hydromechanics
status: Current
document-kind: contract
scope: Pixelboats Renaissance candidate; bounded buoyancy, vessel loading and equipment; Draft/HOLD pending owner physical Windows evaluation
canonical-for: [rigid-body-hydromechanics]
last-reviewed: 2026-12-06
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
separate ocean, per-cell physics object or assigned-velocity propulsion is used.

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

## Explicit maritime-v2 consumer model

The 004 successor admits the immutable optional profile selector
`model: "maritime-v2"`. Omission or `"wet-surface-v1"` retains the original
wrench model. This does not change the original vessel definitions or saved
voyage hashes. New authored maritime scenarios may select v2 explicitly;
auxiliary cargo, anchors and drogues inherit that model without planing. A receipt must identify the
same model as its prepared owner. Live model changes require a fresh owner.

For v2, the distributed hydrodynamic wrench replaces the legacy fixed-per-cell
Water overlap reaction and attempted-movement contact push. Native counters
partition Water from other materials so granular, solid and other-liquid forces
remain in their existing paths. Water relocation, unresolved-overlap reporting,
contact counts and quantity are preserved. Actual booked spray launch recoil and
droplet impact momentum remain active. Receipts expose both excluded empirical
Water contributions and identify this force policy. V1 retains its original
responses. The change removes a second approximate Water-force owner; it does
not turn cellular displacement into a fluid momentum solver.

V2 bounds a narrow depleted wake's influence on the reconstructed support field.
The complete bounded row above the global hull silhouette must contain actual
Water, with eight consecutive Water observations above both sides and the
middle. Any dry point, unknown/foreign mask or row wider than 256 cells disables
the correction. This is a bounded geometric enclosure check, independent of
authored waterline, world depth or vessel identity. Surface-piercing hulls retain
the original v2 free-surface reconstruction.

An observed depleted strip then qualifies only when actual Water closes it
within eight cells above and below. The nearest gauge and at most three
unobstructed outboard cells supply an observed occupancy envelope; a completely
full cell is not required or assumed. Each actual partial occupancy contributes
its measured missing fraction; a broad uniform partial field retains the original
reconstruction. Surface-connected air, another liquid, a wall, another body or
an unclosed strip does not qualify. Both nearest gauges must be observable;
the existing one-sided and two-unknown rules remain unchanged. In this submerged
context a solid overhang of the same prepared owner may also close the local
pocket. Its identity alone supplies that geometric boundary; masked stored
Water remains unread, and terrain or another owner's mask stays unknown.

For `N` observed fractions, their maximum `R`, and exterior-gauge span `L`, let
`k = min(2/L, 1/N)`. The inferred support is the larger of the nearest actual
fraction and `(1-kN) R + k sum(wet_fraction)`. The latter is a convex combination
with nonnegative coefficients, so the result remains between the nearest
fraction and the largest actually observed fraction. Equivalently it retains
the measured missing width `sum(R - wet_fraction)` with bounded spatial
influence. Bilateral interpolation therefore does not spread a one-cell void
across half a long hull. A depleted gauge never becomes fully occupied.
Refilling any cell of the fixed enclosed stencil cannot lower support, even
when that cell supplies the maximum or changes from Empty to the first Water
quantum. The stencil stops at an obstruction; it does not stop at the first full
cell, so the convex proof also covers changing which cell supplies the maximum. The
observed stencil's wet-weighted velocity supplies inferred flow; the propulsor
still samples nearby actual Water directly. No World cells, Water quantities or masks are changed. This
is a bounded observation reconstruction, not a trapped-gas pressure model.
`water_support_policy` identifies the rule and `narrow_cavity_gauges` reports
its activation. `submerged_support_enclosure` reports the complete-hull gate.
The legacy v1 reconstruction is unchanged.

V2 retains exact integration of that reconstructed displaced-volume field and
reports its centre of buoyancy. Actual union extents in the hull frame supply characteristic length
and depth. Forward Water-relative point speed divided by `sqrt(gravity × length)`
defines the planar Froude parameter. Planing onset changes smoothly between
0.30 and 0.80, with pressure on the actual entering keel and its actual moment
about COM. The existing 0–1 planing coefficient remains the only lift tuning
field. Reverse flow, separating faces, inversion, air and full submersion do
not receive planing assistance. There is no target attitude or righting servo.

Entry pressure is accumulated separately from ordinary normal and skin drag.
It is strongest during partial immersion and vanishes in air and at full
immersion, so submerged navigation retains drag without perpetual free-surface
impact. Actual wet keel samples gate planing pressure. Its smooth suppression
starts above 70% immersion and reaches zero at full submersion; a shallow-draft
vessel retains support from its wet bottom instead of losing lift merely because
dynamic pressure has reduced its displaced volume. A bounded wave-making resistance approximation depends on immersed
area, depth/length and the Froude regime. It acts at COM against relative forward
motion and disappears at full submersion. Its dissipated work is explicit; it
does not manufacture a wave field. V2 uses the common energy and acceleration
limits; it has no separate bare-hull-weight lift ceiling that would prevent
supporting carried bodies. This is a computational planar model, not a calibrated
naval-architecture or CFD solution.

The linear normal-pressure coefficient is `(pi/2) × alpha × cos(alpha)` with
the actual entering-flow incidence bounded to 0.5 radians. This uses the ideal
planar limit of the linear component described in
[NACA TN 3233, equations 32–36](https://ntrs.nasa.gov/api/citations/19930084205/downloads/19930084205.pdf).
Existing normal drag supplies the quadratic crossflow component. Applying that
limit to local stepped-hull samples, adding the Froude transition and blending
with cellular hydrostatics are explicit CyberSand approximations; the paper
does not validate this implementation or its trajectories.

The v2 resistance budget sums work supplied by each sampled local current.
For resultant resistance impulse `J` and angular impulse `L`, the reported
finite kinetic change is `v·J + omega×L + (J²/m + L²/I)/2`. Its upper bound is
the correspondingly scaled sum of local `water_velocity·surface_impulse`.
The remainder is reported dissipation. This formulation is invariant under a
uniform change of reference velocity and admits physical energy input from
nonuniform currents. It does not debit the cellular solver's momentum or energy;
exact coupled fluid conservation remains unclaimed. Buoyancy is a separate
hydrostatic contribution and is not included in this resistance work budget.
V2's emergency capacity is `mass × 1920 × dt` (32 mass units of impulse at 60 Hz),
so this numerical acceleration ceiling has the same units at other timesteps.

Copied telemetry adds `entry_impulse`, `entry_torque`,
`wave_resistance_impulse`, `center_of_buoyancy`, `immersion`, `hull_length`,
`hull_depth`, `froude_number`, `sampled_water_work`, `resistance_energy_change`
and `resistance_dissipation`. Existing receipt schema version remains 1; its
model identity becomes `displaced-volume/maritime-v2` only for the selected hull.
The native standalone population retains every predecessor assertion and adds
840 current/shear/attitude/velocity combinations, independent finite-energy and
frame-invariance checks, force curves, capsized neutrality, deep-submerged drag
and 30/120 Hz force consistency. Actual source-matched Godot, rough-water voyage,
Windows package and physical owner qualification remain separate requirements.

The native adapter now prepares the eight-or-fewer proxy orientations and
corners once per evaluation. Waterline rows and exposed-surface queries reuse
those exact values. This removes repeated trigonometry/geometry work while
retaining row order, sample positions, clipping arithmetic and all capacities.
It is a bounded consumer optimization, not a claim about whole-world FPS.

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

New maritime profiles may specify `boat.shaft_power` (0–250000 in the existing
cell–mass–second units). Omission or zero preserves the legacy constant-force
propulsor, including existing voyage definition hashes. A positive rating bounds
commanded useful power in the local Water frame, while the existing thrust value
remains the bollard-force limit. Both limits scale with the thrust multiplier,
slewed throttle, effort and actual blade wetness; powered reverse retains its
0.55 authority. Reverse thrust opposing forward motion remains dissipative
braking. This is a finite motor rating, not a velocity clamp or a change to the
body's velocity.

The native blade probe reports wet-weighted local Water velocity independently
of the hull's mean flow. The controller subtracts that flow from the attachment
point's linear-plus-angular velocity before applying the shaft limit. Receipts
expose the Water-relative shaft speed, commanded useful power, available rating,
force reduction and isolated finite-impulse work. For signed axial force `F`,
shaft speed `u`, local mount height `h`, hull mass `m` and inertia `I`, the latter
is `F × u × dt + 0.5 × F² × dt² × (1/m + h²/I)`. A stable quadratic limit bounds
that work by the available rating times `dt`; the moment of the propulsor is
therefore included independently of deliberate helm torque. Midpoint actuation
work from the complete engine step also includes simultaneous motion from
gravity, constraints, currents and hydrodynamics and is reported separately.
The cellular Water model still does not debit equal propeller momentum or energy.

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

The explicit maritime model has a separate
[production-path fixture](../../godot/tests/test_pixelboats_maritime_hydrodynamics.gd)
covering rough Water, sustained finite-power planing, entry, capsize, local-current
sampling and the single Water-force owner. Its loaded and released-payload runs
compare sustained speed, dynamic lift against the actual attached assembly's
weight, sampled resistance work and the motor's finite-impulse energy bound.
They preserve the inherited fixture's cases and do not infer global conservation
from the motor's local work bound.

The [exterior cavity fixture](../../godot/tests/test_pixelboats_hydro_cavities.gd)
retains all inherited geometry controls, then distinguishes narrow enclosed
empty wakes from genuine free-surface air, partial Water, solid obstructions,
unknown gauges and wholly dry surroundings. It checks a finite width-dependent
support deficit, monotonic refill of the maximum and nearest observations on
both short and long hulls, bounded centre-of-buoyancy shift, unchanged
World quantity and equivalent compound covers. Broad partial fields and the
original v1 single-column partial control remain separate from bounded v2 thin
strips. Its painted observation controls do not establish
fluid evolution; sustained submerged navigation supplies the separate moving
vessel witness.

The [nine-vessel scientific comparison](../../godot/tests/test_pixelboats_maritime_science.gd)
uses every authored hull and its explicit maritime profile. Prescribed native
observations measure full submerged displacement, small-angle hydrostatic
restoring stiffness, six-point resistance/lift curves and force-duration scaling
at 30, 60 and 120 Hz. That last comparison holds the observed Water field fixed;
it does not claim convergence of evolving cellular trajectories at those rates.
Separate free Rapier voyages measure loading, COM redistribution, bounded
floating responses, powered passage and coasting while retaining body identity
and exact Water quantity. They record actual assembly mass and estimated
displaced assembly mass, rather than comparing hull buoyancy with hull mass
while ignoring attached equipment.

Mean attitudes for opposite solid-ballast trim settings are compared in paired
20-second voyages with identical initial World state, using the final four
seconds of each. The 0.01-radian acceptance criterion is a measurement threshold,
not a controller target or a hull-specific handling rule. Consecutive loading
phases remain in the continuous voyage but are not treated as independent trim
experiments: their different Water and heave histories can reverse a short-window
mean. Reported vertical positions refer to the hull origin, not an exact keel
draft. Residual heave and reflected waves remain visible in the receipts; a
bounded floating response is not a claim of static hydrostatic equilibrium.
