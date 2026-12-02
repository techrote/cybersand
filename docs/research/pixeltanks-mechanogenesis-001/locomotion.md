---
title: Mechanogenesis locomotion and active suspension
status: Current
document-kind: research
scope: Selected raycast control corrections, bounded strut actuation and source-bound locomotion evidence
canonical-for: [mechanogenesis-locomotion]
last-reviewed: 2026-12-02
related-documents: [../../systems/pixeltanks-mobility.md, ../../systems/pixeltanks-track-lab.md]
---

# Mechanogenesis locomotion and active suspension

**Draft/HOLD.** This lane changes the existing selected raycast model and its
ordinary PixelTanks vehicle adapter. It introduces no additional physics space,
clock, body integration or native material owner. Source-local real-Rapier tests
are component evidence; the principal's combined application and Windows package
campaigns remain separate, as does the owner's physical Windows evaluation.

This document retains successive source-bound development results. Earlier
twelve-query Scout and eighteen-query Centipede limits, and the loaded-Sand
stopping failure, describe the earlier executions rather than the final
evaluator. At frozen source `0da9c864a8b51aef532a738d501648b9a62cd65e`, the
bounded support-height correction permits at most 20 and 30 queries respectively;
the local loaded-Sand stopping result is 0.07220 cells/s. The final support-height
and drivetrain sections record the current geometry and restored original gates.

## Selected controller

The ordinary `raycast_virtual` adapter selects `grade_transport`. Its speed
controller uses completed-pose contact-relative motion, matching the suspension
damper and brake observation phase, and subtracts gravity along the actual
contact tangent. Target speed has a finite slew. Per-station normal load,
material friction, shared drive force and shared power still bound traction.
Unsupported stations obtain neither support nor traction. The original
`legacy_endpoint` law remains the Track Lab default and an explicit matched
negative control; earlier source-qualified comparisons are unchanged evidence.

The donor full-grade failure reproduces with the original controller: about
3.708 cells/s downhill for a requested 2.3 cells/s. The new controller's local
matched observation is about 2.265 cells/s, for mass 6 and 12 on the tested rock
and mud coefficients. These are authored game units and coefficient models,
not SI soil calibration. Grade compensation cannot defeat insufficient friction,
engine force or brake authority.

Brakes have their own finite force and absorption-power rating. The production
adapter defaults to twice the engine contact-force limit, retaining the same
friction cap. A retained mass-12 specimen with only 220 force of braking cannot
settle within three seconds after a two-second neutral descent on a 10% grade.
It retains about 12.54 cells/s in its final second. Raising controller gain does
not repair this force deficit. The [original failed development receipt](locomotion-brake-rating-negative.json)
preserves its actual source-file hashes and observations. The executable suite
keeps that under-rated specimen as an explicit negative alongside the separately
rated 440-force braking candidate. No stopping threshold was relaxed.

## Moving support and nonzero centre of mass

Consecutive transforms measure body-origin velocity. The model now uses a
contact-to-origin angular lever with that observation, while retaining the
contact-to-COM lever for the solver's endpoint COM velocity. Both chassis and
support use the correct frame. The actual rotating-support witness has a
four-cell support COM offset and minus-three-cell chassis offset; all eight
ray rows are compared with independent completed transforms.

Sleeping support admission includes tangential support motion, support identity,
material identity/friction, normal and modeled load changes, in addition to
extension. A conveyor can therefore wake and transport a braked chassis without
changing any ray distance. A material change at unchanged geometry invalidates
the previous sleep hold. Equal/opposite contact reactions on dynamic supports
remain applied once at the same world point.

The model's explicit force-balance sleep shortcut applies only to an
unconstrained chassis. Machinery and articulated sections keep their local
suspension controllers active. A real attached-payload experiment exposed a
periodic drop when sleeping one chassis omitted its support impulse but the
connected payload woke it through a joint. This is not repaired by changing
gravity or freezing the payload. Coordinated sleeping of an entire connected
assembly is a future optimization; independently sleeping one support owner is
not admitted for that assembly.

## Bounded active struts

