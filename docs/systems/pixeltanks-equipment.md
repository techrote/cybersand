---
title: PixelTanks equipment and recovery contract
status: Current
document-kind: reference
scope: PIXELTANKS-GENESIS-001 equipment candidate; source implementation and explicit qualification limits
canonical-for: [pixeltanks-equipment]
last-reviewed: 2026-12-01
related-documents: [physical-actor-rigs.md]
---

# PixelTanks equipment and recovery

The additive [MACHINERY-LAB-001 contract](machinery-lab.md) consumes this equipment owner through narrow factory/material-audit seams. Its [measured decisions](../research/machinery-lab-001/README.md) retain overloaded cranes, unsuccessful recovery and ballast preparation limits. Final integration remains with PixelTanks.

This candidate implements a main-thread equipment owner in
[the runtime module](../../godot/scripts/pixeltanks/pixeltanks_equipment.gd).
The shared Rapier bridge remains the sole physics step owner. Native cells
remain authoritative. The PixelTanks Workshop submits copied equipment requests
between native steps; equipment never obtains mutable World storage.

**Implementation remains Draft/HOLD.** Qualification is stated separately for
each retained witness below; owner physical Windows acceptance remains pending.
The focused actual equipment apparatus is
[equipment mechanics](../../godot/tests/pixeltanks/equipment_mechanics.gd).
Its retained run result, source identity and platform must accompany any later
qualification claim.

## Mechanical composition

| Equipment kind | Owned bodies | Owned constraints | Distinguishing operation |
| --- | ---: | ---: | --- |
| none | 0 | 0 | Ground tether and recovery winch |
| blade | 1 | 1 pin | Powered blade angle and bounded native granular pushing |
| excavator | 3 | 3 pins | Powered boom, stick and bucket; native cargo collection/release |
| crane | 3 | 3 pins | Powered boom, jib and hook; optional real payload attachment |
| Optional outriggers | +2 | +4 grooves | Two guided support feet with powered extension |

The blade body represents a blade and massless support linkage as one rigid
assembly. The visible mounting line is geometry shared by that rigid assembly,
not a separate decorative actuator. All powered rotary equipment uses real
PinJoint2D constraints. Equal and opposite bounded torque impulses act on the
connected bodies; no operating transform assignments occur. Angular limits are
expressed as absolute body-angle differences, following the selected backend's
existing physical-actor convention.

Outriggers use two parallel GrooveJoint2D constraints for each foot. An axial
spring-damper actuator applies opposite impulses to the foot and the chassis
mount. Its stiffness is bounded by the step duration and reduced mass. The feet
remain collidable, carry mass, and can redistribute load. No chassis freeze or
orientation lock is part of deployment. The current actuator budget is
max(100, 2 × current chassis mass × configured gravity), so ballast also changes
this normalized support budget. It is a controller approximation, not a rated
hydraulic-cylinder capacity; independently authored hardware force limits remain
an explicit calibration extension.

The host includes all equipment bodies in the shared bridge before starting
the session. Equipment reports sizes and native proxy rectangles in that same
order. The vehicle controller owns assembly-wide effective gravity. It should
include attached_payload_bodies() when treating a hooked independent payload as
part of the selected assembly. Equipment never repeats Pump/Unweight itself. Collision and query exclusions are
replaced from the current connected assembly. Releasing a payload removes its
old equipment collision exceptions and makes it available to the hook again.

## Actuation and observation

The input field equipment_axis is a three-component vector with values from
minus one to plus one. Its components move the blade/boom, stick/jib, and
bucket/hook targets, respectively. Targets remain bounded by the authored joint
limits. Releasing the controls holds the current target through finite torque;
it does not create an infinitely rigid hydraulic lock.

The controller uses the bodies' authoritative server angles and angular
velocities. It samples every rotary command before applying any rotary impulse,
and samples both leg commands before applying either support reaction. This
prevents one controller from damping a velocity change introduced by another
controller in the same semantic step. The proportional and damping response uses a reduced rotational
inertia approximation about the attachment points and a configured torque cap.
The default controller adds the computed gravitational moment of the downstream
links and any hooked payload before applying that same finite torque cap. It
uses current actual body mass and gravity scale, so native cargo, Pump and
Unweight change the required actuator effort. Gravity compensation can be
disabled for a direct feedback-only comparison. It applies internal equal and
opposite torques; it does not cancel external gravity on the assembly.
Reported applied_torque is the actual actuator impulse divided by the step
duration. It is **not** the backend's full joint reaction load. Solver reaction
load is unavailable through this contract.

