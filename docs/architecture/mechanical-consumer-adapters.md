---
title: Mechanical consumer adapters
status: Current
document-kind: contract
canonical-for: [mechanical-consumer-adapters]
scope: Draft/HOLD value adapters for captured mechanical consumers, original vessel and flight laws, and finite supported actuation
keywords: [Rapier, vehicles, vessel, aircraft, traction, actuator, native, generation]
last-reviewed: 2026-12-12
related-documents: [rapier-owned-physics-sessions.md]
---

# Mechanical consumer adapters

**Current implementation in the mechanical convergence candidate; Draft/HOLD.**
These components supply working consumer interfaces over the selected production
owner. They do not migrate complete PixelBoats, PixelTanks or PixelFlyers
applications and do not replace native material or structural authority.

## Authoritative binding and delivery

`mechanical_consumer_adapter.gd` binds one live authority, its verified semantic
capture provider and the host's live `world_generation` / `roster_revision`
provider. `sample()` checks the actual command status, capture and completed
observation, and returns detached values with an adapter-local ticket. The
configuration supplies authored COM, inertia, supported geometry and joints;
these properties are never inferred from an observation's bounding size.

`prepare(ticket, intents)` repeats the live capture before retaining a private
command batch. `submit(ticket)` repeats the boundary check before invoking the
sole owner's existing queue API. Editing returned observations, source intentions
or the returned plan cannot mutate the retained batch. A new completed step,
World/roster identity, property drift, pending owner command or retired binding
refuses the old plan. Dynamic owners additionally require the actual
`roster_revision` in their envelope. Static owners keep their existing schema.

The selected synchronous specimen route uses `deliver(ticket, intents)` when
planning and queueing share one main-thread call. It repeats the complete live
frontier/property read, builds the private value envelope and queues it without
an intervening callback or yield. That removes one redundant capture compared
with a separately deferred `prepare`/`submit` pair. Both interfaces retain whole
batch validation, zero-effect suppression, exactly-once tickets and the sole
owner's advancement authority.

An owner may cancel accepted, unconsumed work without dispatching it. The adapter
requires `accepted_sequence == settled_sequence`, where settled is the maximum
of dispatched and cancelled sequences. The completed observation must still
agree with the real dispatched and published sequences. Cancellation is never
reported as a physical dispatch.

## Prepared native segment command reads

`rapier_semantic_reconstruction.capture_for_commands()` adds a narrowly scoped
planning read for native interval owners. Ordinary `capture()` and reconstruction
remain unchanged. The planning read verifies actual public properties and returns
the previous completed mechanical publication's duration; the adapter separately
uses the next prepared segment duration from the live interval status. It never
turns an in-progress native interval into a serializable native ownership state.

The binding checks interval identity, phase, completed segment index, native
identity/generation/lease and roster before and after every provider call and
before queue delivery. `idle` admits interval-wide per-time loads. `prepared`
admits that segment's commands. `ready`, dispatch, completion-pending and fault
phases refuse command planning. Finite actuators on a bound native owner require
`prepared`, because their effort/work budget needs the actual next segment
duration. Wrong whole-tick budgets are refused for subsegments. Native instance
IDs are opaque signed 64-bit Godot values, not positive generation counters.

The actual selected-engine segment campaign uses 1/2/4/16 segments with a real
native World, live mechanical bodies and native-issued interval receipts. It
qualifies accepted cancellation followed by a fresh command batch, unchanged
unconsumed motion, sustained load time accounting, prepared finite actuation,
cancellation/reprepare refusal of old plans, stale properties, dispatch callback
refusals and actual native World generation replacement. Its native material
roster is empty; it does not relabel the Water workshop's existing one-segment
bridge as a completed migrated multi-segment vessel application.

The adapter never calls a solver or native World operation. Its successful
submission is queue acceptance; physical effect is established separately by the
completed owner observation. `cancel()` cancels only unsubmitted adapter values.
It cannot undo a queued owner command, a native material effect or a solver step.
Consumer retirement releases only its own values and binding, not the host's
mechanical resources or World. Host retirement remains independently owned.

## Command coordinates and bounded work

`mechanical_consumer_commands.gd` accepts central wrenches/impulses, explicit
torque, sleep/wake and three point conventions. `point_force` / `point_impulse`
use world points and world vectors. `local_force` / `local_impulse` rotate both
the authored local point and local vector. `offset_force` / `offset_impulse`
already carry world-axis offsets relative to body origin. The last convention
preserves the original flight model's distributed output without subtracting
COM twice. The backend accounts for COM. Zero-effect commands and unchanged
sleep publications are omitted, so they consume no queue sequence and do not wake
a sleeping body.

