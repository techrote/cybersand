---
title: PixelTanks mobility, loading and track architectures
status: Current
document-kind: reference
scope: PIXELTANKS-GENESIS-001 mechanics and retained qualification evidence
canonical-for: [pixeltanks-mobility]
last-reviewed: 2026-11-30
related-documents: [pixeltanks.md, pixeltanks-terrain.md, pixeltanks-equipment.md]
---

# PixelTanks mobility and mechanical loading

PixelTanks uses actual Rapier rigid bodies and one explicit physics-step owner.
The production crawler supports its chassis through bounded sampled suspension
and transmits propulsion through contact traction. The alternative models use
physical suspended wheels, with an optional closed belt of physical links.
All remain **Draft/HOLD pending owner Windows evaluation**.

The implementation is [the vehicle owner](../../godot/scripts/pixeltanks/pixeltanks_vehicle.gd),
the [versioned catalogue](../../godot/scripts/pixeltanks/pixeltanks_vehicle_definition.gd),
the [linked belt](../../godot/scripts/pixeltanks/pixeltanks_linked_track.gd), and
the [mechanical coupling adapter](../../godot/scripts/pixeltanks/pixeltanks_physics_bridge.gd).
The reproducible apparatus is [test_tracks.gd](../../godot/tests/pixeltanks/test_tracks.gd).
Equipment and native material conservation have separate owners and witnesses.

## Architecture selection

| Architecture | Chassis/wheel/link bodies | Joints | Role |
| --- | ---: | ---: | --- |
| sampled | 1 / 0 / 0 | 0 | Production default |
| suspended_wheels | 1 / 4 / 0 | 4 suspension grooves | Advanced comparison; obstacle limits retained |
| linked_tracks | 1 / 4 / 24 | 4 grooves + 24 pins | Laboratory physical belt |

Counts describe a four-wheel Scout before equipment or released payloads.
They are constructed bodies and constraints, not estimates. Equipment, cargo
and recovered independent objects add their actual ownership costs. Each
physical part receives one native response owner in the host's flattened map;
the ordinary Workbench eight-part rig admission is unchanged.

The production selection is supported by measured flat traversal, braking,
loading, stair and slope witnesses. The initial physical-wheel baseline stopped
at a four-cell step with a 4.5-cell-radius wheel. That valid mechanical failure
does not become a numerical failure or a claim that all architectures have
equal obstacle capability. Historical noncompletion remains in the results.

## Forces, suspension and traction

Production suspension casts four bounded rays along chassis down. The nearest
valid Rapier or native material support wins; native cell queries use the actual
World, not a duplicate terrain bitmap. Each accepted contact supplies a normal,
material coefficient and support factor. Spring compression and point-relative
normal velocity produce a unilateral spring-damper force. Finite impulses act
at the corresponding physical chassis contact point, so unequal loading
produces actual angular motion.

A virtual belt has finite rotational inertia. Motor torque accelerates it;
ground traction and bearing drag decelerate it. Contact slip is the difference
between belt speed and contact-relative chassis speed. A finite slip response
is capped by model friction times modeled normal load. Its reaction torque
feeds the belt state. The controller never assigns chassis velocity or position
to propel, jump, climb steps or repair orientation.

This is a reduced-order tracked-contact model, not a rigid belt with every
normal reaction solved by Rapier. Its virtual belt angular momentum is not
represented as a separate physical flywheel. Native granular bearing owns
actual hull penetration; sampled springs suppress their support when a contact
lies within the hull, preventing a second support force in that regime.

The physical-wheel tier has actual circle colliders on four GrooveJoint2D
suspension rails. Equal and opposite spring-damper impulses act between each
wheel and its chassis mount. Travel limits are solver constraints. Motor torque
acts on each wheel with the opposite torque on the chassis. Hard-surface
friction and rolling contact are resolved by Rapier. Native granular contact
response also uses body angular velocity; no duplicate scripted granular
traction force is added.

A bounded shared drivetrain budget allocates torque by individual wheel speed
error. An obstructed leading wheel may use torque that freely rolling neighbours
do not require. The sum of absolute wheel motor torques cannot exceed the
configured budget, including the explicit Kick and braking multipliers.
This is longitudinal torque redistribution in a two-dimensional vehicle,
not left/right differential steering.

Native occupancy currently represents a physical circle by a conservative
square proxy. Rapier still collides using the circle. This proxy approximation
can disturb grains as a wheel rotates and is an explicit advanced-tier limit;
it is not exact circular moving-boundary coupling.