All lengths use cellular coordinates. Force and torque use the simulation's
model mass and seconds, with no conversion claim to SI mass, newtons or pascals.
The observation includes real body/joint counts, target error, actuator effort,
outrigger extension, cable length/tension, and native cargo receipt data.

## Native terrain tools and material ownership

A blade emits a push request around its actual lower surface while the tool or
drive input is active. The current bounded footprint is radius six cells with
at most 24 moved cells per request. An excavator emits collect or release
requests at the bucket mouth with radius four and at most 16 cells per request.
Requests are paced at 0.12 seconds, and the equipment queue holds at most four.

This is an explicit finite-footprint coupling approximation. The native
mechanical terrain command moves eligible granular cells conservatively; it
does not derive a contact-force-based granular cutting law. Hard blocks and
liquids remain outside cargo admission. Terrain material transfer and full cell
state preservation belong to the native command and its separate tests.

Native buckets own captured cells. Equipment retains a bucket ID and a copied
count receipt, never a second authoritative cell inventory. Receipts carry
the preserved equipment_request_id when the host assigns a separate global
native request_id. Duplicate or future equipment receipts are refused. Persistence must
reconstruct the matching native cargo before accepting equipment body state.

Collected cargo adds actual bucket mass and geometric inertia using the native
receipt's carried_mass, derived from the material density model (Sand is 0.025
mass per cell). This is simulation mass, not a physical density measurement. Collection applies an inelastic loading approximation to
preserve the preceding bucket momentum. Release keeps retained-part velocity
unchanged. Native powder has no equivalent continuous momentum carrier, so full
continuum momentum conservation across collection/release is not claimed.
Material-count and stored-state conservation are separate exact requirements.

## Recovery and lifting

Ground anchors and winches use a bounded tension-only spring-damper tether.
Deployment raycasts against actual collider support within 192 cells; the
selected assembly is excluded. A ground anchor accepts static support.
A winch may also attach to an independently registered rigid body, applying
equal/opposite impulses at the moving attachment point. Cable retraction changes
the target length at 16 cells per second, with an eight-cell minimum.

The cable has slack, an applied-force cap and a three-step overload break
threshold. Static attachment support is checked at every mechanical step with a bounded
three-cell ray crossing the original surface. The retained surface must remain
within 0.75 cell of the original attachment and belong to a static body. An
identical replacement collider may retain the anchor; removing the supporting
surface releases it. Dynamic targets are weakly held and
their destruction releases the attachment. The vehicle remains mechanically
active while attached.

The crane's lifting hook raycasts at most 14 cells below the actual hook. A
successful attachment creates a PinJoint2D to an independent rigid body.
Operating the powered arm then lifts through that real constraint. Releasing
the hook clears its joint. The host can restrict hooking with set_grapple_targets(), a replacement list of
independently owned bodies. An empty list admits none; bare apparatus defaults
to unrestricted independent targets. Withdrawing admission releases an existing
hook. Winching remains available to other complete vehicle assemblies. The host
must exclude loads already claimed by another crane to preserve single assembly
ownership. A payload leaving the scene releases its hook without transferring
body ownership to equipment.

The prototype does not yet provide a flexible multi-link crane cable or an
opposed-jaw contact grapple.

## Persistence and lifecycle

Equipment exports its kind, body poses and velocities, actuator targets,
outrigger targets/deployment, mounting geometry and native bucket identity/count/model mass. A saved foot assembly with different mounting geometry is refused before mutation; older development saves that omit this geometry must be recreated. Restore validates
every field before mutating any body. JSON numeric values must be finite,
bounded, and integral where counts are expected. Native cargo restoration is
a host responsibility.

Ground tethers, winches and external lifting attachments deliberately release
on reopen. The save explicitly reports that policy. Held inputs and queued
material requests are cleared. These external constraints are not silently
reconstructed against potentially changed terrain or object identities.