Mechanogenesis Pump/Unweight/Kick do not edit gravity or add a chassis velocity.
Pump retracts the strut rest targets, crouching the machine; releasing it charges
the springs as the targets return. Unweight runs a short extension/retraction
stroke. Kick extends the leading struts more strongly to create actual chassis
pitch. Brace increases contact suspension damping; it does not add chassis
angular damping in the selected raycast mode. An airborne rotating comparison
has exactly equal neutral and braced trajectories. Ride changes the common rest target;
Trim adds an opposite front/rear target offset. These are virtual actuated
suspension struts, not independently simulated wheel bodies.

Each station has a bounded stroke and rest-target rate. Increasing spring
compression stalls at the actuator force rating. Positive and negative spring
potential changes share the same finite actuator power budget: each move is
limited using the exact positive-spring energy difference at the observed
extension, including authored preload. Controlled release is recorded as
absorbed work. The calculation is bounded to twelve scalar subdivisions per
station when a power limit is reached. Passive impact spring loads may exceed
the actuator's lifting rating; that does not authorize an additional active lift.

The default actuator rate is 8 cells/s, total lifting-force rating twice assembly
weight, and total charging/absorption power eight times weight in game units.
Drive response, brake response, slew and actuator ratings are optional reusable
definition fields, with bounded runtime admission. Their defaults do not require
a new catalogue or a second vehicle implementation.

The model records rest lengths, charged work, absorbed work, total power and
stalled station count. This is an explicit spring-rest actuator accounting model,
not a complete hydraulic circuit, fuel/heat law or exact physical belt-energy
simulation. No contact means no external suspension reaction. The unsupported
active/neutral comparison follows exactly the same actual trajectory locally.

## Mass custody and semantic continuation

The ordinary raycast Ballast key refuses the old implicit mass reservoir.
Native captured cargo and actual attached objects remain the machinery owner's
mass sources. Existing explicitly authored ballast and its physical Drop Weight
split retain their original ownership and momentum semantics; this lane does
not synthesize native material or supply a new cargo bank.

An optional `initial_ballast_mass` field now fits explicit finite stock when a
selected raycast vehicle is constructed. Admission requires zero or a positive
amount above the existing 0.001 release threshold, no greater than authored
ballast capacity. It is an authorized machine-construction source of physical
mass, not captured cellular cargo. The stock is included in the chassis's real
mass, centre of mass and inertia at a fixed roof mounting point. Trim acts
through the bounded strut targets and does not move that lumped stock sideways.
An optional `initial_ballast_offset_x` places positive constructor stock at a
fixed horizontal roof position, bounded to ±45% of hull width. Its default is
zero. This permits an authored rear counterweight without a movable mass source.
The offset contributes to actual COM and inertia, remains fixed under Trim, and
is part of semantic definition equality. A changed mounting cannot be accepted
as continuation of the same machine; the rear Centipede section inherits no
stock or offset.

Drop Weight releases the whole stock into the existing independent four-cell
rigid body, with the retained chassis and payload receiving the original
rigid-motion point velocities. There is no refill setter, B-key reservoir or
silent deletion. A two-section assembly fits this stock in the lead section
once. Save admission recognizes exactly two custody states: the complete stock
is fitted, or its one released body is present with the same quantity. Missing,
duplicated, changed or double-owned inventory is refused before reconstruction.
Repeated in-place restoration retains actual body identity; semantic fresh
reconstruction retains the released part's place in the owned body map. The
runtime's separate fleet retirement policy governs whether a machine with a
released independent body may retire.

Vehicle semantic state optionally includes `raycast_actuation`: schema, station
rest lengths and the bounded drive target. Restore validates station count,
finite values and travel/speed bounds before mutating a candidate. It preserves
actual rest lengths while clearing held controls. Support observations, solver
warm starts and transient manoeuvre phases are reconstructed, not serialized.
An old save without this optional field uses the configured rest state and makes
no exact active-stroke continuation claim.

## Hull geometry, real load and articulated traversal

The selected ordinary vehicle has a physical lower-corner hull bevel, defaulting
to four cells where the height permits it. The visible hull uses the same
six-point outline. This removes the rectangular leading-corner obstruction;
it does not move the chassis over a detected step. The native moving-boundary
proxy remains the conservative original rectangle, so bevelled corners do not
claim exact cellular occupancy geometry.