The laboratory belt wraps four physical wheels with 24 rectangular links.
Adjacent links meet through revolute pins. Wheel/link friction transmits drive;
there is no toothed sprocket or active tensioner. Link/link self-collision is
excluded to bound contact growth, while wheel/link and terrain/link collisions
remain real. Chord clearance avoids initial wheel penetration. No pose repair
prevents folding or derailment.

## Loading, mass and manoeuvres

Pump and Unweight alter effective gravitational acceleration for every retained
assembly body, including articulated equipment and an attached recovered
payload. They do not change inertial mass or global gravity. Their simultaneous
activation is neutral. Releasing controls, pause, restore, focus handling and
shutdown clear held actions. A detached payload immediately resumes its stored
ordinary gravity scale; repeatedly submitting the same assembly membership
does not allocate new constraints.

Ballast changes actual chassis mass. Trim changes its custom local centre of
mass. Inertia includes the dry chassis, its offset from the combined centre,
and the ballast's own rectangular inertia through the parallel-axis rule.
These are live configuration actions with an implicit ballast reservoir and
a quasi-static mass-position adjustment. Their actuator work and the momentum
of an internally moving ballast carriage are not simulated.

Drop Weight splits retained ballast into a real independent four-cell-square
rigid body. The retained chassis and released object receive the original
rigid-motion point velocities about the old combined centre. This preserves
linear and angular momentum at the split, as checked in the actual backend.
Released payloads are bounded to four and retained in the host body map until
the vehicle owner closes. They are excluded from assembly Pump/Unweight until
reattached through real equipment.

Brace raises suspension and angular damping; it never locks orientation.
Kick is a short torque-budget increase with a cooldown and still needs drive
input. Ride adjustment changes spring rest length within existing travel,
raising or lowering the chassis through force balance. No action teleports
the chassis or adds a jump velocity.

## Cellular transaction and persistence

Native coupling geometry is expressed relative to physical centre of mass.
Authored collision rectangles are expressed relative to body origin. The
PixelTanks-specific bridge subtracts the current local centre of mass before
packing each rectangle. Moving ballast therefore leaves authored collision
geometry in its actual location instead of translating terrain occupancy.

A tool boundary has two sample phases. The bridge previews current occupancy
without consuming a sample serial or replacing accepted response history.
Native mechanical occupancy publishes the mask without displacing material or
advancing simulation. Tools then move or collect actual cells and update cargo
mass. One final sample includes the resulting mass, inertia, centre of mass
and friction. Only that sample authorizes the ordinary coupling response and
semantic step. The ordinary Workbench frozen-property contract remains intact.

Vehicle persistence stores the versioned definition, retained ballast, trim,
ride adjustment, belt rotational state, and every owned body pose and velocity.
It excludes held controls and solver handles. Fresh bodies and constraints
are reconstructed, then finite state is admitted. The host separately restores
native material state, equipment and native cargo custody before adoption.

## Instrumentation and qualification

Authoritative RID poses, linear/angular velocities, actual mass, centre of mass
and inertia are measured. Spring force, normal load, traction, slip and pressure
are model outputs. Pressure is force per two-dimensional contact length in
game units, not pascals. Physical-wheel contact impulses and solver joint loads
are unavailable through this contract and are not fabricated.

Only complete_step(), called after the actual Rapier bridge step, advances
observation history and finite-difference acceleration. UI reads cannot create
ticks or consume acceleration. The local history is bounded to 360 samples.
The host adds native step, material transfer, collider and presentation timing.

The bare-Rapier apparatus uses Godot 4.7 stable official and Rapier2D 0.35.2 on
Ubuntu 24.04 Actions runners. It creates actual bodies, colliders and joints,
executes manual semantic steps, and refuses to substitute another backend.
These results establish mechanism behavior; they do not qualify native material
conservation, large-world rendering or physical owner Windows performance.

