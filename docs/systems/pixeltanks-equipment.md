---
title: PixelTanks equipment and recovery contract
status: Current
document-kind: reference
scope: PIXELTANKS-GENESIS-001 equipment candidate; source implementation and explicit qualification limits
canonical-for: [pixeltanks-equipment]
last-reviewed: 2026-11-30
related-documents: [physical-actor-rigs.md]
---

# PixelTanks equipment and recovery

This candidate implements a main-thread equipment owner in
[the runtime module](../../godot/scripts/pixeltanks/pixeltanks_equipment.gd).
The shared Rapier bridge remains the sole physics step owner. Native cells
remain authoritative. The PixelTanks Workshop submits copied equipment requests
between native steps; equipment never obtains mutable World storage.

**Implementation is experimental and remains Draft/HOLD.** The source below is
not a claim of measured stability, Windows qualification, or owner acceptance.
The actual equipment apparatus is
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
orientation lock is part of deployment.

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
velocities. The proportional and damping response uses a reduced rotational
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
the hook clears its joint. The prototype does not yet provide a flexible
multi-link crane cable or an opposed-jaw contact grapple.

## Persistence and lifecycle

Equipment exports its kind, body poses and velocities, actuator targets,
outrigger targets/deployment and native bucket identity/count/model mass. Restore validates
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

The gravity-loaded apparatus and surface-ray correction require retained
results from their own later source revision before they can be called
qualified. The actual-native custody apparatus separately isolates cell
collection, powered transport and release while the cellular clock is paused.
The Workshop gate exercises the combined evolving cellular/Rapier runtime.