Complete validation precedes any returned envelope. Capacity remains the owner's
4,096 commands. Properties, geometry and joints use the existing bounded semantic
schema. Static sleep is inapplicable in semantic reconstruction even when the
selected backend's raw sleep field reports a fixed body inactive. Static bodies
cannot be command targets; their external reactions are reported explicitly.

## Existing vehicle laws

The unchanged `pixelboat_controller.gd` and `pixelboat_profile.gd` are selected
from #816 at `e8fc96ad5ad2a585f0994c245be7c3b2c46e9da6`. The unchanged
`pixelflyers/flight_model.gd` is selected from #861 at
`e78ee70b03696f8a9e49b1afb11f7ac25b20463a`. Full application, native, weather,
rendering, equipment and save histories are not imported with these pure laws.

`mechanical_environmental_forces.gd` translates their actual outputs. Vessel
thrust is applied at the authored propulsor; only the remaining steering/brace
torque is added. Effective-weight changes are an explicit force difference from
the configured backend gravity, with no change to native Water gravity or mass.
Wetness still comes from the native host. The flight adapter preserves each
post-cap force entry and adds only `control_torque`; adding `total_torque` would
double its application-point moments. It verifies the supplied mass, inertia,
COM and summed wrench against the captured body. Atmosphere time and cellular
support/damage remain application/native inputs; this adapter owns no weather
clock and substitutes no rigid-body damage model.

The flight wrench check distinguishes the model's angle-rotated COM from the
captured float32 rigid basis. Both centres must already agree under the existing
property check. The donor wrench is checked about its declared centre with the
original rejection tolerance; the adapter separately reports the moment about
the actual captured-basis centre and com_roundoff_moment. A larger 280-cell
native body exposed a 0.039 torque-unit difference at approximately 6,862 force
units, despite a valid original model result. Treating that small basis rounding
difference as an invalid donor sum incorrectly halted the prepared interval.
No donor formula, force location or declared-wrench tolerance was changed.

## Native material glider

The planning wrapper mechanical_material_consumer_owner.gd extends the existing
object_shard_owned_session.gd solely with a command-planning capture.
It does not override advancement, native ownership, admission, geometry
installation or retirement. The view fences the native World, material session,
body generation, active mechanical roster, completed publication and acknowledged
geometry. It reads actual properties/shapes and refuses an out-of-contract
mutation. A native Draining record that retains residual inventory after its
collider retires is not a force recipient: has_body and the exact active roster
are required. This planning view is not semantic reconstruction of material,
complete solver capture, or admission of foreign joints.

The adapter also retains the provider's detached consumer frontier alongside its
verified mechanical capture. For this owner the frontier contains actual native
session, body, material and geometry revisions. A real Wood ignition increments
material revision without changing geometry, mass or mechanical step. The old
force plan is therefore refused even when its mechanical configuration still
matches; a fresh sample may plan against the new native state. Wrong native
session/body generation, attempted damage during a prepared segment, and an old
prepared force plan across cancellation plus wing damage are qualified controls.

The host mechanical_material_flight_specimen.gd constructs 280 actual Wood cells
over a native Stone landing surface. The sole material owner promotes the coherent
glider and accepts one launch impulse. Every subsequent aerodynamic command uses
the unchanged #861 force model through the common consumer adapter, followed by
that owner's explicit preparation, advancement and native completion. Four
segments form one 1/60-second native interval. This host admits one, two, four,
six or eight segments; sixteen would violate the donor's 1/600-second minimum
planning duration and is refused before resources are admitted.

Main-wing and tail regions are authored provenance metadata, not duplicate
material. Surviving native structural Wood cells determine each region's area
fraction and body-local centroid. Native mass, COM, inertia and rectangles remain
authoritative. After a cut, the child fragment's native origin and parent
provenance identify its retained tail cells. The parent loses that area, while
the child continues receiving passive aerodynamic forces at its own material
centroid. Control authority is retained only by the actual native body containing
the authored control cell. No aircraft root/linkage flags are fabricated.

Fuselage drag area also follows native retained cells. After the representative
cut, its authored 36-unit area becomes 26 on the parent and 9 on the tail;
one unit corresponds to the three removed connecting cells. Reconfiguration
changes only that geometry-derived profile property and preserves the model's
admitted continuation state. Both fragments never retain the original complete
fuselage area. Earlier development traces with that duplicated area are retained
and superseded by the corrected physical sequence.