Shutdown clears every owned constraint before retiring bodies. External payloads
remain owned by their existing actor/world owner. No external body is freed by
the equipment. Repeated creation/destruction must be included in integrated
lifecycle qualification.

## Qualification and remaining work

The focused actual-Rapier apparatus exercises all four equipment kinds,
bounded torque, pin-anchor error, target motion, JSON persistence/refusal,
request bounds and receipt mass admission, real hook lifting, cable retraction,
support destruction, and owned-body/joint retirement. The excavator stress arm
executes 3,000 semantic steps. The separate
[loaded actuator apparatus](../../godot/tests/pixeltanks/equipment_loaded.gd)
compares the same real mechanisms with gravity compensation enabled and
disabled. Its reaction frame is fixed, while links and the crane payload remain
moving bodies under normal, doubled and reduced effective loading.

The equipment apparatus's synthetic receipt rows only test the receipt/mass
interface. They cannot establish native material conservation. Integrated
excavation must separately collect actual cells, move the articulated bucket,
release those cells, and compare material/state totals before and after.
Windows package execution and physical usability remain separate gates.

Further work includes force-aware cutting, continuous momentum transfer where the native material representation supports
it, flexible lifting cables, opposed-jaw grapples, and persisted external
attachments with stable object/terrain identities.

## Recorded development evidence

