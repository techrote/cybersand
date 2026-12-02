---
title: Bounded machinery laboratory contracts
status: Current
document-kind: reference
scope: MACHINERY-LAB-001 additive prototypes, ownership boundaries and experimentally bounded integration contracts
canonical-for: [machinery-laboratory-contract]
last-reviewed: 2026-12-02
related-documents: [pixeltanks-equipment.md, pixeltanks-terrain.md, ../operations/machinery-lab.md, ../research/machinery-lab-001/README.md]
---

# Bounded machinery laboratory

**Research / Draft-HOLD.** MACHINERY-LAB-001 supplies reusable machinery to
the PixelTanks integration owner. It began from frozen GENESIS source
`170a962f5f89a31f16fed8eb39b0db1f69643926`, uses Godot 4.7 and the selected
repaired Rapier 0.35.2 backend, and changes no native terrain implementation or
physics scheduler. [PR #831](https://github.com/techrote/cybersand/pull/831)
targets the integration branch. No mainline merge or physical owner acceptance
is implied.

The useful foundation is **bounded actuators, explicit attachments, material
custody and real reaction forces**. Cellular material remains native material.
Coherent machinery remains a bounded rigid assembly. Supports and counterweights
change leverage; their benefit depends on actual footing and preparation.

## Authority and transaction

[machinery_runtime.gd](../../godot/scripts/machinery_lab/machinery_runtime.gd)
derives from the existing PixelTanks runtime. Small construction seams select
laboratory equipment and a matching fresh continuation owner. The default
Workshop still constructs its original equipment and runtime. Components do not
advance the clock.

The inherited main-thread transaction consumes controls, prepares body occupancy,
executes ordered native material commands, admits receipts, audits custody,
samples changed rigid mass, advances the native World, applies its response,
refreshes terrain colliders, and advances the admitted Rapier space once at
1/60 second. A refused or unowned receipt stops before another native tick or
Rapier step. This does not roll back an already executed cellular command: it
leaves an explicit failed transaction which cannot silently resume.

## Mechanical primitives

| Primitive | Representation | Contract |
| --- | --- | --- |
| Excavator | Chassis → boom → stick → bucket, three powered hinges | Existing equipment and native cargo bank |
| Blade | Powered limited hinge and physical implement | Existing native push plus local grade guidance |
| Telescope | One carriage, two longitudinal groove anchors | One moving body, two guide joints |
| Turret baseline | One limited rotary body and pin | Separate 2D top-view azimuth and side-view elevation specimens |
| Stabilisers | Guided feet with reciprocal reactions | Actual footing and load transfer |
| Hook/tool socket | Pin to an independently owned body | Same space/lifetime, proximity and explicit load envelope |
| Winch | Tension-only reciprocal endpoint impulses | Physical surface or explicitly admitted rigid target |
| Ballast | Physical mass on a finite rail | Actual COM movement; jettison retires rail constraints |

Targets are finite rates, angles or extensions. Observations expose actual pose,
target error, bounded effort, saturation, sleep/wake and limit behavior. The new
slider defaults to 18 cells/s, rotary target rate to one radian/s. Quantities use
model mass, cellular distance and seconds; they are not calibrated SI hydraulic
ratings. Applied actuator effort is measured, but full solver constraint reaction
is unavailable. See the [articulation contract](../research/machinery-lab-001/cranes-and-articulated-tools.md)
for exact limits, failure envelopes and reconstruction rules.

The [control interpreter](../../godot/scripts/machinery_lab/controls.gd) provides
one selected actuator and context actions. It separates held input from edges and
clears them on pause, focus loss and replacement. The laboratory does not expose
the inherited gravity-modulation experiments as its Pump or Unweight operation.

## Mechanogenesis ordinary machinery

**Current source / qualification separate, 2 December 2026:** the shared
[equipment derivative](../../godot/scripts/machinery_lab/equipment.gd) now
supports the ordinary Mechanogenesis Workshop without a laboratory-coordinate
dependency. `bind_terrain` initializes an unauthored grade from the actual blade
or tool position inside the admitted World. Explicit profiles remain fixed in
World coordinates as the machine travels; `recenter_grade` deliberately authors
a new local level. Profile span remains bounded to 512 cells. Native reach,
material admission, conservation and the four-proposal limit are unchanged.

`operation_descriptor` supplies current actuator names, context actions, support
availability, native-cargo capability and physical focus position. This is a
value-only UI interface; it never operates the machine. `tool_focus_point` uses
the actual physical bucket/blade pose. `retirement_refusal` and `can_retire`
refuse retirement with native cargo, a hooked independent payload, a live tether
or an unfinished material transaction. The host additionally owns incoming
attachment checks and retirement of the vehicle's released objects.
Retirement reads the authoritative native cargo manifest and refuses an
unavailable or contradictory count; a copied empty bucket alone is insufficient.

Rotary motors retain finite torque and target-rate limits and add a finite
aggregate positive-work budget. Optional equipment parameter
`max_actuator_power` admits `(0, 10,000,000]` model energy units per second. Its
default is four times maximum torque times target speed times actuator count.
This is an authored transient envelope, not a calibrated hydraulic rating.
The controller samples after support reactions and combines torque impulses for
shared bodies before applying them. A common scale bounds the positive linear
work plus the exact quadratic spin-energy term, including acceleration from
rest. Negative work cannot create extra positive-work credit. The single
inherited owner still applies the impulses and advances no clock of its own.
This bound covers rotary actuator work before the solver, not support/winch
work, collision energy or numerical solver corrections. Telemetry distinguishes
the positive-work bound, signed kinetic work, budget, scale, power limitation
and sustained saturated low-speed target error.

The same physical support feet have their own finite work envelope, sampled
before rotary actuation. Optional `max_support_force` admits `(0, 100,000]`,
`max_support_power` admits `(0, 10,000,000]`, and `support_speed` admits `(0, 32]`
in the existing model units. Defaults preserve the initial Genesis force
rating `max(100, 2 × chassis mass × gravity)` and 14-cell/second stroke rate;
default power is four times that force times stroke rate times foot count.
The force rating is fixed when equipment is configured, so adding cargo does
not increase its installed hardware capacity. Both feet's linear and angular
reactions are combined for the shared chassis before their positive kinetic
work is bounded. Force, power, target travel and applied reactions remain
separate observations. The limiter neither freezes the chassis nor supplies
traction to an unloaded foot. The
[matched support witness](../../godot/tests/machinery_lab/mechanogenesis_supports.gd)
executes the complete original loaded-floor and support-removal cases using this
equipment subtype through an explicit construction seam.

The ordinary crane now admits a finite hook payload rating. Optional
`hook_max_mass` lies in `(0, 256]` model mass units and defaults to 48. The actual
nearby independent body's mass is checked before constructing a hook joint; a
subsequent increase beyond the rating releases the joint while preserving that
body and its mass. This admission rating does not certify crane stability or
lifting performance at the limit. Existing overload/insufficient-support
negative evidence remains relevant.

New continuations record and validate the actuator-power and hook ratings
against the reconstructed definition before adoption. Donor continuations
without this additive field use their definition-derived ratings. Authored grade
coordinates retain their existing semantic format. Refused material batches
are now checked before inherited acknowledgement can alter rigid cargo mass.
Recovery-control refusals propagate to the equipment fault, and the machinery
receipt barrier refuses that fault before another native or Rapier clock step.
The [focused mechanism witness](../../godot/tests/machinery_lab/mechanogenesis_equipment.gd)
requires actual Rapier energy/momentum observations, a rated hook refusal and
release, and actual vertical-World grade reconstruction. Its receipts, original
failures and exact source/runtime identities determine qualification; source
implementation alone does not establish a physical or platform pass.

## Excavator bucket capture, payload accounting and dumping

The excavator bucket captures cellular material, carries its native identity and
state, then dumps only the quantity that native placement accepts.
[Excavation supervision](../research/machinery-lab-001/excavation.md) proposes
commands and observes the existing MechanicalTerrain result. There are eight
existing cargo banks, each bounded to 512 cells. Captured cells retain material
ID, both native state fields and stored temperature. Chemistry is paused in
cargo; retained temperature is not a thermal storage simulation.

There is no competing inventory. Copied manifests verify:

`initial carried + collected = currently carried + deposited`

For bucket commands, removed material is recorded as collected; carried material
remains in native cargo until successful deposition. Imported cargo becomes the
fresh observer's explicit initial carried amount.
An unavailable audit never implies zero loss. Duplicate, future or contradictory
receipts are refused. Native occupancy, material eligibility, reach, obstruction
and capacity remain the native owner's responsibility.

Grade guidance reads at most 169 local cells around the measured blade tip and
proposes at most four one-cell pushes within six cells. It cannot grade remote
terrain. Profiles support levels, ramps and trenches. Displaced matter remains
native and can form berms. Loose matter subsequently settles: stable earthworks,
strength, compaction and material-dependent anchor capacity belong to
TERRAMECHANICS-LAB. No frozen-ground shortcut or second soil model is supplied.

## Anchors, recovery and Brace

[Recovery](../research/machinery-lab-001/recovery.md) requires a real surface ray
or an allowlisted dynamic target. An empty allowlist admits no dynamic target.
Weak references, actual space membership and World generations reject stale
attachments. Removed support, destroyed/withdrawn targets and World replacement
release before further force. Same-World equivalent collider replacement retains
the inherited narrow surface tolerance; a new World inherits no live attachment.

Each winch admits at most 32 dynamic targets. A host refresh that exceeds that
capacity or otherwise refuses explicitly releases the tether and withdraws the
previous dynamic allowlist. It cannot retain permission to pull a body after
that body's ownership changes. A full four-vehicle fleet with all released
ballast and loose-object slots occupied can exceed this admission budget; the
prototype reports `target_refresh_refused` and requires a smaller target set.
Admissions are refreshed before each equipment owner advances in the existing
serial fleet order. If an earlier crane claims a load, a later winch cannot
apply a new impulse using the pre-claim list. An impulse legitimately applied
before a later claim is not retroactively undone; the physics owner still steps
the space once after the machinery transaction.

The default endpoint controller caps applied force at 12,000 model units,
positive retraction power at 60,000 and reel speed at 16 cells/s. Consecutive
excess demand breaks the default cable after three steps. Equal/opposite impulses
include both lever arms. Explicit release wins over simultaneous attach/reel.

Direct tension adds zero bodies and joints. A nine-point line uses identical
endpoint physics and approximate visual sag. The segmented reference adds
2–12 bodies and one more joint than links. It is not a rated retracting winch,
and no wrapping advantage has been demonstrated.

The laboratory's Brace recipe is to deploy physical feet with B and release the
joint controls so their bounded motors hold the selected targets. Deployment
and target holding are explicit operations; there is no new combined `brace`
command. The graphical laboratory does not send the inherited vehicle's `brace`
flag, which changes damping and is outside this physical-support experiment.
A matched loaded witness measures real contact and load transfer; removing a
support plate removes the benefit. The Mechanogenesis combined witness now
brakes and deploys the actual supports before cutting its mutable Sand bank,
retains deployment through loaded continuation, and lifts the mouth by more
than ten cells before depositing every captured grain. The original unbraced
operating sequence is retained as a failed lifting case in the
[Gamma combined qualification](../research/pixeltanks-mechanogenesis-001/gamma-combined-qualification.json).
This one operating case does not establish general deformable-footing capacity.

Equipment socket and outrigger spread now derive from actual rectangle or
convex-polygon chassis geometry, including local shape transforms. The selected
beveled raycast hull therefore retains its intended 48-cell excavator width,
21-cell forward boom socket and 64-cell support spread. Previously the generic
equipment helper fell back to a 24-cell hull for a polygon, moving the socket
and feet inward. New continuations capture the mounting half-width and refuse a
contradictory reconstructed frame. The
[mounting qualification](../research/pixeltanks-mechanogenesis-001/gamma-mount-qualification.json)
exercises actual native/Rapier operation and atomic refusal, alongside finite
support/rotary work and cargo-facing machinery controls.

Mechanogenesis support guides now include eight cells of upward stow travel.
The guides are constructed with that travel before their joints attach; the
ordinary actuator then retracts each foot using the same reciprocal force,
speed and positive-work limits used for deployment. Nothing rewrites a foot's
physical pose. This prevents a nominally retracted support from remaining at
track level and dragging during transport. The authored stow range is bounded
to 0–12 cells; legacy Genesis equipment retains its original zero-cell setting.
New snapshots capture the admitted range and refuse contradictory continuation
settings before replacing the live assembly. The
[stow qualification](../research/pixeltanks-mechanogenesis-001/gamma-stow-qualification.json)
checks both actual feet above their mounts, low-power extension and retraction,
reciprocal momentum, loaded support behavior and the combined native cargo
operation. Loaded stability on every Quarry slope is a separate qualification.

The full 4096 × 1024 authored Quarry now has a complete upper-bank work witness:
approach from x220 to x340, deploy supports, excavate 48 existing Sand cells,
raise the mouth by about 66 cells, retract the supports, and carry the load more
than 200 cells to the clear receiving pad at x130. Loaded semantic continuation
preserves every cargo material/state/temperature tuple. Deposition restores the
original 39,943-cell native Sand total. The supported excavator then reels an
independent Scout from about 125 to 85 cells separation, releases the tether,
and retires that empty peer through the ordinary fleet API. The
[Quarry work qualification](../research/pixeltanks-mechanogenesis-001/gamma-quarry-qualification.json)
records the source, finite effort, exact material receipts, stages and operating
recipe. The fixture can write existing-format continuations for actual graphical
inspection through `CYBERSAND_QUARRY_SAVE_PREFIX`.

This completed transport uses the level upper lane. Earlier 12.5% descent-face
return attempts pitched and stalled with 26–60 carried cells, including a
compact boom, slower support retraction and cautious drive. Those failed grade
attempts retained native custody and are preserved in the same receipt. An
initial receiving target at x100 also met the existing depot shed; x130 clears
its physical roof and supports while retaining the greater-than-200-cell haul
requirement. Neither obstacle was erased or bypassed by a body-pose edit.

An optional `equipment.carrier_dry_mass` rates the fixed blade, arm and support
construction masses independently of fitted stock. It is bounded to 0.1–100
model mass units and defaults to the inherited current chassis mass. New
catalogue definitions can author it alongside finite stock; saved definitions
then preserve that choice without changing older unannotated assemblies. The
[dry carrier qualification](../research/pixeltanks-mechanogenesis-001/gamma-dry-carrier-qualification.json)
compares actual otherwise-identical excavators with zero and four units of
fitted rear stock: implement mass remains 4.5 and total assembly mass differs
by exactly four. Actual stock release and reconstruction preserve all 17.5
owned mass units. Contradictory reconstruction ratings and reconfiguration of
an already operating support are rejected before changing the live settings.
This construction contract alone does not qualify a counterweight for a slope.

The descent-face job now also has a complete powered recovery route. The
ordinary excavator captures 58 native Sand cells near x620, lifts them, then
uses three firm-terrain winch attachments to reach x399 across the actual grade
and the upper bank. Every cell survives loaded reconstruction and deposits at
the new location. This operation also performs 1,208 conservative native soil
relocations. The actual cable reaches its 60,000 model-power rating and slows
retraction; no drive rating is increased. A matched four-unit rear-stock case
also completes, but the same stock alone did not qualify unassisted climbing.
See the [Quarry recovery qualification](../research/pixeltanks-mechanogenesis-001/gamma-quarry-recovery-qualification.json)
for source-bound receipts, limits, failures and the complete operator recipe.

For this route, C selects a powered winch on either firm terrain or an admitted
independent body. X selects a passive ground anchor; it does not reel. Keep the
implement in Carry, stow its supports, aim about 160 cells uphill, attach with C,
and hold V with cautious reverse and suspension Brace. Release C, let the key
up, then re-aim farther uphill when the current attachment no longer advances
the machine. The last attachment should reach beyond the bank rather than
directly below it: a short downward line can pull a chassis into loose matter.
At the receiving point, release the cable and deploy the supports before N.

The bucket now shows a restrained cargo fill inside its actual physical pose.
The amount follows acknowledged native custody and the existing bucket capacity;
the dominant material uses the accepted appearance palette. A small payload has
a subpixel visibility floor. This display adds no cells, masses or native queries
during drawing. `tether_mount_point()` exposes the actual current cable origin
so ordinary mouse aiming can use the same attachment point as the physical ray.

## Ordinary blade and independent-object work

The selected Terraformer now has an actual ordinary-Quarry operating witness.
It approaches the original borrow bank with its powered blade raised, lowers
the blade against the material, and authors a local grade through the same L
action exposed by the Workshop. Full keyboard actuator axes and the existing
quarter-demand Precision drive then advance the machine 87.77 cells through
the work area. Native receipts acknowledge 181 blade relocations; 368 blocked
attempts remain visible. All nine original material totals, including 39,943
Sand cells, survive the work and semantic reconstruction. The fixed grade
coordinates persist across a subsequent real scene frame. This is local
conservative earthmoving, not a guarantee of a perfectly level finished road.

The ordinary Atlas on the firm Mechanical Proving Ground lifts an independently
placed mass-2 Cargo crate by 28.48 cells using its actual supports and powered
boom/jib/hook. Maximum hook-anchor error is 0.00104 cells, within the inherited
two-cell bound. N removes the physical joint while preserving the same object
and mass; the object falls under ordinary gravity. A saved lifted object also
retains its semantic identity, pose and motion across reconstruction and a later
scene frame, with the live hook explicitly released. The independent crate
survives subsequent crane retirement. These observations do not qualify the
crane's full numerical hook rating or every mobile support configuration.

The separate authored admission negative sets `equipment.hook_max_mass` to 2
through the existing vehicle-definition contract. The ordinary mass-6 Heavy
crate is refused before a joint is constructed and retains its own body and
mass. The default rating remains 48; no production parameters change for this
qualification. The [complete operator and source receipt](../research/pixeltanks-mechanogenesis-001/gamma-implements-qualification.json)
binds frozen integration `ba30caa8e`, the current native binary and exact script
digests. Its additive [fixture](../../godot/tests/machinery_lab/mechanogenesis_implements.gd)
completes 69 checks and 3,396 actual coupled turns on cloud Linux. Final
integration Windows, graphical controls and physical owner acceptance remain
separate gates. Existing Machinery Lab heavy-load negatives remain unchanged.

## Attachments and unusual manoeuvres

The small socket contract requires sockets within two cells, a live independent
body in the same space/lifetime, and an unclaimed target. Defaults limit attached
mass to four, gravitational moment to 24,000 and COM lever to 128 cells. The
envelope is rechecked during operation; overload releases the pin while retaining
the body. This does not retroactively rate the inherited crane for arbitrary loads.

Pump is an experimental 0.25-second 1.5× effort burst with a one-second retrigger
interval. Its power check samples pre-impulse velocity, so it does not establish
an exact discrete kinetic-energy bound from rest. Unweight moves a physical
counterweight while total mass and gravity remain unchanged. Kick applies a
reciprocal slider impulse, default maximum 18 with a 0.85-second retrigger
interval. Its obstacle-crossing usefulness remains unqualified. Drop Weight
retires the rail constraints and preserves the body, mass and velocity; a dropped
weight can still rest on its carrier.

## Reconstruction, retirement and measurement

Snapshots contain semantic settings, finite public poses/velocities, targets,
native cargo and explicit released state. They contain no RIDs or opaque solver
caches. A private continuation candidate validates native/vehicle/equipment
consistency before adoption. External hooks/tethers release and held controls
clear. A bare graphical fixture reconstructs the moving chassis before its tool.

Constraints retire before bodies and the bridge before its space. Qualification
checks repeated creation, operation, malformed-state refusal, fresh-owner adoption
and retired body/World identities. No complete native allocator leak proof is
inferred from object-identity checks alone.

The ordinary fleet now offers individual empty-machine retirement through
`vehicle_retirement_refusal` / `retire_vehicle`. Native custody, queued material
work, incoming and outgoing attachments, and released owned ballast must all be
resolved first. Slots 1–4 are reused with increasing generations shared by native
soil submissions and material request admission. Retired-generation requests are
rejected before allocation of a global native command identity, including after
semantic reconstruction. The
[fleet qualification](../research/pixeltanks-mechanogenesis-001/gamma-fleet-qualification.json)
uses actual repeated cargo capture, powered deposition and a physically loaded
winch; it does not infer Windows owner acceptance from hosted Linux execution.

Telemetry retains at most 4,096 samples and reports nearest-rank p50/p95/p99,
body/joint populations, capped reported contacts and sleep/wake transitions. The
tool fixture keeps a separate 3,600-sample control-plus-bridge window. Rapier
space-step, whole-bridge, component-control and coupled-native timings have
different scopes and must not be conflated. Shared-host timing is not target
hardware acceptance.

Use the [laboratory guide](../operations/machinery-lab.md) for scenes and controls
and the [decision packet](../research/machinery-lab-001/README.md) for dispositions.
Pixelboats, PixelFlyers and other coherent-body hosts may reuse the natural
actuator, attachment, anchor, winch and ballast interfaces through their existing
world owner. They must supply admission, ground semantics and qualification; no
universal plugin framework or alternate track/terrain architecture is added.