The representative physical sequence removes four wing cells twice, then
removes the three-cell tail connection through the established native Workbench
erasure contract. Native geometry acknowledgements precede the next command
sample. The parent keeps its RID; the child joins the roster; old adapter tickets
retire. Exactly 269 Wood cells remain. Both bodies continue through real terrain
contact and settle. This is progressive **explicit native erasure**, not an Acid
corrosion claim. Existing ObjectShard campaigns own the chemistry qualification.
Native material records and existing save formats are unchanged.

The specimen samples a caller-owned analytic atmosphere at each actual surface
centroid using elapsed mechanical time. It has no second weather clock and does
not import the absent PixelFlyers atmosphere/support/linkage application.
Continuous external aerodynamic commands can keep the settled bodies awake;
this specimen does not establish sleeping-flight behavior. Large-world flight,
Water landing, native aircraft support laws and complete PixelFlyers migration
remain outstanding. An earlier higher launch left the bounded native World and
was correctly refused as NotResident; that adverse probe is retained. The
practical fixture starts nearer its landing surface rather than changing the
native boundary or claiming rollback.

The sixth Mechanical Consumers workshop family exposes the native glider,
wing-erasure and tail-separation controls. Damage pauses play; resume and
single-step continue the same World. Rendering geometry refreshes when the
authoritative roster revision changes. The original five families and their
qualification populations remain intact. The added smoke sequence performs
600 native intervals including both wing edits and tail separation, checks the
1920×1080 control bounds, and returns naturally to the launcher. Native material
capture/reconstruction remains explicitly unavailable.

The development actual-engine campaign passes 40,397 assertions over 10,564
owned solver segments and 2,041 native ticks, including three complete 600-tick
damage/landing sequences. One and four native workers produce identical full
traces at four segments per interval; eight segments has separately retained
physical output. With aerodynamics disabled, the same undamaged body descends
to y=175.225 with vy=54.371 after two seconds; the aerodynamic counterpart is at
y=128.312 with vy=3.443. The unchanged original vehicle regression remains
3,915 assertions / 842 steps. The six-family headless scene smoke passes 1,076
checks and eleven World admissions with natural launcher return. These are
development execution results on native SHA f48d6f1df8506e94fca979cc0ec3c513859b023f5b7d880f01e6df1933c7ab06,
not a physical owner or independently extracted Windows claim.

## Tracked contact seam

The same file expresses #860's bounded virtual spring/friction contact law using
one completed sample, at most 24 copied contacts and a supplied belt speed. Each
contact is generation/step-bound. Dynamic support receives an equal and opposite
impulse at the same world point, including its actual COM point velocity. Native
terrain or fixed support produces an explicit external-reaction receipt. That
receipt is not a material displacement command or a claim of reciprocal native
momentum/energy. Native bearing suppression, ground frames, finite drivetrain
state, cargo and excavation remain the host's obligations.

For a dynamic mechanical roster, every contact additionally carries the integer
`roster_revision` from the same `sample.status` as its generation and step.
`mechanical_environmental_forces.virtual_contacts` requires that revision before
translating any contact. Geometry acknowledgement, body retirement and logical-ID
reuse may all change the roster without consuming a mechanical step. Rebinding
the consumer and issuing a fresh command envelope does not renew contact data
captured against the previous geometry. Missing revision is `contact_schema`;
a stale or non-integer revision is `stale_contact_roster`. Static rosters retain
their original exact contact schema. Empty contact lists remain valid.

The host must collect fresh contacts after rebinding a changed roster; it must
not stamp old observations with a new revision. This fence concerns mechanical
membership and geometry. Native terrain sampling, material revisions, bearing
decisions and native reaction custody retain their separate host/native contracts.
The [010B focused correction record](../audits/cumulative-development-baseline-010b/shared-mechanical-substrate.md)
retains the actual stale-contact reproduction, current-source physical controls
and the unchanged backend selection.

## Supported finite actuation

`mechanical_finite_actuator.gd` adapts the instantaneous work law from #858 and
#885. `rotary()` supports a free pair, a fixed reaction, or one passive,
zero-softness pin connecting both authored COMs. Passive angular limits are
allowed and measured independently. Off-COM pins, active backend motors, springs,
multiple pins and additional endpoint constraints explicitly refuse this rotary
law. No effective inertia for an arbitrary constrained assembly is guessed.