Matched Scout cases retain a rectangular control: both geometries cross a
four-cell step, only the bevel crosses the eight-cell step, and neither completes
the twelve-cell step. The latter can pitch strongly and remains a real operating
limit. Flat-ground drops from 24 and 60 cells at 0.12 radians initial pitch test
impact and recovery with and without Brace; they do not establish arbitrary
moving-edge rollover recovery.

Attached load means an actual extra rigid body and limited joint in the same
Rapier space. The suspension damper coefficient scales by the square root of
local supported mass divided by dry chassis mass, bounded to a factor of four.
This preserves approximately the authored damping ratio as carried inertia
increases. It cannot supply spring lift or additional traction. The carried-load
test retains the dry spring rate, records compression, travels five seconds and
brakes for four seconds. Its stopping criterion is final-second mean absolute
completed-pose speed below 0.1 cells/s, rather than the solver's endpoint speed.
The earlier fixed-damper three-mass payload misses that criterion at about
0.115 cells/s; the [retained development negatives](locomotion-traversal-negatives.json)
preserve the actual observations and file identities. The nine-mass payload is
an overload specimen, not a rated capacity claim.

Centipede now admits two real hinged chassis sections, each using three selected
raycast stations. The six-station assembly limit remains enforced. The public
contact rows use stations 0–5 and paired-side IDs 0–11. Each section's force,
power and modeled-load limit uses only its locally supported physical mass;
the lead controller does not count the rear section a second time. The combined
observation sums section load and power while retaining both section records.
The existing semantic reconstruction and actual limited hinge remain the
mechanical continuity contract. This is one articulated assembly with two
virtual suspension owners, not six physical wheel bodies or a simulated belt.

## Native finite-footprint surface frames and Expedition approach

The following approach and soil-stopping observations precede the final
support-height and drivetrain corrections documented later in this file.

The first authored Expedition borrow bank exposed a separate integrated failure:
its approximately 0.4 slope produced single-cell normals alternating between
vertical and 45 degrees. With finite Sand friction, the latter orientation
opposed climbing more strongly than the actual continuous bank. The ordinary
Scout stalled and pitched sharply despite real contacts, conservative soil
transactions and adequate engine rating. The native hull-coupling impulse was
zero in the inspected stalled state; increasing that coupling was not a remedy.

For a raycast contact whose selected hit is native displaceable material or
one of the existing native hard-soil profiles, the vehicle observes two
neighboring support columns. The additional profiles are PackedEarth (56),
RawClay (103), PackedSnow (105) and RammedEarth (109), matching the frozen
native classification. Cargo excavation eligibility remains unchanged. Their spacing is the
station's finite authored footprint, bounded to 4–12 cells, and each vertical
probe has twice that bounded length. Both shoulders must have actual finite,
upward-facing support within that vertical range. Only then is their slope used
as the pad's surface normal. The primary hit position, material, friction,
support scalar, suspension geometry and force/power limits are unchanged.
Walls, ceilings and missing shoulders retain their original normal; a missing
primary hit remains missing. These observations never change native cells.

A station uses one primary native query and at most two shoulder queries:
at most 12 calls for the four-station Scout and 18 for the entire six-station
Centipede. Articulated observations include both sections. `native_contact_queries`
and `surface_frame_samples` expose actual work each physical turn. The optional
boolean `footprint_normals: false` selects the original cell-gradient frame for
matched qualification. This is a virtual pad orientation estimate, not a
simulated belt. Native soil response still returns through actual geometry and
material probing; the independent TerrainLab bearing/traction scalars are not
silently applied as a second physical force.

The original loose-soil-only 8192×1024 Expedition specimen starts at x160, settles for 90 turns,
then holds full forward drive. It holds Pump only from x320 through x500 and
releases after the far foot of the first bank. The old frame stalls at x398.06;
the corrected frame reaches x1417.11 after 1,890 turns, with peak absolute pitch
0.503 radians. The candidate records 376 conservative cell relocations, zero
lost cells, at most 12 native contact queries per turn and at most 12,615 native
terrain examinations. Both trials execute every requested coupled turn and
retire their actual bodies and native runtime. These values describe this
source-bound specimen, not owner-machine timing or the full 8,192-cell journey.

