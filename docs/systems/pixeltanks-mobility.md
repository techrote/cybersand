---
title: PixelTanks mobility, loading and track architectures
status: Current
document-kind: reference
scope: Mechanogenesis selected locomotion, bounded active suspension and retained Genesis comparison evidence
canonical-for: [pixeltanks-mobility]
last-reviewed: 2026-12-02
related-documents: [pixeltanks.md, pixeltanks-terrain.md, pixeltanks-equipment.md]
---

# PixelTanks mobility and mechanical loading

PixelTanks uses actual Rapier rigid bodies and one explicit physics-step owner.
The Mechanogenesis candidate selects `raycast_virtual`: bounded ray suspension,
finite virtual traction, completed-pose speed regulation and active strut rest
actuation. The retained Genesis `sampled` law remains a comparison. Alternative models use
physical suspended wheels, with an optional closed belt of physical links.
All remain **Draft/HOLD pending owner Windows evaluation**.

The [Mechanogenesis locomotion record](../research/pixeltanks-mechanogenesis-001/locomotion.md)
owns the new controls, limits, matched negative specimens and current evidence.
The tables below retain their original Genesis source and do not qualify the
successor. The selected Track Lab ray model does not simulate physical belt links
or the earlier Genesis belt flywheel.

The implementation is [the vehicle owner](../../godot/scripts/pixeltanks/pixeltanks_vehicle.gd),
the [versioned catalogue](../../godot/scripts/pixeltanks/pixeltanks_vehicle_definition.gd),
the [linked belt](../../godot/scripts/pixeltanks/pixeltanks_linked_track.gd), and
the [mechanical coupling adapter](../../godot/scripts/pixeltanks/pixeltanks_physics_bridge.gd).
The reproducible apparatus is [test_tracks.gd](../../godot/tests/pixeltanks/test_tracks.gd).
Equipment and native material conservation have separate owners and witnesses.

## Architecture selection