The angular impulse respects both `torque_limit * segment_delta` and the
conservative bound `abs(J * relative_omega) + inverse_inertia * J² / 2 <=
power_limit * segment_delta`. The speed setting is a controller target/cutoff,
not a hard post-step velocity bound. Contacts, passive limit impulses and the
selected backend's angular integration cap remain separate effects. Low-rate
free and COM-pin fixtures measure actual reciprocal angular momentum; that
scoped result is not generalized to arbitrary machines or high-rate motion.

The separately scoped `fixed_pivot()` admits exactly one fixed endpoint and one
moving body joined by a single zero-softness passive pin. Its anchors may differ
from the body's COM. It refuses free displaced-pin pairs, active motors, springs,
multiple joints, additional endpoint constraints and a separated current anchor.
Its immediate command work still uses the moving body's intrinsic inertia. The
parallel-axis value `I + mass * distance(COM, pivot)²` describes the isolated
post-constraint response; using it to enlarge the pre-constraint impulse budget
would incorrectly admit excess instantaneous work.

The fixed-pivot receipt reports that effective inertia, actual anchor error and
the isolated-from-rest angular and COM-velocity response. A fixed motor reaction
receipt represents the opposite authored torque impulse; it does not incorporate
the passive pin's separate solver reaction. Native/contact impulses are also
additional work. The actual campaign covers 60 first-response combinations,
120 passive continuation steps per combination, sustained forward/reverse,
brake, position and free modes, passive limits, eight actual refusal assemblies
and a power-budget negative control. It preserves measured passive angular-rate
drift in free mode rather than interpreting zero motor commands as exact solver
energy conservation.

An axial spring/tether supports unconstrained endpoints, including a fixed
anchor, with authored attachment points, finite effort and power, optional
tension-only behavior and explicit external reaction. The same conservative
instantaneous work bound includes translational and rotational effective mass.
No solver-cache serialization or native excavation-energy claim follows.

## Qualification and remaining application work

The synchronous command-boundary campaign retains three alternating-order
repetitions per population, each with 20 warmup turns and 120 measured turns.
Both pipelines complete identical actual mechanical states. The local selected
Linux runtime measured these medians of repeated p50 costs:

| Bodies | Sample + prepare + submit | Sample + deliver | Cost ratio |
|---:|---:|---:|---:|
| 1 | 590 µs | 429 µs | 0.727 |
| 4 | 2,041 µs | 1,494 µs | 0.732 |
| 16 | 6,138 µs | 4,313 µs | 0.703 |
| 64 | 15,204 µs | 10,840 µs | 0.713 |

This supports selecting the atomic path for the synchronous workshop hosts.
Full live geometry/property verification remains expensive: the 64-body p50 is
still about 10.8 ms before the solver or native turn. All repeat distributions,
cold costs, p95/p99/worst latency and separately measured mechanical advancement
remain in the source-bound delivery receipt. This result measures one consumer
boundary on the local shared host; it is not ordinary Workbench legacy throughput,
native semantic throughput, graphical FPS or owner-machine performance.

The exact-source `f0be6d0bc7` rerun with pinned hosted native
`0123a1665f2311ce84cb9010aca1dc1c13151aafaab132280c5092bef2131cc0`
also passes numerical parity, but preserves an adverse four-body timing result:
atomic/deferred median ratios are 0.696, **1.088**, 0.733 and 0.674 for 1/4/16/64
bodies. The four-body atomic p50 median is 2,261 µs versus 2,079 µs; the 64-body
atomic median remains 11,081 µs. Individual timing tails and matching solver
durations vary substantially; their cause has not been isolated. Both original
and pinned-run distributions remain in `vehicle-development-003.json`. Selection
of the simpler synchronous path does not imply a universal measured speedup.

The actual selected-engine suites cover live binding/force coordinates,
original vessel/aerial output plus actual six-station ray support, and finite
rotary/tether response. They measure physical velocity/torque response, explicit
refusals, no replay, unchanged zero-effect sleep, passive pin limits and natural
resource completion. The development evidence register retains original failed
attempts and runtime/source-file identities separately from later passes.