**Operator approach:** hold **Ctrl+D** before the loose bank to crouch the Scout's
actual powered struts while driving. Keep Ctrl held across the mound, then
release it after the far foot to restore normal clearance. This changes real
supported geometry under the existing force and power limits. It does not
change gravity or add an arbitrary propulsion impulse. The retained
[development comparisons](surface-frame-route-negatives.json) show that the
normal correction alone does not guarantee passage: low-drive and Brace-only
approaches still pitch or stall; raising the ride height can overturn the
Scout. Terrain preparation and recovery remain meaningful operating choices.

The subsequent principal adapter admits all genuine native support to the
native profile owner. This exposed hard-soil rut trapping at the departure
works: without a finite normal for PackedEarth, both old contact variants
stalled at x161.24 after 58 conservative relocations. The four-profile extension
uses the same two shoulder probes and unchanged force/friction limits. In the
same 1,890-turn route, the candidate reaches x1401.40 with 571 conservative
relocations and peak pitch 0.810 radians. The original cell-gradient control
remains stalled. This proof depends on the principal's all-native support
submission; merely changing cargo eligibility was not sufficient.

`test_mechanogenesis_soil_mobility.gd` exercises actual native two-cell
PackedEarth, RawClay and RammedEarth layers over reinforced concrete, and a
six-cell PackedSnow bed. Each advances over 20 cells in the measured two-second
drive window and meets the final-second completed-pose speed threshold of
0.15 cells/s after five seconds of finite braking. Native material relocation,
exact native/Rapier/semantic turn counts, per-contact friction limits, empty
contact force refusal and the twelve-query bound remain checked. Actual walls,
shoulderless ledges and empty space are verified for each hard-soil identity.
Rigid Ice retains zero excavation and its low traction; its longer braking
distance is measured. Native hard steps retain the eight-cell traversal and
twelve-cell refusal observed with the physical bevel.

The earlier loaded Sand case is explicitly a retained stopping negative. Five actual
mass units traverse the deforming bed, then brake to less than two cells of net
additional travel, but continue moving at approximately 0.60 cells/s in the
final one-second pose window. Twenty seconds of braking still gives about
0.24 cells/s. A tested per-contact load-cancellation feedforward alternative
also missed the settled criterion and was rejected; the qualified controller
is retained. The [original failures and experimental patch](soil-mobility-development-negatives.json)
preserve exact results and source identities. That development fixture reported
`settled_stop_passed: false` for loaded Sand and bounds its residual movement;
it does not relabel that case as fully settled. A stationary work operation on
freshly disturbed loaded Sand may still require support deployment or firmer
ground. Physical owner handling acceptance remains outstanding.

`test_mechanogenesis_surface_frames.gd` additionally constructs actual native
ramp, vertical wall, narrow ledge and empty-space observations. It verifies
that fitting preserves material capacity, refuses unsupported shoulders,
leaves cells unchanged and respects the query bound. Its full route uses the
ordinary integrated runtime with native terrain conservation and semantic
progress checks, rather than replacing the bank with a rigid test plane.

## Ordinary vehicle family qualification

`test_mechanogenesis_catalogue.gd` constructs every catalogue entry through the
ordinary Machinery runtime, including actual implements, stowed support feet,
stock and the two-section Centipede. It uses the original Mechanical Proving
Ground apron. Each machine receives six seconds of preparation, three seconds
at half forward drive, three seconds of finite braking, the matching reverse
command and another three seconds of braking. The Excavator receives the same
bounded compact Carry target as the ordinary operator control. No body pose,
material or mass is changed during the physical sequence.

A frozen-source development sample completed 8,640 coupled turns and 85 checks.
Its [complete phase summaries and source identities](catalogue-control-development.json)
precede the optional Excavator rear-counterweight and dry-carrier catalogue
profile. They establish mechanically distinct ordinary machines, rather than
calling bare-chassis component results a family qualification:

| Vehicle | Actual assembly mass | Forward distance in three seconds | Reverse distance | Mean pose speed during final second of first brake |
| --- | ---: | ---: | ---: | ---: |
| Scout | 3.00 | 64.91 | −64.91 | 0.014 |
| Mammoth | 16.00 | 38.87 | −38.88 | 0.085 |
| Terraformer | 7.98 | 32.81 | −32.74 | 0.009 |
| Excavator | 13.50 | 26.66 | −26.52 | 0.644 |
| Atlas | 24.00 | 28.21 | −24.77 | 0.276 |
| Proteus | 6.50 | 53.58 | −53.60 | 0.136 |
| Centipede | 6.60 | 47.64 | −47.64 | 0.0002 |
| Amphibian | 5.00 | 50.12 | −50.12 | 0.012 |