At [source 6a31959](https://github.com/techrote/cybersand/commit/6a31959a36bd1ca06c203bd30eac463cc70a929a),
[development run 46527883219](https://github.com/techrote/cybersand/actions/runs/46527883219)
executed Godot 4.7 and the selected Rapier backend. The focused equipment
apparatus completed 87 checks with four failures: the winch detached immediately
because the point-containment query failed to recognize retained support.
The bounded trace showed terrain_support_removed at the first update, before
any tension was applied. This evidence motivated the local surface-ray repair;
the original failures remain part of the qualification history.

The same run completed the 3,000-step excavator stability arm with finite
states and maximum pin-anchor separation of approximately 0.000139 cell.
Powered joint targets, bounded torque, JSON state/refusal, bounded receipt
admission, independent hook attachment/lifting and owned lifecycle checks
passed. These results concern the focused apparatus with gravity disabled;
they do not establish load holding, evolving native excavation, Windows
usability or whole-product performance.

The gravity-loaded apparatus and surface-ray correction are qualified only by
the later source revisions recorded below. The actual-native custody apparatus separately isolates cell
collection, powered transport and release while the cellular clock is paused.
The Workshop gate exercises the combined evolving cellular/Rapier runtime.

### Loaded actuation and recovery

At [source 69e7c81](https://github.com/techrote/cybersand/commit/69e7c81d131a02ad604477633f9c4ab7e8dc55c8),
[development run 46531720554](https://github.com/techrote/cybersand/actions/runs/46531720554)
passed the loaded-actuator and recovery witnesses. Six loaded cases used the
same mechanisms with compensation off/on, 900 physical steps each, and normal,
doubled and reduced effective loading. In the compensated excavator case,
normal-load maximum-joint error averaged approximately 0.0126 radians, and
doubled-load error averaged 0.0444 radians. The compensated crane averaged
0.0180 and 0.0294 radians respectively and raised its independent load by
11.68 cells. These measurements use a fixed laboratory reaction frame.

The repair was causal: source 33b6d0c had six loaded-target failures because
sequential torque application contaminated later joints' damping samples.
The two-phase controller retained the same qualification thresholds. The
loaded tests do not establish vehicle stability or unlimited payload capacity.

The recovery witness passed 40 checks. A moving-target winch reduced its rest
length from 68.8 to 36.8 cells, moved both bodies, and measured zero total linear
momentum residual in the isolated zero-gravity/zero-damping fixture. Ground
anchor slack applied zero force. A deliberately weak cable capped applied force
at 1,000 model units and broke on the third consecutive overloaded step.
The same run's newly introduced six-mass crane/outrigger fixture toppled in
both configurations; states stayed finite. That fixture began loading while
airborne and before support deployment. Prepared-support operation requires
separate qualification, and this original failure remains retained.

### Native material evidence

The source-matched
[full run 46527883324](https://github.com/techrote/cybersand/actions/runs/46527883324)
at source 6a31959 passed the actual-native equipment custody witness: 53 checks.
Its excavator collected all 29 authored Sand cells into native custody, moved
the actual articulated bucket, and returned all 29 cells to native terrain
with zero cargo remaining. The native cellular clock was paused for this
isolation witness while Rapier executed 350 steps. The blade separately
changed native storage through conservative pushes.

The evolving Workshop sequence in that run collected 63 cells and reopened
the loaded physical continuation. It released five cells and retained 58
because later destinations were blocked, while total native terrain plus
cargo remained conserved. This is partial integrated unloading, not a claim
that all 63 were deposited. The dedicated
[full-unload witness](../../godot/tests/pixeltanks/equipment_runtime_excavation.gd)
uses bounded actuator targets to raise the mouth into clear air before
requiring every cargo cell and its added mass to be retired with native
simulation running.

### Evolving native excavation

At [source d490698](https://github.com/techrote/cybersand/commit/d49069896560f245ce54fa89461550f4afffbe5d),
[source-built Linux job 142252420673](https://github.com/techrote/cybersand/actions/runs/46533249856/job/142252420673)
passed all 14 checks in the dedicated evolving-native excavation witness.
It collected 11 actual Sand cells (0.275 native model mass), saved and reopened
the loaded vehicle, then raised the bucket mouth from y335.00 to y323.81 through
powered joints. After five further native/physical ticks, all 11 cells were
released and both native cargo and copied bucket mass were zero. The total
Sand inventory remained exactly 1,255 cells. This is a complete unload of that
witness's admitted load; it does not retroactively convert the earlier 63-cell
partial unload into a complete result.

### Outrigger support envelope

Source e33c844 retained a physically meaningful loaded stability failure. With
the initial full-reach crane pose, a six-mass load progressively unloaded the
rear foot while the front leg carried approximately 3,400 model-force units.
The platform tilted from 0.03 to 1.21 radians. The original guide mounting
centres were only 26 cells ahead/behind the ATLAS chassis centre. This is a
support-envelope failure, with finite states and retained lifting attachment,
rather than a numerical joint explosion.

The revised model exposes bounded `outrigger_mount_outset` (-2 to 20 cells)
and defaults to eight cells beyond the chassis half-width. ATLAS guide centres
therefore lie at ±36 cells. The same finite spring/damper, force limits, actual
feet and GrooveJoint2D rails apply. A rigid mounting beam is drawn from each
hull edge to the guide; its mass is lumped into the existing chassis/foot
bodies, and only the actual foot is a terrain collider. The mount does not
freeze the chassis or enforce a world orientation.

The coupled witness now commands an elevated, folded loading pose through the
powered joints before authoring an identical six-mass load for both deployed
and retracted cases. It explicitly refuses loading below the floor and records
mass-weighted actual body centres of mass, projected foot-sole bounds and foot
contacts. The projected geometric span is labelled separately from a solver
support polygon. The original tilt/force/load thresholds remain unchanged.
At [source 797d72b](https://github.com/techrote/cybersand/commit/797d72b4341bec2b1a8e122191d004664a9aba5e),
[development job 142265941659](https://github.com/techrote/cybersand/actions/runs/46537128088/job/142265941659)
passed all 26 coupled outrigger checks, alongside 109 focused equipment,
50 loaded-actuator and 51 recovery checks. With the same six-mass independent
load, deployed supports reduced mean absolute chassis tilt from 0.36813 to
0.03452 radians (approximately 21.09 to 1.98 degrees). Mean positive axial
support force increased from 1,344 to 3,314 model units, while estimated wheel
support decreased from 2,201 to 202. The deployed feet both retained actual
contacts, and the final mass-weighted COM had a 19.02-cell margin inside the
projected sole span. Both lifting attachments survived, with maximum sampled
hook-anchor separation below 0.000062 cell.

These are coupled production-mechanism results on a static floor with an
actuator-positioned loading pose. They establish useful load transfer and
stability assistance, not unlimited payload capacity, every terrain condition,
or native-world Crane Load completion. The latter has its own evolving-runtime
gate. Structured source/run-bound records are retained in
[equipment development evidence](../research/pixeltanks-genesis-001/equipment-development-evidence.json).

### Actual selectable machinery workloads

The source-matched Linux run at source 797d72b executed all sixteen selectable
Lab schedules for 16,080 synchronized native/Rapier ticks. The Excavation
schedule collected and released 96 native cells; the Bulldozing schedule
conservatively relocated 676 cells. The compound schedule remained finite
while collecting 340 cells, releasing 87, cycling Pump/Unweight, changing
ballast and trim, operating joints/supports and releasing a payload.

The dedicated actual Crane Load gate passed all 13 checks over 1,080 native
ticks. It used the real authored six-mass heavy crate, unfrozen ATLAS platform,
powered joints, deployed supports and ordinary input schedule. The crate rose
16.17 cells; mean holding-phase chassis tilt was 0.04305 radians (2.47 degrees),
and maximum hook-anchor separation was 0.02744 cell. The release retired its
lifting joint, left the independently owned object in the World and preserved
body count and native/physical clock agreement. Headless wall time was 2.087
seconds; this is a simulation witness, not owner-hardware rendering FPS.

That run's broad preset gate had one failure: Anchored Full Torque stayed
attached for 780 ticks but carried zero tension. Its recipe drove toward the
right-hand anchor, so the tension-only cable correctly became slack. The
catalogue correction commands reverse drive away from the same raised anchor;
Kick/Pump timing and the actual-load assertion are unchanged. At [source 3cc2881](https://github.com/techrote/cybersand/commit/3cc2881d744ca4e4e1ad0e4d6bda86c66b0e9403),
[source-built Linux job 142276860632](https://github.com/techrote/cybersand/actions/runs/46539914702/job/142276860632)
passed all 81 Lab effect checks over the same 16,080 native/Rapier ticks. The
corrected anchor stayed attached for 780 ticks and carried peak tension
1,016.64 model units while resisting full reverse drive, Kick and Pump. The
crane and complete native unload gates also remained green.

The dedicated loaded save/reopen/full-unload gate also passed at this source,
this time collecting 15 cells, retaining all 15 across reopen, raising the
mouth approximately 12.08 cells and emptying cargo within five further native
ticks. Its total Sand inventory remained exactly 1,250 cells. Geometry changes
can alter the number of cells captured; conservation and complete release are
asserted for each run's actual admitted inventory.

### Loss of ground support and external-body contracts

At [source 0e89f02](https://github.com/techrote/cybersand/commit/0e89f025edeaa8a2c9dabc8637460a446a6c381b),
[development job 142279314280](https://github.com/techrote/cybersand/actions/runs/46540997653/job/142279314280)
passed 116 focused equipment checks, 50 loaded-actuator checks, 62 recovery
checks and 47 coupled outrigger checks.

The support-loss arm first verified that the loaded front foot contacted the
specific removable ground plate while the rear foot used independent ground.
Removing that actual collider caused 269 ticks without front-foot contact and
a peak chassis tilt of 1.045 radians. The machine remained finite and retained
its lifting constraint, with maximum hook-anchor separation 0.18413 cell.
This is a qualified physical failure of support, not an automatic self-righting
claim. The earlier source4 fixture initially failed to remove all support
because it changed an already inserted static body's scene pose without
synchronizing its server pose; the corrected fixture authors static geometry
before insertion and verifies its admitted pose and actual contact identity.

Recovery now reads automatic COM from the selected physics backend as well
as supporting custom COM. A real offset-collider target measured local COM
(0,6), spun at 1.5 radians/second, and produced 95.9999999999997 units of reel
tension against the independent physical expectation of 96. This excludes
false axial damping caused by treating an offset body's origin as its COM.

Live-hook JSON reopen is also exercised: the external attachment deliberately
releases, its pin is retired, the independent payload survives, and the same
physical payload can be attached again. A blade, crane or equipment-free
assembly cannot restore nonzero native bucket cargo; this prevents inventory
from being represented without a physical excavation carrier.

### Final ownership and paused-continuation review

A final integration review found that a topology rebuild during a live crane
attachment could retain the load in equipment query exclusions and collision
exceptions after release. The runtime now refreshes replacement assembly
membership before and after equipment input, immediately after attached-payload
registration. A released load regains physical contact and hook eligibility.
The native crane regression authors a distant object while the real crane
holds its load, then checks release and actual reacquisition at the unchanged
physical pose. It does not repair the host's exclusions itself.

A separate paused-reopen observation defect reported zero support extension
from a fresh controller cache despite restored deployed foot poses. Extension
telemetry now derives from authoritative chassis and foot server poses. The
fresh-instance continuation witnesses observe deployed excavator and crane
feet before any subsequent physics step.

The live-body destruction witness frees an independently owned payload while
actually hooked, checks retirement of the lifting pin and assembly membership,
then executes 60 further actual physics steps after its owner readmits the
surviving body roster. The survivors remain finite, and the crane retains its
original three arm pins. External ownership remains with the object owner.

At [source 547930a](https://github.com/techrote/cybersand/commit/547930a08182243fb66dfdd9daf76551ec786a68),
[source-built Linux job 142310580098](https://github.com/techrote/cybersand/actions/runs/46549185983/job/142310580098)
passed every equipment, Lab-effect and sustained machinery gate below.

| Gate | Passed checks | Exercised scope |
| --- | ---: | --- |
| Equipment mechanics | 126 | Actual pins, actuation, finite sustained motion and fresh paused foot restoration |
| Native equipment | 53 | Conservative native powder custody and release |
| Loaded actuation | 50 | Feedback/feedforward comparison, normal/Pump/Unweight loading |
| Recovery | 71 | Tether slack, moving targets, overload, AUTO COM, released membership and live payload destruction |
| Outriggers | 47 | Free loaded platform, support-force transfer and actual ground-support destruction |
| Complete excavation | 14 | Loaded native save/reopen, powered lift and complete release |
| Crane integration | 19 | Actual lifting, topology rebuild during attachment, release and physical reacquisition |
| Shared Lab effects | 81 | Sixteen ordinary runtime experiment schedules |
| Sustained fleet | 400 | 18,240 native/Rapier ticks, conservative material activity, midpoint continuation and lifecycle |

The extended crane gate retained its 16.17-cell lift, 0.04305-radian mean
holding-phase tilt and 0.02744-cell maximum hook-anchor separation. Its final
eight-body population comprises the original seven bodies plus exactly one
deliberately authored topology-test crate. The same released load was actually
reacquired after the topology refresh; body and joint ownership remained exact.

The first longrun fixture at [source 438711b](https://github.com/techrote/cybersand/commit/438711b69b45aa8b4804aa516784145c00028301)
completed 18,240 finite ticks in [job 142293298008](https://github.com/techrote/cybersand/actions/runs/46545005500/job/142293298008) but
failed its two material-effect assertions. Loose seed grains fell below the
bucket's finite cutting footprint before collection began, and an unselected
bulldozer moved away from its initial small seed before its driving phase.
The repaired fixture authors real concrete shelves and retained Sand banks
before the fixed conservation ledger, places the bulldozer in the existing
material bed and selects it first. No material is added after that baseline.
The original effect assertions remain in place.

The repaired sustained run collected 196 cells, released 196 cells and performed
5,187 conservative material relocations. Every complete-World-plus-bank ledger
remained exact. The fleet retained fifteen original physical parts and exactly
one deliberately released payload; the midpoint continuation retired all
sixteen previous bodies and reconstructed one matching fleet. Native state
bytes and native cargo tuples remained exact across reopen.

This hosted Linux run recorded 18,000 controlled step timings: median 3.358 ms,
p95 3.712 ms and p99 3.938 ms, with 294.48 semantic steps per measured step
second. Total test wall time was 65.17 seconds. Rendering was excluded.
Godot-tracked static allocations rose by 3,170,920 bytes across the run,
including bounded runtime histories and retained test checkpoints; complete
process RSS and GPU allocation are separate measurement scopes.

The overall source7 campaign remained blocked by two separate worker-budget
continuation assertions. These successful subsystem gates establish the
mechanical result at the cited source; evaluator sealing and owner physical
Windows acceptance have their own gates.

## Consolidated cross-platform qualification

The [Linux and Windows equipment qualification](../research/pixeltanks-genesis-001/equipment-qualification.md) records exact-source apparatus results, complete native excavation, loaded crane lifecycle, active fleet endurance and remaining boundaries. The portable evaluator has a separate launch/extraction gate; hosted apparatus success does not establish owner physical acceptance.