`mechanical_consumer_specimen.gd` is a reusable executable host for six opt-in
workshop specimens. Its Water case uses the existing Workbench bridge as the
semantic assembly's one owner. It samples one actual native propulsor cell,
queues original-controller commands, performs real native coupling preparation
and packet application, advances that owner once, then completes one native
semantic tick. Those two clocks are recorded separately. A failed native tick
after consumed mechanics faults the host; no rollback is claimed. The original
six-rectangle hull uses a zero-gravity pressure/propulsor specimen so the existing
bounded native pressure law is not mislabeled as the complete donor's distributed
hydrodynamics, flooding or equilibrium flotation model.

The live Water campaign measures 120 turns on each of 1/2/4/6 native workers,
an actual dry control, exact retained Water quantity and the combined native
impulse plus original-controller force/torque response. Native mechanical workers
remain configured independently. Traction, flight and rotary hosts exercise
capture, fresh-generation reconstruction and subsequent actual evolution. The
flight host retains the original finite actuator continuation; native hosts
refuse mechanical-only capture. Ordinary application smoke selects the
six visible specimens, replaces worker populations, returns to the launcher
and verifies that the retired scene and mechanical leases are released.

The additive native Sand boom uses the same one-owner Workbench route with a
fixed base, a displaced passive pin and a finite driven beam. Real native contact
receipts and actual material displacement accompany ordinary native evolution.
Its completed-sample motor ratings are 6,000 torque units and 1,200 power units;
native impulses are applied separately before advancement, so these ratings are
not a bound on the combined solver/native system's work. Sand retains material
ID 2 in the native World; no copied cargo bank or paint-based deletion is used.
The fixture measures forward resistance, reverse release, exact Sand/Stone
quantities and matched empty-terrain/neutral controls on 1/2/4/6 native workers.
Original Water, virtual-track, flight and COM-pin populations remain unchanged.

The #860 `mechanical_terrain_command`, cargo and terramechanics subsystem is not
present in this selected production native runtime. Its established native
custody operations require a separate selective integration before bucket
capture/dump or complete excavation can be admitted. The boom demonstrates
native contact and conservative cell displacement, not that absent cargo seam.

Run the opt-in scene at `res://mechanical_consumer_workshop.tscn`. W/S drive,
A/D steer, Shift brakes/braces, P pauses, N steps and R creates a fresh World.
Sliders support deliberate low-rate inputs. The scene also provides native worker
selection, capture/reconstruction for the three supported mechanical specimens,
optional bounded timing, a Physics Workshop return button and the existing F2
launcher route. Native pixels and detached completed mechanical observations
drive the display. It does not alter ordinary Workbench defaults or save formats.

The source-bound smoke invocation is:

```sh
Godot --headless --path godot res://mechanical_consumer_workshop.tscn -- --mechanical-consumer-smoke
```

Its terminal record must be accompanied by a successful initial READY record,
a clean engine log and natural exit zero. A successful terminal marker alone
does not qualify startup: the first local development attempt exposed a root
`add_child` during scene `_ready`; admission now defers until the scene is ready,
and the adverse attempt is retained in the evidence register.

Complete donor application migration still requires actual native material
ordering for the vessel/machinery applications beyond their existing single-segment bridge,
flooding/cargo custody, full aircraft support/linkage authority beyond the admitted
ObjectShard glider seam, finite track/controller state,
broader supported reconstruction, complete Workbench consumer integration,
long-world/performance qualification and Windows owner evaluation. A passed
mechanical specimen does not satisfy those separate consumer admission gates.


## Consumer admission register

### Cumulative mixed-consumer boundary

The cumulative reconciliation selectively adopts the value-only
`environmental_vehicle_batch.gd` and its actual-engine specimen from #891 at
`acccbdfc9294c61c40e3f0721081fd17bb3ee3d8`. No complete vehicle application or
additional simulation owner is imported. The batch composes the three existing
force translators, validates the combined command capacity, and returns values
for one generation-fenced adapter delivery at the actual prepared frontier.

The original five-case preflight was executed on the cumulative native runtime.
Its 1/2/4-segment wet cases and four-segment dry control completed, but its
sixteen-segment case failed: the unchanged flight model refuses durations below
1/600 second, while sixteen native subsegments are 1/960 second. The original
922-check execution with three failures is retained in the cumulative audit;
it is not reported as a passing original programme contract.

The cumulative adapter now refuses that duration for the entire mixed batch
before translation or queueing. The scoped successor executes 1/2/4/8-segment
wet cases and the unchanged dry control with the original point-wrench error
bounds, then verifies actual sixteen-segment preparation, zero consumed native
and mechanical time, unchanged native material and successful cancellation of
the unsupported mixed reservation. Native/ObjectShard support for 1–16 segments
is unchanged. Initial Linux execution passes 1,487 checks with natural exit zero;
final source-bound and extracted-platform qualification remain separate.