Distances are cells, speed is cells/s and mass is authored model mass. The
fixture checks forward/reverse progress against each machine's finite rated
speed, preserves fitted/equipment mass, enforces native work and per-contact
friction limits, and confirms absent contacts cannot provide traction. It
retires the actual rigid bodies, joints and native World, checks source files
remain unchanged for the whole run, and records platform-selected runtime
binary hashes. The Centipede keeps the eighteen-query six-station bound.

Stopping is qualified as bounded progress, not universal complete quiescence:
all machines remain below one cell/s in the measured final braking window and
move less than six additional cells. Separate `fully_settled_stop` fields use
the stricter 0.15 cells/s criterion. Excavator and Atlas retain an unsettled first
braking window in this sample; Excavator also misses the strict final reverse
stop. Powered implement reaction remains present. This fixture makes no cargo
transport, slope-capacity, aquatic handling or owner-GPU performance claim.

## Executable qualification

`test_mechanogenesis_journey.gd` continues the ordinary 8192×1024 Expedition
through its first 3,440 cells, including PackedEarth works, a deep Sand basin,
the second loose bank, an uphill sand face and a Stone ridge. Every turn uses
the ordinary Machinery runtime. Pump changes the real supported strut geometry;
successive finite terrain winches supply recovery where driving alone stalls.
The [development record](journey-recovery-development.json) retains the second
bank and subsequent grade failures rather than flattening those challenges.

The route starts at x160 and crouches across x320–500, then again across
x2300–3000. Near x2392, the forward/downward winch cast reaches actual firm
ground at approximately (2522, 827). It releases after the machine passes x2480.
On the following climb, forward/upward casts reach the actual rocky slope. With
the keyboard's full reel command the observed machine anchors near x2751 and
again near x2833, releasing after it approaches within 35 horizontal cells of
each actual attachment. The native surface remains mutable and the existing finite
force, power, friction and attachment reach bounds remain unchanged. No native
cell painting or admitted-body pose changes occur during this journey.

**Operator procedure:** hold **D** to drive and **Ctrl** to crouch over the loose
banks. If movement stalls, aim at visible firm ground ahead and press **C** to
deploy the powered winch. Hold **V** to retract while continuing to drive; press
**C** again to release before reaching the attachment. On the uphill sand face,
aim gently upward toward the rocky support and repeat when needed. **X** deploys
the passive anchor and does not substitute for the powered C/V operation.

The full-keyboard development sample completes 6,199 coupled turns and reaches
x3600.35 before stopping to save. Three actual recoveries move the machine
89.32, 82.75 and 73.44 cells respectively; the largest recorded tether force is
324.65 model units and powered-reel demand is 5,194.47 against ratings of 12,000
and 60,000. The route conservatively relocates 7,793 native cells, uses at most
12 contact queries and 17,034 terrain examinations per turn, and retains 3,560
sparse history entries within 1,507,328 allocated history bytes. These values
describe the frozen development source recorded with the fixture, not owner
hardware timing or a claim that full power is necessary for every recovery.

The fixture audits exact native/Rapier/semantic progress, conservative moves,
local recovery protection, per-station friction, absent-contact force refusal,
the twelve-query Scout bound and bounded sparse history. It captures the
far-route native and mechanical state, reconstructs it, waits for an actual
scene-frame boundary, checks the first resumed physical turn against the saved
far-route position, then drives farther and retires all actual owners. Native
and sparse-soil bytes must survive exactly. `CYBERSAND_MECHANOGENESIS_JOURNEY_SAVE`
optionally writes the ordinary `.pxt` continuation for application inspection;
it does not create a separate save format.

The first development version exposed a test-premise error as well as the
already identified reconstruction defect: synchronous backend observations
matched x3600, but a later scene flush returned the machine to its construction
pose near x160. Measuring resumed travel from that unchecked new origin gave a
misleading green receipt. That receipt is explicitly rejected in the retained
record. The final fixture compares every continuation stage with the original
saved far-route pose and consumes the principal's scene-node reconstruction
correction. A successful journey does not imply completion of the remaining
8,192-cell map, loaded grade capacity, aquatic operation or owner handling
acceptance.