**Historical Genesis selection: sampled suspension.** The advanced and laboratory models
are useful physical comparisons with measured obstacle limits. The table uses
the same SCOUT chassis, four mount positions, 4.5-cell wheel radius, 1,100 shared
torque budget and 46-cell/s commanded speed at source
`797d72b4341bec2b1a8e122191d004664a9aba5e`.
Full original fixture rows are retained in
[track-architecture-comparison.json](../audits/2026-11-30-pixeltanks-genesis/track-architecture-comparison.json),
from the source-matched
[Linux](https://github.com/techrote/cybersand/actions/runs/46537128064/job/142265941923)
and [Windows](https://github.com/techrote/cybersand/actions/runs/46537128064/job/142273091857)
jobs. The bare-Rapier movement results shown agree across those two runs.

| Same-fixture measure | Sampled suspension | Physical suspended wheels | Physical linked belt |
| --- | ---: | ---: | ---: |
| Intended role | Production | Advanced comparison | Laboratory |
| Vehicle bodies / joints | 1 / 0 | 5 / 4 | 29 / 28 |
| Full-drive response after 4 seconds: distance / final speed | 160.91 cells / 45.56 cells/s | 161.57 / 45.43 | 79.52 / 32.92 |
| Signed speed after 3 seconds of braking | +0.000111 cells/s | -0.000065 cells/s | +0.778 cells/s |
| Reverse distance over 4 seconds | -160.91 cells | -161.57 cells | -85.35 cells |
| Six 4-cell stair risers, 12 driven seconds; clear if x >330 | Cleared; x=464.02 | Stopped; x=150.83 | Not cleared; x=167.71 |
| 1:5 stepped slope, 12 driven seconds; clear if x >375 | Cleared; x=436.87 | Incomplete; x=366.49 | Not cleared; x=180.70 |
| Contact observations at stair endpoint | 4 active support rays | 4 wheels; 5 reported points | 4 wheels; 31 reported points† |
| Matched gap-crossing witness | Not measured | Not measured | Not measured |
| Full 5,221-tick flat block: Linux / Windows wall time | 0.927 / 1.582 s | 1.134 / 1.897 s | 2.208 / 3.725 s |
| Derived instrumented semantic ticks/s: Linux / Windows | 5,635 / 3,299 | 4,602 / 2,752 | 2,364 / 1,402 |
| Relative block cost: Linux / Windows | 1.00 / 1.00 | 1.22 / 1.20 | 2.38 / 2.35 |

The physical-wheel slope case was still moving at 29.01 cells/s when its
12-second driving window ended. Its noncompletion is a timed-course result,
not evidence that this slope is mechanically impossible. Stair noncompletion
is retained as a distinct observed limit. The sampled model omits physical
wheel/link collision volumes, so its clearance is a reduced-contact-model
result; it is not proof that an equivalently shaped physical belt will climb.

† Wheel contact reports are capped at eight points per wheel. Linked-wheel
reports include internal wheel/belt contact; 31 is not a total terrain-contact
count. No comparable contact-continuity history or whole-solver contact count
was retained. Contact impulses and solver joint reactions are also absent from
this report. Initial acceleration curves, time to commanded speed, exact
stopping distance/time, maximum practical steady speed and gap limits remain
unmeasured here. The four-second drive result is the available acceleration
witness, and the three-second residual speed is the available braking witness.

The flat block contains settling, forward/reverse driving, braking, Pump and
Unweight, plus a 3,600-tick sustained stability hold. Wall time includes
controllers and instrumentation. These are fast-forward semantic simulation
rates with native cells and rendering excluded, not rendered FPS or owner
hardware predictions. The retained last-step timestamp is not a latency
distribution. Ordinary UI callback/render measurements are a separate gate.

Actual additional masses are retained: 3 game-mass for sampled SCOUT, 4.12 with
four physical wheels, and 5.56 with 24 links. This compares complete configured
architectures rather than normalizing total mass. Equipment and released
payloads add their actual bodies and constraints. Each physical part receives
one native response owner in the host's flattened map; ordinary Workbench's
eight-part rig admission remains unchanged.

## Retained Genesis forces, suspension and traction

Genesis sampled suspension casts four bounded rays along chassis down. The nearest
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
represented as a separate physical flywheel. An admitted native granular-bearing
contact owns soft support inside the hull. Only that explicitly identified
contact suppresses the sampled spring, preventing a second soft-support force
in that regime. Hard Wall, Ice and immobile RawClay contacts remain Rapier
supports: their springs can extend after a hard landing bottoms the hull.
The terrain probe exposes `native_granular_bearing`; geometric penetration
alone is not enough to suppress suspension.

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

For **Mechanogenesis `raycast_virtual`**, Pump crouches the active struts and
release returns their rest targets; Unweight executes a bounded extend/retract
stroke; Kick biases the leading struts. Trim offsets front/rear rest targets
and also shifts existing authored ballast. Every rest change is limited by
stroke, target rate, lifting force and charging/absorption work. Genuine contact
reactions move the chassis. Gravity stays constant and unsupported controls
cannot provide a movement bonus. Brake capacity is separately finite and
defaults to twice the engine's maximum contact force; friction still limits it.
Ordinary ballast cycling is refused without a material/physical custody source.
Optional finite `initial_ballast_mass` stock is fitted at construction and may
be released once through Drop Weight. Its fixed mount contributes actual mass,
COM and inertia; Trim remains strut actuation for this stock. Save admission
requires the whole quantity to be fitted or held in its one released body.
Existing authored ballast can still be released with the original momentum
contract. Actual rest lengths are included in semantic vehicle continuation.

The selected raycast hull has real lower-corner bevel geometry; native occupancy
keeps a conservative rectangular proxy. Actual attached payload increases local
supported mass and a bounded dissipative damper coefficient. Brace affects the
contact struts without adding airborne angular damping. Coupled machinery and
articulated sections disable the controller's single-chassis sleep shortcut.
Completed-pose `travel_speed` is reported separately from the solver endpoint
`chassis_speed`, whose integration phase can retain velocity at a settled pose.

Raycast Centipede has three stations per real hinged section and six per complete
assembly. Contact identities remain unique across both sections, and each local
drive/suspension owner accounts for its own supported mass exactly once. Larger
raycast station inventories are refused. The matched traversal and load limits
are recorded in the Mechanogenesis locomotion record linked above.

The following paragraphs describe the **retained Genesis comparison controls**;
their gravity and implicit-reservoir mechanisms are not Mechanogenesis controls.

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
The amphibious component below reuses the definition, assembly loading,
bridge and equipment ownership boundaries. Its native land–water–land witness
must pass before a complete cross-domain vehicle is qualified.

Any revision must retain the existing semantic-step boundary, bounded histories,
single response owner per physical body, live mass/COM geometry alignment,
held-control release and strict refusal of nonfinite configuration or state.

## CENTIPEDE composition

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
teardown. The exact hosted measurements below qualify these bounded mechanisms;
physical owner acceptance remains outstanding.

## Matched comparison and articulated evidence

The following checkpoint supersedes the earlier controller while preserving its
historical failures: `69e7c81d131a02ad604477633f9c4ab7e8dc55c8`,
[run 46531720554, job 142247090362](https://github.com/techrote/cybersand/actions/runs/46531720554/job/142247090362).
The track suite passed **293 assertions and 28,684 actual semantic ticks** in
10.852 seconds on the hosted Linux runner. The containing job still failed a
separate equipment-outrigger suite; these results do not describe an all-green
integration. Its full report is preserved in
[tracks-established.json](../audits/2026-11-30-pixeltanks-genesis/tracks-established.json).

All suspension contact commands now read their state before any command
impulse is applied. A front contact therefore cannot contaminate a rear
contact's damping measurement within the same tick. This applies to production
sampled support and physical wheel springs. The no-input flat measurements
recorded zero chassis x drift for both architectures, with settled angular
offsets below 0.00000003 radians; the physical belt retained a small measured
0.00191-cell drift and 0.00927-radian angle.

The complete historical three-way report remains in the evidence JSON. The
owner-facing table above uses the later source3 matched run; the movement
outcomes agree while host wall timings vary. The separate
2,400-tick linked stress traveled 220.469 cells, kept all 29 bodies finite,
reached 1.720 cells maximum pin separation, and reported no wheel centres
outside the belt-loop heuristic. The mechanism remains a laboratory option
because the matched obstacle failures and incomplete sprocket/tension model
remain material limitations.

| CENTIPEDE, same twenty-cell descent | Sampled | Physical wheels | Linked belts |
| --- | ---: | ---: | ---: |
| Bodies / joints | 2 / 1 | 10 / 9 | 58 / 57 |
| Actual semantic ticks | 1,320 | 1,320 | 1,320 |
| Forward distance, cells | 279.840 | 285.278 | 237.156 |
| Maximum hinge angle, radians | 0.650180 | 0.650006 | 0.656933 |
| Maximum anchor separation, cells | 0.0641 | 0.1113 | 0.1250 |
| Instrumented wall seconds | 0.558 | 0.706 | 1.692 |

Every section body remained finite. Shared assembly loading, independent
section ownership, fresh-owner JSON restoration, corrupted rear-state refusal
before lead mutation, and final destruction passed. The measured small angular
overshoot around the authored 0.65-radian limit is recorded, not clamped away
by scripted transforms. All counts include the actual closed track bodies and
pins when selected.

At `e33c84417a0311717c87a42405d9c00f6fb985f2`,
[run 46534993369, job 142258446137](https://github.com/techrote/cybersand/actions/runs/46534993369/job/142258446137),
the track suite passed **316 assertions over the same 28,684 ticks**. Additional
checks cover the amphibious configuration, COM-relative propulsor mount, and
receipt validation. Those receipt checks use explicit synthetic packets and
do not stand in for native-water traversal. Equipment-outrigger failures still
made that containing job red.

## Experimental amphibious component

AMPHIBIAN appends a wide, low tracked hull to the shared catalogue. Its current
production suspension, actual chassis mass, ballast, trim, held loading controls
and ownership remain the same vehicle mechanisms used on land. Its optional
hydromechanical profile is admitted only by PixelTanks' explicit mechanical
native World. Ordinary Workbench owners retain their existing pressure and
frozen-property policy.

This component reuses a small reviewed force accumulator from the Pixelboats
Renaissance implementation at
[`13b63bd868f63c13fa109b9868dae105249ae80e`](https://github.com/techrote/cybersand/commit/13b63bd868f63c13fa109b9868dae105249ae80e).
The source and adapted boundary queries are
[hydromechanics.hpp](../../native/include/cybersand/hydromechanics.hpp) and
[workbench_hydromechanics.inc](../../godot/native_extension/workbench_hydromechanics.inc).
No complete experimental vehicle framework or alternative Water simulation was
imported.

The helper reads actual exterior Water cells around the compound silhouette.
Bounded row gauges estimate the free surface, volume samples integrate
displaced area, and exposed face samples estimate drag and entry pressure.
Internal compound seams are excluded. Hidden stored water under a moving mask
is not mistaken for exterior buoyancy support. One summed impulse and torque
join the owner's native response; the older Water boundary pressure is
suppressed only for that opted-in owner to avoid duplicate fluid response.

Fluid gravity is fixed at 156 cells/s², independently of the vehicle's effective
loading. Pump changes its weight while the same displaced Water retains the
same buoyancy scale; Unweight changes the force balance in the opposite
direction. Authored density, drag and entry-pressure coefficients are model
parameters, not a claim of calibrated SI fluid properties.

The stern propulsion point has a native three-by-three Water footprint. Its
wetness scales a bounded longitudinal force acting at the actual authored
point. Dry footprints cannot propel. The controller uses relative fluid
velocity where the World supplies it, brakes through the same bounded
propulsor model, and applies no target transform or chassis-velocity assignment.
The propulsor models a water reaction on the body but does not deposit a
conserved fluid momentum field; native material inventory remains separately
conserved.

Trim updates COM-relative probe coordinates while preserving the authored
physical mounting point. Configuration freezes the hydro coefficients per
native response session. The bridge publishes a receipt only for a currently
accepted body response. A rejected packet clears it. Bridge recreation uses
the ordinary monotonic session owner; vehicle-side duplicate guards include
both session and sample. Persistence stores authored configuration and body
state, not transient receipt authority or held propulsion input.

The pure C++ force model passed **117 checks with zero failures** at e33,
[run 46534993369, job 142258446555](https://github.com/techrote/cybersand/actions/runs/46534993369/job/142258446555).
Coverage includes dry response, partial immersion, hydrostatic equilibrium,
relative-flow drag, torque, entry pressure, passivity limits, extreme impulses
and fixed-fluid-gravity Pump/Unweight force balances. This qualifies that
component in isolation.

The product course and integrated native witness are
[pixeltanks_amphibious_course.gd](../../godot/scripts/pixeltanks/pixeltanks_amphibious_course.gd)
and [test_amphibian.gd](../../godot/tests/pixeltanks/test_amphibian.gd).
The latter requires actual dry departure, gradual immersion, at least 120
contact-free supported floating ticks near the free surface, sustained native
wet propulsion, afloat Pump/Unweight, dry tracked return, and unchanged
whole-World Water inventory. It also exercises packet replay refusal, Drop
Weight owner-map reconstruction, two independently addressed amphibious fleet
members, and fresh continuation reopening. The full native sequence subsequently passed
at the source-matched checkpoint below. AMPHIBIAN remains experimental for
handling calibration and physical owner evaluation.


## Native amphibious qualification

At `797d72b4341bec2b1a8e122191d004664a9aba5e`,
[run 46537128064, Linux job 142265941923](https://github.com/techrote/cybersand/actions/runs/46537128064/job/142265941923),
the ordinary product course and runtime passed **33 assertions over 2,547
coupled native/Rapier ticks**. The complete original report and bounded
time-series trace are retained in
[amphibian-native.json](../audits/2026-11-30-pixeltanks-genesis/amphibian-native.json).
The containing Linux job failed a separate Physics Lab anchor-load assertion;
the amphibious case itself passed.

| Integrated measurement | Actual result |
| --- | ---: |
| Whole witness wall duration | 11.470 seconds |
| Initial / final native Water inventory units | 9,720,600 / 9,720,600 |
| First observed immersion | tick 327 |
| First qualifying floating state | tick 419 |
| Partial-immersion ticks | 2,044 |
| Contact-free, low-vertical-speed near-surface ticks | 588 |
| Ticks with nonzero native-wet propulsion | 1,928 |
| First dry-return qualification | tick 2,513 |
| Final chassis position | (951.843, 343.061) cells |
| Greatest absolute pitch during the complete course | 0.5173 radians |
| Native-dry propulsor force peak | exactly zero |

The 588 floating ticks are a cumulative measured criterion, not an assertion of
588 uninterrupted samples below the vertical-speed threshold. The retained
trace shows visible vertical bobbing, including a response to the deliberately
applied Pump/Unweight sequence. Mean height during qualifying floating samples
was 365.187 cells; the authored Water surface was 370 and basin bottom 450.
The vehicle completed the route and regained dry support through its ordinary
suspension. The test never drove its transform, refilled Water, or removed a
bank to force completion.

Actual Pump and Unweight ran afloat without changing inertial mass; native
fluid gravity stayed 156. The Water inventory comparison includes the native
physical-state observation, including stored/pressure inventory, rather than
counting only visible blue pixels.

The same witness then rejected a consumed propulsion receipt without another
impulse, rejected a duplicate native packet, released a real ballast body,
spawned a second AMPHIBIAN, and reopened a fresh native continuation. Each
current lead body received its own receipt. Session identities progressed
1 → 2 → 3 → 5, with the unused intermediate identity belonging to staged
reconstruction. Old and retired owners could not grant fluid authority again.
Whole-World Water inventory remained unchanged through these operations.
This establishes the bounded shared ownership and continuation contract; it
does not qualify arbitrary amphibious assemblies or physical Windows feel.

The corresponding
[Windows job 142273091857](https://github.com/techrote/cybersand/actions/runs/46537128064/job/142273091857)
also passed all 33 amphibious assertions using the same source-bound extension
and ordinary course. It completed 2,534 coupled ticks in 11.528 seconds,
observed 570 qualifying floating ticks, 1,918 wet-thrust ticks and 2,033
partial-immersion ticks, then regained dry support at tick 2,500. Its final
position was (951.745, 343.060). All 9,720,600 native Water inventory units
survived traversal, release, fleet reconstruction and reopening. The original
Windows report is included alongside Linux in the same evidence JSON.

The two systems share the same initial immersion/floating onset and pass the
same semantic criteria, but their later trajectories and event-triggered
loading timings differ. Cross-platform lockstep is not asserted. Hosted
Windows execution also remains distinct from the owner's physical evaluation
on the Ryzen 5 5600X/TITAN RTX target.

## Independent dynamic support

The same candidate's
[fast mechanism job 142265941659](https://github.com/techrote/cybersand/actions/runs/46537128088/job/142265941659)
passed **326 assertions and 28,687 actual ticks**, with all five mechanism suites
in that job green. A sampled suspension contact now applies the opposite
impulse to an independent supporting rigid body at the same world point.
All contact commands still sample before any contact impulse is applied.

The movable-platform witness uses a genuine Rapier body with an offset
collider and automatic COM. Four suspension contacts gave it velocity change
(-0.280274, +1.485382) cells/s: reaction against propulsion and downward load.
Across one command before integration, total linear momentum residual was
2.3842e-7 and angular momentum residual 1.3280e-4 in model units. The external
point-velocity query uses the actual measured local COM. Static courses and
the existing linked/CENTIPEDE gates remained green. This closes an otherwise
incorrect one-sided-force path for traversable girders, payloads and other
independent dynamic supports.


## Persistence boundary qualification

The authorable dry-mass and ballast bounds allow an actual combined chassis
mass of 120. An earlier generic 80-mass row check incorrectly refused that
valid state. Preflight now derives retained mass from the authored dry chassis
and saved ballast, validates fixed wheel/link mass, and separately bounds
released mass by the vehicle's ballast capacity. Retained/released identity
must match the owned topology. Existing payload mass cannot silently change
during an in-place restore.

The four-payload limit applies to the total reconstructed population, including
already owned released objects. In-place restoration does not remove live
owned payloads; the ordinary runtime reconstructs a fresh continuation
candidate when topology shrinks. Invalid mass, ownership, nonfinite state or
excess payload count is refused before any pose or mass mutation.

At `3cc2881d744ca4e4e1ad0e4d6bda86c66b0e9403`,
[run 46539914673, job 142275589633](https://github.com/techrote/cybersand/actions/runs/46539914673/job/142275589633),
the track suite passed 338 assertions over 28,687 ticks. An actual 80-mass
chassis with 40 ballast reopened through JSON into a fresh owner with mass
120 and finite inertia. Corrupted retained mass, payload identity/mass and a
fifth released object were refused atomically. This establishes valid
configuration persistence; it does not claim that every extreme combination
of allowed suspension and mass parameters is stable during traversal.


A further isolated release-contact characterization at
`0e89f025edeaa8a2c9dabc8637460a446a6c381b`,
[job 142279314280](https://github.com/techrote/cybersand/actions/runs/46540997653/job/142279314280),
ran 30 real Rapier ticks with external gravity/drive removed. The authored
ballast point is three cells above the chassis roof, leaving a one-cell gap
for the four-cell-square released object. Measured initial/final hull overlap,
body displacement, linear speed and kinetic energy were zero. No temporary
collision filter or release-position change was needed. This resolves the
suspected initial penetration by evidence rather than adding a compensating
mechanism.

The first characterization's angular-momentum field was null because its
observer divided by a newly added body's not-yet-initialized inverse inertia.
That field is explicitly unqualified in the retained original report; actual
body states remained finite. The observer repair uses explicit authored
inertia, with initialized direct-state inertia for AUTO shapes, and adds a
finite momentum gate. At `438711b69b45aa8b4804aa516784145c00028301`,
[job 142293297079](https://github.com/techrote/cybersand/actions/runs/46545005490/job/142293297079),
the corrected 30-tick observation measured finite linear and angular momentum
residuals of exactly zero. Hull overlap, displacement and kinetic energy also
remained zero. The complete track suite passed 357 assertions over 29,917
actual ticks.

## Assembly membership and released payload contacts

An ownership review found that equipment registration used every historically
owned body when installing assembly collision exceptions. That incorrectly
included independent released ballast whenever grapple membership changed.
Registration now normalizes current membership first: retained bodies and the
actually attached payload receive assembly filtering; free released objects
retain physical contacts with working apparatus. Removal restores a borrowed
body's original gravity and contacts without adopting or destroying it.

At `58ddf25881a83028c0d53a8ee60085fb63cda7c9`,
[job 142301032366](https://github.com/techrote/cybersand/actions/runs/46547218889/job/142301032366),
the complete track suite passed 365 assertions over 29,917 physical ticks.
Eight new ownership assertions inspect real Rapier filter membership through
free payload, attachment, detachment and unrelated lifting states. All required
contacts and original gravity were restored. Those eight checks themselves do
not advance solver time; ordinary crane attachment is exercised separately by
the equipment/runtime suite.

## Hard landing and support ownership

A native large-world witness at
`3cc2881d744ca4e4e1ad0e4d6bda86c66b0e9403` exposed a recovery defect
after a high MAMMOTH drop. Both the
[Linux](https://github.com/techrote/cybersand/actions/runs/46539914702/job/142276860632)
and [Windows](https://github.com/techrote/cybersand/actions/runs/46539914702/job/142287826837)
jobs failed the original remote-support assertion. On THE TRAVERSE, the
remote chassis remained at y=708.0025 over a hard floor at 716 after 2,640
coupled ticks, consistent with its eight-cell half-height resting on the hull.
The companion THE ASCENT body ended at y=126.3293 over floor 144.

The controller had treated every native-cell contact inside hull depth as
native granular bearing. That suppressed spring extension after hard bottoming
even though hard-cell collision support belongs to Rapier. The repair uses the
terrain adapter's explicit native-bearing admission flag. Actual admitted soft
bearing still suppresses duplicate spring support; hard contacts do not.

A source-matched bare comparison isolates impact and rebound. It uses the
same mass-12 MAMMOTH on an actual Rapier hard floor at y=300, with 600 ticks
per drop and no native terrain probe. At
`438711b69b45aa8b4804aa516784145c00028301`,
[job 142293297079](https://github.com/techrote/cybersand/actions/runs/46545005490/job/142293297079)
measured:

| Bare hard-floor measurement | 60-cell initial height | 120-cell initial height |
| --- | ---: | ---: |
| First sampled support | tick 42 | tick 68 |
| First hull contact | none | tick 76 |
| Ticks reporting actual hull contact | 0 | 13 |
| Maximum suspension compression | 5.550 cells | 10.000 cells |
| Supports at tick 180 | 4 | 4 |
| Supported ticks in final 120-tick window | 120 / 120 | 120 / 120 |
| Final chassis y | 282.3293 | 282.3293 |
| Mean final-window modeled support load | 1,871.649 | 1,871.649 |

The higher drop really bottoms the hull, then recovers through its springs.
The reported post-step vertical velocity remains about 0.975 cells/s at the
settled sampled pose; the full state is retained, rather than relabeling that
velocity as zero. Bare recovery isolates the mechanical rebound but does not
by itself establish the native-cell repair. The native follow-up retains the
original spawn heights and requires at least 30 supported samples among the
last 60 of 180 settling ticks.

The source-matched native follow-up
[Linux job 142293298008](https://github.com/techrote/cybersand/actions/runs/46545005500/job/142293298008)
passed all 186 runtime assertions over 13,448 coupled ticks. Both remote
MAMMOTHs had **60 of 60 supported samples** in that settling window. At tick
180, THE TRAVERSE body was at (8096, 698.3300) with four supports and modeled
load 1,874.87; THE ASCENT body was at (4000, 126.3300) with four supports and
load 1,871.86. Their positions after 2,640 ticks were respectively y=698.3293
and y=126.3293. The original THE TRAVERSE bottoming defect is therefore
repaired without lowering its spawn height or assigning a recovery transform.

All supported trace contacts identify actual native ReinforcedConcrete
material 58, with `native_granular_bearing=false` and
`native_bearing_suppressed=false`. Original failed observations, both bare
drops, the corrected payload release, and all twelve Linux native trace rows with
individual wheel state are retained in
[heavy-drop-recovery.json](../audits/2026-11-30-pixeltanks-genesis/heavy-drop-recovery.json).

The containing Linux job still failed a separate long-running material-tool
fixture whose effect assertions saw no transfers. That result is retained
separately from the passed hard-support, track and amphibious cases; it does
not establish a fully green programme build or physical owner qualification.

The corresponding
[Windows job 142305052100](https://github.com/techrote/cybersand/actions/runs/46545005500/job/142305052100)
also passed all 186 runtime assertions and 13,448 coupled ticks. Both remote
machines again had 60 of 60 supported tail ticks, with the same final heights
698.3293 and 126.3293. The retained evidence includes their additional twelve
full wheel-state traces and exact authored spawn positions. Each final
2,640-tick observation includes 60 actual ticks after reopening the complete
large-world continuation. The Windows track suite passed 357 assertions over
29,917 ticks; its amphibious case passed 33 assertions over 2,534 ticks with
all 9,720,600 native Water inventory units conserved.

The current equipment-membership repair also remained green at
`547930a08182243fb66dfdd9daf76551ec786a68` in
[development job 142307907804](https://github.com/techrote/cybersand/actions/runs/46549185904/job/142307907804):
365 track assertions over 29,917 actual ticks. These hosted results retain
the separate requirement for owner physical Windows evaluation.

## Extended principal-world driving

At `547930a08182243fb66dfdd9daf76551ec786a68`, the same default sampled SCOUT
continued for 7,200 uninterrupted driven ticks in each principal world.
At the fixed 1/60-second mechanical step, this is 120 simulated seconds.
The input remained drive=0.8 with Brace held. The first 2,400-tick comparison
was retained, followed by 4,800 additional ticks without resetting the world.
Each world also contained a distant independent MAMMOTH; both configurations
contain 8,388,608 cellular positions.

Both the
[Linux job 142310580098](https://github.com/techrote/cybersand/actions/runs/46549185983/job/142310580098)
and [Windows job 142318798553](https://github.com/techrote/cybersand/actions/runs/46549185983/job/142318798553)
passed all 190 integrated-runtime assertions over 23,048 coupled ticks.
Each principal-world sequence contained 180 settling ticks, 7,200 driven ticks,
complete save/reopen, and 60 subsequent ticks with transient controls cleared.
The full track suite separately passed 365 assertions over 29,917 ticks on
both hosts. The cited jobs retained two failures in the separate
worker-continuation observer; those are not represented as a green overall
programme build here.

| World and host | x after 40 driven seconds | x after 120 seconds | Furthest x | Final 10-second displacement | Extension step p50 / p95 |
| --- | ---: | ---: | ---: | ---: | ---: |
| THE TRAVERSE, Linux | 903.690 | 1479.823 | 1480.058 | -0.00012 cells | 12.830 / 13.205 ms |
| THE TRAVERSE, Windows | 900.837 | 1479.827 | 1480.012 | 0.00000 cells | 10.264 / 11.103 ms |
| THE ASCENT, Linux | 856.905 | 977.366 | 979.330 | -0.00769 cells | 1.561 / 1.770 ms |
| THE ASCENT, Windows | 856.905 | 977.366 | 979.330 | -0.00769 cells | 1.285 / 1.379 ms |

The timer measures the coupled runtime step in a headless witness. Rendered
frames and the owner's hardware are outside this measurement. The Linux
large-world continuations were approximately 51.25 MB and 50.46 MB; the
selected and remote machines survived reopening and continued physically.

The sustained stops are useful limits of the tested input sequence.
THE TRAVERSE clears its Sand bed, then reaches the first eight-cell
ReinforcedConcrete block at authored x=1500. The SCOUT's chassis centre stops
near x=1480, immediately before that obstruction. THE ASCENT reaches the
change from the lower approach into the steeper upper mountain at x=980.
Both remain finite and supported. Pump, Unweight, ride adjustment and recovery
equipment were not applied to these two stopping points, so their local
recovery effectiveness remains unqualified by this run.

The upper Ascent rise/run is 1648/2936, about 0.561 or 29.31 degrees.
A deliberately simplified smooth-incline model with surface-parallel traction
requires mass × gravity × sin(angle), about 229 force units for the mass-3
SCOUT. Its configured torque/radius gives a steady motor-force scale of about
244 before losses. Assuming entirely horizontal drive forces instead gives
mass × gravity × rise/run, about 263, per unit of horizontal travel.
The actual controller directs traction along each contact's local tangent
across discrete step faces. These different idealized force budgets therefore
illustrate the assumptions needed for a gradeability estimate. Attribution of
the measured plateau requires contact-force/work and motor histories, chassis
clearance, suspension transients and losses. Assisted climbing at that point
remains a separate qualification task.

[principal-route-mobility.json](../audits/2026-11-30-pixeltanks-genesis/principal-route-mobility.json)
retains both hosts' exact route measurements, later-step timings, remote
support results and post-continuation vehicle states. These runs establish
sustained processing and persistence of both full principal canvases.
Complete traversal of either route remains unqualified. Further world work
should establish and teach viable vehicle, active-suspension and recovery
sequences through the measured obstacles.

## Final source-bound mobility recheck

The frozen candidate `0d33fd5cf9f9712f3e9b56de972a3df4680d7bb8` passed
the complete source-bound
[Linux job 142324160507](https://github.com/techrote/cybersand/actions/runs/46553340580/job/142324160507)
and [Windows job 142336135941](https://github.com/techrote/cybersand/actions/runs/46553340580/job/142336135941).
This section concerns mechanism and native-runtime qualification. Independent
Windows extraction and owner physical evaluation have their own gates.

| Final source suite | Linux checks / ticks / wall seconds | Windows checks / ticks / wall seconds |
| --- | ---: | ---: |
| Track mechanics | 365 / 29,917 / 15.382 | 365 / 29,917 / 12.927 |
| Integrated runtime | 190 / 23,048 / 159.332 | 190 / 23,048 / 101.442 |
| Native amphibious course | 33 / 2,547 / 14.507 | 33 / 2,534 / 9.020 |

All nine matched flat, stair and slope rows retain the source3 kinematic
measurements, clearance flags and body/joint counts exactly as reported.
The frozen apparatus confirms identical initial poses, collider rectangles
and controls across the three architectures. Its flat block is exactly
5,221 actual steps, plus one separately unstepped control-cancellation call;
obstacle driving is 0.75 for 720 steps after 240 settling steps.
The differing physical assembly masses remain explicit in the comparison.

Each platform also reproduces its own source7 principal-world endpoints,
end velocities, furthest positions, final-600-tick progress and remote support.
The complete amphibious result objects are unchanged, including event counts,
positions and all 9,720,600 native Water inventory units. This is a comparison
of retained same-platform report fields; it does not assert cross-platform
lockstep or identity of unrecorded trajectories. Both measured route plateaus
remain present.

Hosted wall costs vary. The final coupled, headless route measurements are:

| World and host | First 2,400 driven steps p50 / p95 / p99 | Further 4,800 driven steps p50 / p95 / p99 |
| --- | ---: | ---: |
| THE TRAVERSE, Linux | 15.706 / 17.411 / 19.708 ms | 16.678 / 18.168 / 19.550 ms |
| THE TRAVERSE, Windows | 9.332 / 9.958 / 10.930 ms | 10.100 / 10.850 / 12.723 ms |
| THE ASCENT, Linux | 1.802 / 1.911 / 2.571 ms | 1.819 / 1.957 / 2.517 ms |
| THE ASCENT, Windows | 1.337 / 2.173 / 4.296 ms | 1.302 / 1.420 / 1.945 ms |

The separate final bare-Rapier flat blocks took 1.436 / 1.659 / 3.021 seconds
on Linux and 1.277 / 1.410 / 2.569 seconds on Windows for sampled, physical-wheel
and linked architectures respectively. Each contains the same 5,221 steps.
These observations preserve the cost ordering while illustrating why a
single hosted ratio is not a universal performance constant. Rendering and
native cells are excluded from those flat-block costs.

The final recheck is appended to
[principal-route-mobility.json](../audits/2026-11-30-pixeltanks-genesis/principal-route-mobility.json);
the earlier original reports remain intact. No controller changes were
introduced during this review. Sampled suspension remains the production
choice because it passes the strict bounded mobility gates with the lowest
body/joint cost and has actual native-world support, material and continuation
evidence. Physical wheels and linked tracks remain useful experimental
workloads with the measured limits above. Complete principal-route traversal
and physical acceptance on the owner's Windows hardware remain outstanding.