The common consumer frontier still requires the following downstream work:

| Programme | Retained compatible seam | Separate integration obligation |
|---|---|---|
| PixelBoats #816 | Original controller wrench, propulsor application point, actual native wetness, shared prepared delivery | Distributed hydrodynamics, compartments, flooding/ballast, equipment and exact Water/cargo custody |
| PixelTanks #860 | Completed ray contacts, bounded reciprocal point impulse, finite actuation and native Sand boom | Native soil/cargo/relocation ownership, drivetrain continuation and removal of the donor's separate advancement path |
| PixelFlyers #861 | Original per-surface force law, residual control torque, geometry/COM checks and coherent glider fragmentation | Completed shared weather time, full aircraft linkage/support and removal of direct donor velocity/force writes |
| Environmental convergence #891 | One combined value batch and one interval owner | Actual mixed native occupancy, material exchange and full application/persistence migration |
| Salva #888 | Selected backend and generation-fenced owner semantics remain available | Transactional native reservation, stable particle identity/retirement receipts, mass-volume calibration, escrow recovery, reaction timing and supported capture |

The inspected Salva source is `4385f1e16f613d5e1930ac7b32f3848f93ff27f5`.
Its frozen private-World exchange is not a live Workbench transaction. No Salva
space, particle lifetime, conversion or second clock is introduced here. The
mixed specimen has empty native occupancy, authored fixed ray support and
analytic wind; it does not establish hull displacement, native reciprocal
momentum, full vehicle coexistence or native-material reconstruction.

| Capability | Disposition | Qualified boundary and remaining obligation |
|---|---|---|
| Shared value force, impulse and torque interface | Implemented and qualified | Completed live properties, generations, optional native material frontier, correct application points and stale-plan refusal. Submission alone is not response evidence. |
| Prepared native segment consumer commands | Implemented and qualified | Actual native preparation/readback with distinct observed and next-segment durations; cancellation and partial effects remain owner-controlled. |
| Native material flight planning | Implemented with identified limitations | Same-World native Wood, actual erasure/ignition frontier, dynamic fragments, material-derived surface and drag geometry, changed mass/COM/inertia and terrain landing. No native inventory reconstruction or full aircraft support graph. |
| Original vessel force/control adapter | Implemented with identified limitations | Five original six-rectangle hull controllers and application-point thrust; actual native Water wetness, existing bounded pressure and exact Water accounting. Distributed hydrostatic buoyancy, flooding, anchors and complete PixelBoats hydrodynamics remain outside this runtime. |
| Virtual tracked contact adapter | Implemented with identified limitations | Actual six-ray suspension, bounded friction, reciprocal impulse to admitted dynamic support, explicit fixed-support reaction. Full drivetrain/terramechanics migration remains outstanding. |
| Finite rotary and fixed-pivot actuation | Implemented with identified limitations | Measured free/COM-pin pairs, separately bounded single fixed passive pivot, limits and instantaneous work controls. Arbitrary joint networks, active backend motor combinations and conserved work with additional native contact are not admitted. |
| Native Sand boom | Implemented with identified limitations | Actual supported native contact/displacement, reversal and exact Sand/Stone census on four worker settings. The absent native bucket/cargo excavation subsystem is not replaced. |
| Supported mechanical reconstruction | Implemented and qualified | The three original non-native specimens retain public mechanical state and admitted flight controller continuation. Native Water, Sand and glider capture is explicitly refused. |
| Practical Mechanical Consumers workshop | Implemented and qualified locally | Six families, pause/single-step, native workers, damage, optional timing, control bounds and natural launcher return. Final independent extracted Windows execution and physical owner review belong to cumulative delivery gates. |
| Complete individual vehicle applications | Research/integration work remains | No wholesale PixelBoats, PixelTanks or PixelFlyers programme admission follows from these shared components and specimens. |

The initial COM false refusal and out-of-residency flight probe remain adverse
observations. Earlier full-fuselage-per-fragment traces are superseded by the
native-area partition. The four-body atomic delivery timing regression and
64-body capture cost remain in receipt003. Process durations on different builds
or a shared host are not a matched performance comparison. These limitations do
not alter the ordinary Structures-off default, material identities, renderer
bound, native authority or existing save contracts.