`godot/tests/pixeltanks/test_mechanogenesis_locomotion.gd` requires the selected
real Rapier backend. It runs matched grade/load/material cases, the under-rated
brake negative, support wake, offset-COM transport, ordinary vehicle manoeuvres,
actuator power/stall, restoration/refusal, unsupported control and complete
body retirement. It emits actual source-file hashes, runtime version, steps and
per-case observations. The original 79-check raycast suite remains applicable
and preserves its tall-step and thin-ledge negatives.

`test_mechanogenesis_traversal.gd` adds the actual ordinary hull, attached-load,
impact and airborne-Brace specimens. It retains complete observed contact rows
at projected station overlaps for the terrain owner, but its ground is Rapier
geometry: native footprint admission and material conservation are separate
witnesses. `test_tracks.gd` includes the six-station articulated vehicle,
unique identities, section mass/load accounting, actual hinge excursion,
continuation and complete retirement alongside the retained architectures.

`test_mechanogenesis_ballast.gd` covers constructor-stock admission, actual
mass/COM, supported driving, momentum at release, no refill, exact semantic
custody, invalid reconstruction without mutation and retirement. It tests
the actual vehicle owners with stock values Scout 0, Proteus 2, Mammoth 4,
Atlas 4 and Centipede 1.5, plus a four-mass Excavator stock mounted 18 cells
rearward and a lead-section Centipede stock mounted eight cells rearward.
Actual release conserves total mass and measured linear/angular momentum at
those asymmetric mountings. The apparatus does not construct powered implements;
the combined application must qualify stock together with each machine's
actual equipment and native world.

```text
godot --headless --audio-driver Dummy --path godot --script res://tests/pixeltanks/test_mechanogenesis_locomotion.gd
godot --headless --audio-driver Dummy --path godot --script res://tests/pixeltanks/test_mechanogenesis_traversal.gd
godot --headless --audio-driver Dummy --path godot --script res://tests/pixeltanks/test_mechanogenesis_ballast.gd
godot --headless --audio-driver Dummy --path godot --script res://tests/pixeltanks/test_mechanogenesis_surface_frames.gd
godot --headless --audio-driver Dummy --path godot --script res://tests/pixeltanks/test_mechanogenesis_soil_mobility.gd
godot --headless --audio-driver Dummy --path godot --script res://tests/pixeltanks/test_mechanogenesis_catalogue.gd
godot --headless --audio-driver Dummy --path godot --script res://tests/pixeltanks/test_mechanogenesis_journey.gd
godot --headless --audio-driver Dummy --path godot --script res://tests/pixeltanks/test_tracks.gd
godot --headless --audio-driver Dummy --path godot --script res://track_lab/tests/test_raycast_track.gd
```

Set `CYBERSAND_MECHANOGENESIS_LOCOMOTION_REPORT` to retain the complete new receipt.
Set `CYBERSAND_MECHANOGENESIS_TRAVERSAL_REPORT` for the traversal receipt.
Set `CYBERSAND_MECHANOGENESIS_BALLAST_REPORT` for the finite-stock receipt.
Set `CYBERSAND_MECHANOGENESIS_SURFACE_REPORT` for the native surface/route receipt.
Set `CYBERSAND_MECHANOGENESIS_SOIL_MOBILITY_REPORT` for material-bed mobility and the explicit loaded-Sand stopping limit.
Set `CYBERSAND_MECHANOGENESIS_CATALOGUE_REPORT` for the actual ordinary vehicle-family fixture.
Set `CYBERSAND_MECHANOGENESIS_JOURNEY_REPORT` for the continuous route, physical recovery and far-route continuity receipt.
The principal's final source-bound campaign owns platform and combined results.
The surface-frame specimen establishes its bounded combined route and native
relocations. Local component evidence does not establish native platform parity,
actual cargo conservation, full large-world traversal, owner handling quality
or GPU pacing.

### Completed contact observation validity

The vehicle observation now distinguishes unmeasured contact caches from a real
completed turn with zero contacts. `contact_observation_valid` is false after
construction or semantic reconstruction and whenever a requested controller turn
has not completed its Rapier step; it becomes true only when the completed and
requested tick counters agree and at least one turn has completed. Centipede
requires both section observations to be valid. Paused refreshes neither cast
new rays nor mark the cached sample measured.