At commit 6a31959a36bd1ca06c203bd30eac463cc70a929a,
[run 46527883219 / job 142233679106](https://github.com/techrote/cybersand/actions/runs/46527883219/job/142233679106)
completed 169 assertions over 14,762 semantic ticks. Three prospective
physical-wheel obstacle gates failed. The sampled production gates, dynamic
mass split, actual COM geometry and preview serial/history witnesses passed.
The next linked-belt checkpoint, 4dd049ba069052e912728fd43f95f0fa919d3289,
[run 46528431929 / job 142235623893](https://github.com/techrote/cybersand/actions/runs/46528431929/job/142235623893)
completed 188 assertions over 17,162 ticks with the same three obstacle failures.

| Measure at linked checkpoint | Sampled | Physical wheels |
| --- | ---: | ---: |
| Four-second forward distance, cells | 163.211 | 162.413 |
| Speed after four seconds, cells/s | 46.293 | 45.687 |
| Speed after three seconds braking, cells/s | 0.747 | 0.246 |
| Four-second reverse distance, cells | -157.652 | -160.521 |
| Pump suspension sag, cells | 1.633 | 1.637 |
| Unweight rise from loaded pose, cells | 2.939 | 2.946 |
| Stair course final x; target >330 | 471.546, cleared | 150.891, stopped |
| Slope course final x; target >375 | 440.465, cleared | 370.448, not cleared |

Both obstacle courses use the same initial chassis location, authored Scout
dimensions, controls and 720 driven ticks. The stair risers are four cells
high; the slope rises one cell per five cells. Actual added wheel/link masses
are retained, so this is a comparison of complete architectures, not a claim
of equal total assembly mass.

The initial linked-belt stress used 2,400 actual ticks, 29 bodies and 28 joints.
It traveled 220.236 cells, kept every body finite, and reached maximum pin
anchor separation 1.62245 cells. No wheel centre left the belt loop. The latter
is a geometric derailment heuristic rather than a solver guarantee. The run
took 0.997 seconds of host wall time for that block, excluding native cells and
rendering. It is not a Windows FPS claim.

These retained results precede the shared wheel-torque-budget revision.
Later experimental runs must preserve their own exact source identities.
Production clearance remains a hard acceptance gate. Experimental obstacle
noncompletion is reported explicitly; finite-state, bounded-force, ownership,
momentum and lifecycle checks remain mandatory for every selected architecture.

## Mechanical continuation

The next track work has concrete boundaries. Compare the shared torque allocator
against the retained independent-quarter-budget witness, and qualify front
wheel radius or raised idler geometry through the same obstacle courses.
A physical belt needs measured sprocket engagement, tension/slack controls,
repeatable derailment recovery and contact-cost scaling before production use.
Its current successful bounded run does not establish those capabilities.

Native circle occupancy deserves a rotationally invariant approximation.
Material-dependent coefficients are authored model parameters, not measured
soil constitutive laws. Calibrated sinkage, effective contact area and contact
force histories belong to terramechanics research using actual material state.
Neither compaction nor conservation of a fully continuous soil momentum field
is claimed by the present sampled support model.

A physical sliding ballast carriage would add actuator work, internal momentum
transfer and carriage constraints beyond the current consistent mass-property
configuration. The CENTIPEDE composition below establishes articulated multi-chassis ownership.
Amphibious buoyancy remains outside this mobility owner and should reuse these
definition, assembly loading, bridge and equipment ownership boundaries.

Any revision must retain the existing semantic-step boundary, bounded histories,
single response owner per physical body, live mass/COM geometry alignment,
held-control release and strict refusal of nonfinite configuration or state.

## CENTIPEDE composition candidate

[CENTIPEDE](../../godot/scripts/pixeltanks/pixeltanks_articulated_vehicle.gd)
composes two ordinary drive/suspension sections through one limited physical
PinJoint2D. It appends to the catalogue without changing existing vehicle
indices. The ordinary runtime APIs still report one flattened body/shape map.
Sampled suspension uses two bodies and one hinge; physical wheels use ten bodies
and nine joints; the optional laboratory belts use 58 bodies and 57 joints.

Both sections receive drive, braking, Brace, Kick, ride adjustment, Pump and
Unweight. Ballast, trim and Drop Weight act on the lead section, as stated by
telemetry. The configured drivetrain torque is a per-section budget. All section
and equipment bodies share coherent effective loading. Query and collision
exclusions prevent one section from treating its own coupled section as terrain.

Each section retains its own transient belt state and body ownership. The hinge
has finite angular limits; the apparatus reports measured relative angle and
anchor separation. Persistence preflights both complete sections before changing
either, reconstructs the hinge from authored local anchors, and restores dropped
payloads. Rear-state corruption cannot partially mutate the lead chassis.

The same production runtime physics is exercised on a twenty-cell descent.
Qualification includes all-body finiteness, hinge error, angular limits, actual
terrain conformity, shared loading, fresh JSON reconstruction and complete
teardown. Source construction alone does not qualify this candidate; its exact
hosted report must accompany any later acceptance statement.
