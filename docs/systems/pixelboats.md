---
title: Pixelboats and generic hydromechanics
status: Current
document-kind: reference
scope: Renaissance candidate controls, force and mass semantics, Workbench ownership, equipment lifecycle and qualification boundaries
canonical-for: [pixelboats, workbench-hydromechanics]
last-reviewed: 2026-12-06
related-documents: [pixelboats-water-adapters.md, pixelboats-flooding-lab.md, pixelboats-large-worlds.md, ../operations/pixelboats-evaluation.md, rigid-body-hydromechanics.md, ../architecture/wave-flow-v1.md, workbench-liquid-equipment.md]
---

# Pixelboats and generic hydromechanics

**PIXELBOATS-MARITIME-RENAISSANCE-004 is an implemented experimental candidate,
Draft/HOLD.** The current branch is `renaissance/pixelboats-maritime-004`, stacked
on [principal PR #940](https://github.com/techrote/cybersand/pull/940) and the
[original Renaissance #816](https://github.com/techrote/cybersand/pull/816).
The [independent CP05 audit](../audits/pixelboats-maritime-004/README.md)
authenticates source `49bbb4b5eeeb67257dc59544782b0ff0c9004b36`, all 17 hosted jobs,
the exact Windows evaluator and its separate extraction evidence. CP05 remains
the strongest qualified inherited checkpoint until the new cumulative campaign
passes. Its hosted graphical rates were below interactive targets; headless
expedition rates are not graphical performance or owner-platform acceptance.

Source describes the additional behavior below. Per-checkpoint evidence must
separately establish which new mechanisms, compound operations and runtime bytes
passed. Unmerged ObjectShard and Rapier research are not runtime dependencies.
The [owner guide](../operations/pixelboats-evaluation.md) owns evaluator controls,
scenario recommendations and the remaining physical acceptance sequence.

## Shared gameplay ownership

Pixelboats uses Main, Shared Workbench, the ordinary physical actor session,
Rapier2D, native World, worker publication and environmental editing. The
`--pixelboats` entry selects this workload; there is no secondary boating World
or presentation-only ocean supplying buoyancy. Native C++ owns cellular material
and compartments. Godot owns input, physical actors, UI and copied telemetry.

The qualified #816 predecessor defines five mechanically different catalog
actors: Workboat (`pixelboat_motor`), Light Skiff, Heavy Barge, Experimental
Hydrocraft and Flooding Test Vessel. The stacked experimental [#940](https://github.com/techrote/cybersand/pull/940)
adds Coastal Rescue Runner, Harbour Tug, Shallow Survey Launch and Floating
Engineering Platform, plus Rocky Archipelago, Coastal Trench, Reef Passage
and Open Water Cargo Route. The nine-vessel/sixteen-scene CP05 successor has a separately authenticated
source and extracted qualification campaign. That inherited evidence does not
qualify later maritime changes or new productive equipment operations.
Profiles centralize hull dimensions, inertial loading,
propulsion and equipment geometry. Each assembly has one compound hull, two
independent payload bodies, a physical anchor body and a drogue body. Eight
carrying pin joints initially hold the four apparatus bodies. The hull's
nonoverlapping shapes are shared by collision, cellular masks and presentation.
No cellular position becomes a separate Rapier body.

### Controls

These bindings apply while piloting a Pixelboat. Workbench editing and existing
modifier shortcuts retain their context; a shortcut chord must not leave a held
boat action active.

| Action | Binding | Mechanical operation |
| --- | --- | --- |
| Forward / reverse | W / Up, S / Down | Slewed body-axis stern propulsion; reduced reverse authority |
| Counterclockwise / clockwise pitch | A / Left, D / Right | Bounded steering torque |
| Pump | Left Ctrl | Increased vessel effective weight while held |
| Unweight | Space | Reduced vessel effective weight while held |
| Anchor | X | Deploy/retract the selected anchor mechanism |
| Ballast | B | Cycle persistent actual ballast mass |
| Trim | Q / E | Move ballast along the hull |
| Brace | Left Shift | Bounded angular damping while held |
| Kick | F | Cooldown-limited stern impulse |
| Drop Weight | G | Release an existing physical payload body |
| Recover cargo | Hold H | Finite winch on the nearest own released payload; release H to stop |
| Tow / release | T | Cast to a real nearby fitting or physical object; release an existing line |
| Reel / pay out | Hold Z / Y | Change the attached line's finite rest length; Ctrl-Z/Y retain editing history |
| Drogue | C | Deploy/retrieve the physical drag device |
| Bilge | V | Toggle discharge of owned internal cellular Water |
| Physics Lab | F9 / panel entry | Live parameters, plots, experiments and explicit export |

Pump, Unweight and Brace are momentary. Pause, input revocation, focus loss,
reset and teardown cancel held actions. Simultaneous Pump and Unweight request
neutral weight. They do not change environmental cellular gravity. Space is
Unweight; Shift is Brace. The predecessor's Space thrust and Shift boost
bindings do not describe this candidate.

## Forces, mass and momentum

The controller applies propulsion at the stern rather than assigning velocity.
New maritime expeditions explicitly select `maritime-v2`; immutable vessel
catalog definitions and existing voyages retain their selected force model.
Distributed native buoyancy, relative-flow drag and entry response act on the
actual admitted hull. Wet occupancy, oriented hull geometry, local angular point
velocity, Water flow and the actual displaced mass determine the wrench.
Progressive planing lift is limited by wet keel support, immersion, available
passive work and finite-step response. A fully immersed hull loses surface
planing support. Inversion does not select an artificial righting target.
The [hydromechanics contract](rigid-body-hydromechanics.md) defines the bounded
planar approximation and numerical qualification; this is not resolved CFD.

For the new model, distributed hydrodynamics owns the empirical Water wrench.
The older overlap-displacement and attempted-cell-contact Water reactions are
partitioned out of the returned body impulse and reported explicitly. Actual
cell relocation, non-Water interactions, granular contact and booked ballistic
parcel recoil/impacts retain their owners. Legacy force-model outputs remain
unchanged. This prevents double-counted support from masking sinking or ascent;
it does not assert exact global cellular-fluid momentum conservation.

Water observations gate wet propulsion. Explicit `shaft_power` limits positive
propulsive work using wet local flow sampled at the stern and the body's actual
point velocity. New expedition profiles supply a finite rating derived from the
vessel's thrust specification. Missing or zero shaft power preserves the original
constant-force control contract for historical setups. Steering remains
available as bounded pitch torque, including an explicit airborne control
capability. This is planar two-dimensional rotation; there is no independent
three-dimensional yaw or roll simulation.

Pump and Unweight add vessel-specific gravitational force while preserving
inertial mass, rotational inertia and native hydrostatic gravity. Default
targets are 2.5 and 0.2 times normal effective weight, with bounded transition
ramps. The carried assembly receives the modifier; released payloads do not.
Brace adds controlled angular resistance without fixing attitude. Kick applies
one bounded impulse at the propulsion attachment and observes its cooldown.

Ballast and compartment Water change actual `RigidBody2D` mass, custom local
center of mass and inertia. `pixelboat_mass.gd` composes absolute properties
from the immutable dry hull, ballast position and a complete Water receipt;
it does not repeatedly add the same incoming observation. Native dynamic-mass
admission retains the immutable physical silhouette and re-expresses sampling
geometry around the updated center of mass.

Internal ballast redistribution conserves linear momentum and spin angular
momentum in the translating old-center-of-mass frame. A uniform change of
reference velocity must not manufacture trim torque. The instantaneous update
keeps the hull collider origin fixed: this is an explicit discrete approximation
that avoids moving terrain contacts and attached pin anchors. It does not
resolve a physical ballast actuator's finite trajectory. Laboratory ballast
addition enters with the local body-point velocity; removal uses the outlet
point velocity. Water transfer uses cumulative ingress and discharge, including
simultaneous throughflow with unchanged final mass. Inlet velocity is estimated
from available native flow; exact historical fluid momentum is not claimed.

Hydromechanical wrench admission and owned-Water receipt consumption have
different lifetimes. A stale force must not prevent an already-completed native
water transfer from reaching actual vessel mass. Receipts are generation and
revision guarded. Small live mass/COM changes use bounded wrench compatibility;
large changes refuse old forces until a fresh valid sample arrives.

## Anchor, drogue and payload lifecycle

The laboratory anchor immediately defines a world attachment below the hull.
The physical mode releases the existing anchor body, which retains its own
collision and Water interaction. New maritime expedition starts select this
physical mode explicitly; old setups keep their saved mode. Both active tethers use a unilateral implicit
spring-damper force law with slack, damping, force ceiling and optional overload
failure. A slack rope applies no force. The boat can rotate, move within slack
and load the tether through waves, propulsion or weight changes. This is an
explicit force constraint, not a Rapier rope-joint API; reported joint counts
count actual carrying pin joints separately.

The drogue is a separate trailing body. Its resistance depends on native wetness
and velocity relative to Water, with tether slack and reversal. Retrieval reels
the device toward the attachment and rebinds its carrying pins only when close
enough. Retraction is not an instantaneous pose reset. Both systems expose
actual state and load telemetry; overload can legitimately break a tether.

Drop Weight removes carrying joints from an existing payload body. Its identity,
mass and solver velocity survive release, so the vessel cannot keep a duplicate
copy of that load. The hull never included the independently represented payload
mass. Detached bodies remain in the ordinary actor roster, interact with native
materials and are cleaned up with that roster. Full reset retires bodies, joints,
callbacks and native ownership together. Saved voyages reconstruct equipment
state and carrying topology on fresh owners before continuing simulation.

## Experimental cargo recovery (#940)

The held H control selects an existing detached payload belonging to the same
vessel within 48 cells of its cradle. A bounded 160-force unilateral
spring-damper pulls the actual two bodies toward each other with equal and
opposite forces and their corresponding COM moments. A cable beyond 64 cells
is released. Capture requires the actual payload to be within 4.5 cells, with
low relative point speed and angular-speed difference; the original two
carrying pins rebind at the retained pose. No body is respawned or relocated.
Release, input cancellation, or simultaneous Drop clears the transient winch;
only the existing detached roster/joints persist. This preserves the original own-cargo recovery mechanism. Cross-vessel and
arbitrary physical-object handling use the separate session-owned tow manager
below; they do not silently transfer payload ownership or create a replacement.


## Session towing, rescue and salvage

`pixelboat_towing.gd` owns at most eight lines in the existing actor session.
Attachment searches the actual bow/stern fittings of the source and target
vessels, or a physical object's center of mass, within a 96-cell casting radius.
Commands require the current session epoch and retained body identities. A
retired actor or invalid generation releases the line instead of redirecting it
to a newly allocated body. No attachment moves either endpoint.

Each taut line applies bounded equal-and-opposite forces and corresponding
moments about both real centers of mass. Its effective inverse mass includes
endpoint rotation. Slack applies no force; overload can break the line. Reel-in
and payout change rest length within 4–300 cells, with finite actuator work and
brake/damping receipts. Pausing, selecting another actor, opening a panel or
losing input clears held reel commands. The live cable display shows actual
endpoints and load. The Physics Lab can select a particular vessel or cargo
body and attach or release through the same generation-fenced manager.

A tow can pull an unpowered casualty, retrieve a submerged physical barrel or
hold cargo beside a receiving quay. Foreign objects remain their original actor
owners; being near a dock does not invent a delivery event. A damaged vessel
must regain adequate displacement and lose actual internal Water to recover.
Repairing an admitted seal is an explicit machinery action, not a scripted
rescue outcome. Saved voyages retain line endpoints, length, loading settings
and work history and rebuild the attachment only after all target owners exist.

## Cellular flooding and bilge

The [compartment contract](pixelboats-flooding-lab.md) owns detailed quantity,
transfer and persistence semantics. Two native vessel-local 14 by 6 grids hold
168 actual cellular quantities. A submerged open port transfers existing World
Water into its associated compartment. Bilge transfers owned quantity back to a
valid exterior Empty or Water location. Blocked outlets retain the water. The
conservation measure is external plus all owned internal Water, rather than
external World quantity alone.

Owned Water contributes absolute mass, local center of mass and inertia; the
solid hull continues to supply displacement. Conservative bounded redistribution
approximates an internal free surface and changes trim-dependent loading. It is
not a resolved sloshing velocity field, sealed-air pressure model, structural
fracture system or heat/solute transport. Explicit marine machinery extends the
same two reservoirs with independently controllable breach areas, ballast intake
and discharge, tank trim, emergency discharge and a bounded depth governor.
Actual contact impulses can damage an exterior seal. Only an immersed exterior
breach admits Water; a dry opening does not create it. The governor meters real
Water against world-Y depth and vertical motion; it supplies no hidden vertical
force. The reservoirs are shared, so floodwater consumes usable tank capacity.

The [Water adapter contract](pixelboats-water-adapters.md) defines Wave, Current,
Inertial and PressureFlow occupancy, point flow and transfer semantics. PressureFlow
now admits conservative compartment transfer in its exact volume-quantum units.
Different laws need not produce identical trajectories. Explicit maritime PF and
PF bulk profiles use a separate versioned live-voyage contract with actual host
mask custody; generic Current/Inertial voyages remain unadmitted.

Native receipts include exact total and compartment quantities, transfer ledgers,
mass properties and a bounded 168-byte occupancy visualization. Ordinary play
draws that owned distribution as a hull cutaway when individual cells are large
enough to read. Optional compartment borders and mechanical overlays remain
separate. The display does not query or advance World cells.

Preserving the external World while replacing a wet owner is refused. Bilge the
compartments first, or use explicit full-world reset, which discards both owners.
This conservative admission rule currently limits wet vessel switching, deletion
and other roster-rebuilding edits. Ordinary terrain and Water painting does not
require deleting the vessel. There is no implicit water-destroying spill fallback.

## Canvases, environments and navigation

All displayed dimensions below are **height by width**; engine `Vector2i` values
remain width, height. The shared canvas admission and large-world implementation
are documented in [large worlds](pixelboats-large-worlds.md).

| Preset | Purpose |
| --- | --- |
| 512 × 512 | Compact mechanical laboratory |
| 512 × 768 | Historical Pixelboats channel |
| 512 × 2048 | Lightweight channel |
| 1024 × 1024 | Deep-water and flooding laboratory |
| 1024 × 2048 | Small exploration world |
| 1024 × 4096 | Substantial exploration world |
| 1024 × 8192 | Principal Long Coast, 8,388,608 cellular positions |

`pixelboats_scenes.gd` creates ordinary editable material recipes for Mechanical
Basin, Wave Laboratory, Constraint Laboratory, Flooding Laboratory, Channel Run
and Long Coast, and retains historical starts. Long Coast progresses through ten
named reaches with a protected harbour, shoals, deep sound, submerged hazards,
rough water, constructed waterworks, narrow passages and a destination harbour.
Its elevated reservoir contains finite real Water; there is no hidden source
painting. Landmarks feed a lightweight strip navigation aid and visited progress.
Compact starts initialize without first allocating Long Coast.

The maritime routes additionally contain useful editable quays, hazardous
shallows, an unpowered damaged casualty in the Archipelago, a grounded skiff in
Reef Passage, physical barge/cargo handling in Cargo Route and a flooded
industrial structure with salvageable objects in Coastal Trench. Geometry uses
the existing material atlas and ordinary collision semantics. The Trench start
provides real solid loading chosen so Water-tank control can span neutral
buoyancy for the selected hull. Navigation, towing, recovery and ascent must
occur through continuous physical motion; landmarks do not teleport the vessel
or certify success.

The native wave/current actuator changes retained wet-face flux without emitting
material. The authored apparatus uses a bounded 16 by 128 region; generic driver
admission retains its separate 4,096-face ceiling. Phase advances only at semantic
World ticks. Mailbox receipts, request IDs and World generation distinguish
requested settings from accepted application. Offscreen physical activity is not
disabled by the camera. Terrain, water, sampling and presentation locality must
be assessed separately; merely allocating the principal canvas is not a
successful traversal or a performance result.

## Physics Lab

`pixelboats_lab.gd` schedules the same ordinary controls and parameter commands
used during play. Its eleven presets exercise equilibrium, Pump oscillation,
Unweight re-entry, anchored thrust, overload, ballast redistribution, payload
release, drogue stability, progressive flooding, bilge recovery and compound
excitation. Scheduling uses actual physical ticks; skipped ticks are recorded.
Reset the world and equipment for comparable repeated experiments.
The flooding and recovery presets explicitly add 0.5 ballast. Select the Flooding
Test Vessel to examine sinking; a vessel whose full displacement still supports
its flooded mass is not expected to sink merely because a compartment is full.

The panel exposes bounded control, tether, ballast, trim and transfer parameters,
pause/step/speed controls, selectable overlays and a 900-sample history ring.
CSV export is explicit and per session. Missing measurements remain unavailable;
native impulses divided by physical delta are labeled force estimates. Display
FPS and semantic simulation throughput are distinct quantities. An experiment
button is not independent physics and does not itself constitute qualification.

## Persistence and editing

Authored setup saves and live voyages have different scopes. A setup stores
recipes and configuration; a material-ID flatten cannot preserve Wave fractional
quantity or retained flux. The candidate `CYBOAT1` live-voyage route uses a paused
native checkpoint, exact compartment grids, current physical-part poses and
velocities, vessel parameters, equipment state, camera and navigation progress.
`pixelboats_persistence.gd` validates bounded value data and a checksum, then
uses the existing prepared owner transaction for reopening. It resumes paused
with held weight/Brace inputs neutral. Restore must not install reservoir water
over an unrelated running World.

The host adopts the saved native completed-tick boundary before continuing, while
the new physical actor session begins a fresh local tick epoch. Absolute native
and physical tick numbers therefore need not match after reopening. Exact cell
quantities independently determine accepted Water mass, center of mass and
inertia; a valid file checksum cannot authorize inconsistent loading fields.

This is application continuation, not serialized Rapier solver caches or a promise
of bit-identical future rigid-body trajectories. Existing persistent-area travel
has its own narrower domain and must not infer support from the voyage format.
The Wave `pixelboats-voyage-v2` envelope adds explicit machinery and tow state.
Experimental PF/B2 starts use `pixelboats-pressure-voyage-v1`, native capsule 2
and an exact host-mask adjunct with a validated proxy-to-owner roster. Its
native CYPS4/8 stream, C1024 capacity and selected law must agree; the saved
pressure history is restored without a fresh gas census. An authenticated `pixelboats-voyage-v1`
Wave file migrates without rewriting native checkpoint bytes, original body
properties or definition hashes; unsupported carriers and inconsistent custody
are refused. Held throttle, pitch, weight and reel controls reopen neutral.
Save/open failures leave an explicit refusal; source inspection alone does not
qualify the fresh-process workflow.

## Qualification routes and remaining gates

Existing native hydromechanics, Wave driver, mailbox and ordinary Workbench
tests remain relevant. Renaissance adds pure compartment and mass laws, exact
native flooding/bilge, all scene/canvas contracts, actual compound-mechanics and
full-owner flooding witnesses. `test_pixelboats_large_world.gd` drives the real
boat through ordinary input, paints the far edge and records measured progress,
semantic ticks, region crossings and memory; route geometry tests are separate.
`test_pixelboats_voyage.gd` saves a wet loaded vessel with released equipment,
then a fresh Godot process compares exact owned water, actual mass, all
physical-part states, equipment topology and subsequent simulation. The qualifier
uses sequential `--voyage-create` and `--voyage-reopen` invocations so the creator
has fully exited before restoration. Both original logs, native/source identity,
file hashes and independent process-lifetime nonces bind that handoff. A
well-formed file with deliberately inconsistent Water mass must leave the prior
owners unchanged.

The new campaign retains every inherited population, deadline and threshold.
Added witnesses cover progressive hydrodynamics, bounded shaft work, real
cross-vessel constraints, conservative Wave/PF machinery, historical CP05
migration and wet two-vessel save/reopen with physical tow continuation. A
separate ordinary-Workbench scenario witness exercises keyboard approach,
attachment, reeling and casualty pumping. Each result must identify its exact
source, native runtime, platform and process completion.

The full native/Godot regression, sustained principal-world operation, fresh
process continuation and actual extracted Windows evaluator remain independent
release gates. The Windows 11 Ryzen 5 5600X / TITAN RTX, 1920 × 1080 Compatibility
rendering experience still requires owner physical evaluation. Keep the draft
in **HOLD**, with no automatic mainline merge.