The focused `test_mechanogenesis_observation.gd` fixture passes 26 checks and four
actual Rapier turns for Scout and Centipede. It covers constructor and restored
paused frames, requests preceding completion, genuine airborne zero traction,
renewal on the next completed turn, rear-only reconstruction invalidating the
Centipede aggregate, and full retirement. This is an observation contract;
mechanical forces and semantic pose reconstruction are unchanged.

### Hosted stopping variation and historical negative correction

The principal's third hosted Linux campaign retained a source-identical stopping
counterexample: the three two-cell hard-soil beds ended at 0.243543 cells/s in
the unchanged final-second, two-dimensional completed-pose metric, above the
0.15 requirement. A fresh local repeat reproduced the earlier 0.003436 result.
Initial local and hosted states matched closely and diverged during actual
cellular traversal; cross-host floating-point amplification through changing
cell contacts is a plausible explanation, not a demonstrated backend diagnosis.
The hosted failure remains a physical qualification failure until a corrected
candidate passes that same gate.

The same hosted campaign improved the loaded-Sand tail to 0.127376 cells/s,
while the original local receipt had 0.600937. Its historical negative was
incorrectly encoded as a requirement to keep failing the strict stop criterion.
The fixture now retains the same bounded-motion admission (tail below 1 cells/s
and absolute additional travel below 2 cells), records the independent strict
0.15 result, and accepts an improvement. The historical failure receipts remain
valid evidence of their exact executions; they are not a required future
physical behavior. Expected hard-soil/Snow/Ice stopping thresholds are unchanged.

### Bounded native support-height continuity

A measured stopping trace isolated a discontinuity in the old point-height law:
with **zero native relocations in the last 100 turns**, one supported station
repeatedly crossed between approximately `(204.896, 367)` and `(205.005, 366)`.
That one-cell compression jump changed its spring reaction by about 70 authored
force units and sustained vertical and pitch motion. Native recovery did not
cause that particular limit cycle. Passive damping multipliers, calculated
critical damping, bounded parking preslip, and low-speed preslip capture were
investigated and rejected: some improved a native bed while worsening another
bed or the existing 0.05 cells/s matched downhill stopping gate. Their failures
and fractional constructor-position probes are retained in
[stopping development evidence](stopping-development.json). None of those gain,
damping or parking-memory changes is in the selected candidate.

The correction keeps the original braking, suspension force and actuation laws.
After an actual primary native hit and both existing finite-pad shoulder hits,
it samples the two native column centers bracketing the primary x coordinate.
Both must provide genuine upward-facing native support no farther than one cell
from the primary support. Their measured height difference must be at most one
cell. A piecewise-linear height through those witnesses supplies the strut's
subcell distance, bounded to a **0.75-cell distance correction** and the original
ray segment. The real primary position continues to own force application,
material/friction/support identity and native soil pressure. The implementation
moves no cell or body transform and adds no impulse owner, force budget, travel,
friction capacity or engine power.

This is a finite virtual-pad geometry approximation for the already admitted
mutable materials, including the four explicit native hard-soil profiles. It is
not a physical track belt or an added native contact force. Rigid terrain,
missing primary support, missing pad shoulders, walls and larger witnessed
height steps retain the prior distance law. Granular support is the native
bearing witness, which can lie below an isolated visible top grain because the
native model requires supporting neighbors. The larger-step control therefore
uses actual hard-soil column witnesses and verifies their measured height
difference before requiring interpolation refusal; it does not assume a painted
Sand rectangle's top row is automatically load-bearing.

The declared maximum is now **five native probes per admitted station**:
one primary, two finite-pad shoulders, and two adjacent column centers. Scout
therefore permits at most 20 queries per turn and six-station Centipede at most
30. Failed admission exits earlier. The native 24,576 examination and 48-move
transaction limits remain unchanged. `surface_height_samples`,
`native_contact_query_limit` and each row's `support_distance_offset` disclose
the added geometry work. The raycast force owner independently rejects offsets
outside the finite bound. Read-only native controls demonstrate a continuous
spring distance across an actual one-cell raster boundary while preserving the
primary position/material, refusing walls, absent support and a larger measured
step, and preserving native bytes.

The original soil fixture retains its 0.15 cells/s final-second **two-dimensional
completed-pose** threshold. The original locomotion corpus retains its stricter
0.05 cells/s matched-grade thresholds, under-rated-brake negative, moving-support
reaction and absent-contact/no-airborne-boost controls. The candidate passed the
original native-bed, locomotion and catalogue component gates in local selected
Godot/Rapier execution. Hosted execution remains the principal campaign's gate.
Fractional-position probes still retain some stopping and loaded-Sand traversal
limits; interpolation is not a universal stopped-ground or all-load guarantee.

### Rejected geometry-only departure envelope

The initial support-height candidate retained the old Scout demand slew of 92
cells/s². Its native stopping and component gates passed, but full drive from
the initial depot tipped the Scout (maximum x about 182.4, followed by a
rear-supported pitch near -1.25 radians). A real Precision-controlled route
reached x3600, and its material custody and continuation evidence remain valid
for that execution. However, replacing the existing required full-demand route
assertion with that slower procedure was **rejected by principal review** as
weakening qualification. The rejected fixture revision and its full-demand
failure remain in the source history and curated evidence. They are not final
route acceptance.

### Final bounded drivetrain correction and restored original gates

The final Scout profile uses the existing finite `drive_slew` parameter at
**46 cells/s²**, giving a one-second rise from zero to the 46 cells/s full-speed
target. The previous 92 setting reached that target in half a second. The
existing target state remains part of semantic continuation. This changes the
rate of drivetrain demand, not requested user input or physical maximum torque,
power, traction, normal force, suspension travel, damping, or gravity. Braking
retains its original direct finite brake law. No coordinate-dependent control,
fixture-only assistance or additional force owner is introduced.

Matched full-demand tests qualify both a one-second rise and an independent
two-second rise (23 cells/s²) under the unchanged 1,890-turn, greater-than-1,150
cell endpoint and below-0.9-radian peak-pitch criteria. They finish at x1387.674
and x1381.303 respectively, with peak pitch 0.70524 and 0.70979. The less intrusive
one-second setting is selected. The half-second setting's tip remains a genuine
rejected profile result. This is a finite drivetrain operating-range correction,
not a lower pass threshold or removal of an existing requirement.

The original full-demand surface and extensive-journey inputs and assertions
are restored as mandatory gates. The operator can hold D to leave the depot,
then use the original **Ctrl+D (Pump)** approach from x320 to x500. Precision
remains a useful optional low-speed control for positioning and equipment work;
it is not required to substitute for this driving gate. The original Pump and
actual terrain-winch recovery procedure remains necessary in the later basin
and escarpment. Full map completion is not claimed.

Final local source-hashed receipts, all with the selected native/Rapier owners:

| Specimen | Checks | Actual turns | Result |
| --- | ---: | ---: | --- |
| Native material beds and hard steps | 151 | 5,580 coupled | Original 0.15 cells/s 2D stopping gates pass |
| Locomotion, slopes, moving supports and manoeuvres | 129 | 10,326 Rapier | Original 0.05 cells/s grade stops and finite-force negatives pass |
| Loaded traversal and suspension impacts | 89 | 11,700 Rapier | Original loaded braking, obstacle and impact requirements pass |
| Native geometry and original full-D matched route | 71 | 3,780 coupled | Original 1,890-turn route gate passes at x1387.674 |
| Original full-D extensive journey and restoration | 26 | 6,163 coupled | Reaches x3600.484, resumes to x3670.126 |
| Ordinary vehicle catalogue | 85 | 8,640 coupled | Differentiation, reverse/braking, ownership and retirement pass |

The final native stopping means are approximately 0.02646 cells/s for each
thin hard-soil bed, 0.08768 for PackedSnow, 0.07220 for loaded Sand and 0.00275
for Ice. All use the original two-dimensional completed-pose measurement. The
extensive journey retains exactly matching native and soil bytes, zero
pose/motion reconstruction error across the next scene frame, and 62.083 cells
of actual resumed driving. The source remains stable throughout that execution.
The separate 26-check observation-validity fixture also passes four real turns.
These local Linux receipts in the cloud engineering environment do not replace
hosted Linux/Windows qualification, owner physical acceptance or owner GPU
pacing. The earlier fractional-position limits remain experimental evidence;
no universal stopped-ground guarantee is inferred from the mandatory cases.
