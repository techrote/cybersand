---
title: Structural mechanical observation procedure
status: Current
document-kind: reference
scope: Draft/HOLD owner observations of retained structural traces and subsequent live application evaluation
canonical-for: [rr002-structural-owner-observation]
last-reviewed: 2026-11-30
related-documents: [README.md, physics-protocol.md, extended-protocol.md, requirements-and-opportunities.md]
---

# Structural mechanical observation

The portable structural package includes a local trace viewer. It replays recorded
mechanical states, displays the exact collision rectangles used at each recorded
tick, and exports an observation with the trace hash and fixture identity. It
does not interpolate additional mechanical states or claim to reproduce input
latency, rendering load or the whole application. The experiment remains the
source of the measurements; the replay makes their mechanical consequences
inspectable. [Viewer source](../../../../tools/rapier_renaissance_002/structural/trace_viewer.js),
[owner launch instructions](../../../../tools/rapier_renaissance_002/structural/OWNER-README.txt).

JavaScript syntax checking passes. Browser layout and actual interaction remain
unverified in this environment: its Chromium wrapper points to an absent
executable, and the failed launch is retained with the owner-package evidence.
The raw traces and numerical reductions are independently available. The replay
procedure below is an owner research procedure, not a claim that interactive
evaluation has already occurred here.

## A compact evaluation session

Open the exported `trace_viewer.html` and load two individual trace files from
the same family, motion, initial union, edit schedule and repetition. Begin with
the unchanged-publication and original replacement controls. The former performs
different work and establishes the preexisting motion and support; it is not a
performance competitor. Then compare original replacement with one experimental
arm. Use the common axes and normal replay speed before inspecting individual
ticks. Record the immediate impression before reading the numeric diagnostics.

The viewer can hide variant labels as a presentation aid. This does not make an
evaluation blinded: different trajectories and geometry counts may identify a
case, and the investigator may already know its expected outcome. Preserve the
trace hashes, observer notes and visible tick in the exported observation JSON.
Repeat on another process trial before treating an impression as representative.

| Mechanical question | Inspect in the replay | Pair with the recorded witness |
|---|---|---|
| Does a resting structure retain convincing support after an edit? | Immediate descent, sinking, visible rocking, loss of the original support plane. | Penetration relative to the fixed floor, vertical pose, angular motion, reported contact features and sleeping state. |
| Does a suspended component remain connected? | The fixed anchor cross, actual material endpoint and subsequent arc or fall. | World anchor error over time. Logical joint type and a valid body RID alone cannot establish an intact constraint. |
| Does repeated erosion create cumulative disturbance? | Compare the original and final support, edit-to-edit angular response and final settling tail. | Per-edit mass/COM/inertia, retained/new handles, actual shape readback, post-step own-body queries and final load-body samples. |
| Does a cover alter apparent friction or weight? | Common horizontal launch, deceleration, stopping distance and induced rotation. | COM velocity and travel, angular velocity, contact impulses and kinetic energy under the same mass and launch. |
| Is a capacity-limited fragment behaving unexpectedly? | Disconnected pieces translating or rotating as one object. | Native island count, ownership count, charged local area and refusal reason before attributing the rigid association to solver behavior. |

The replay contains continuous samples of the subject body, but only event and
final samples for optional load bodies. It does not animate an invented trajectory
for those neighbors. Their complete interactive motion needs a future live scene
or an explicitly extended recorder.

## Interpret the measurements in their physical context

Floor penetration is defined here as the maximum transformed rectangle-corner
height below the fixture's horizontal support plane. It is useful for this floor,
but it is not a general contact-depth measurement for arbitrary terrain or two
rotated compounds. Reported contacts are capped at 32; a saturated count is a lower
bound on relevant contact observations, not proof that only 32 contacts exist.
Contact indices refer to the actual server shape order and may change after an
exact-delta publication. [Recorder](../../../../tools/rapier_renaissance_002/structural/physics_probe.gd).

Angular drift is evaluated against the fixture's symmetries and forces. Removing
one corner changes mass and COM and can legitimately create a small moment about
a pin or a contact. A nonzero angle is therefore not automatically a defect.
Similarly, authored material removal changes the system's momentum and energy.
The useful oracle is continuity of the surviving material's velocity field plus
an explicit removed-matter ledger. Pure separation without material removal has
a different conservation expectation. [Native mechanical oracle](native-protocol.md).

A settling duration requires a declared observation criterion. This research
does not turn an arbitrary speed cutoff into an owner acceptance threshold.
The raw trajectory and sleeping transitions remain available so the owner can
state when motion is perceptually objectionable, and a subsequent study can
register an appropriate numerical rule. Three process repetitions describe
repeatability on the hosted machine; they do not establish a universal jitter
distribution or reliability bound.

## Apparent weight needs a force-controlled comparison

The retained sliding experiment assigns the same velocity to every equivalent
cover while holding mass and inertia fixed. It evaluates contact response and
friction; it does not measure a changed mass model. Under simple gravity and
Coulomb friction, both free-fall acceleration and sliding deceleration can be
independent of mass. A heavier-looking object in those tasks may instead reflect
size, damping, sound or presentation.

A subsequent live mass evaluation should apply the same recorded impulse at
the COM and compare the immediate velocity change with `delta_v = J/m`. An
off-centre impulse adds `delta_omega = cross(r,J)/I`. Preserve the same support,
force point, sample age and interaction command. Record command-to-step latency
as well as the integrated response: a delayed correct impulse can feel weak or
unresponsive. These are proposed owner procedures, not measurements produced by
the passive trace viewer.

Material density and Cargo distribution also need explicit ownership. ObjectShard
supplies native mass/COM/inertia; an authored boat feel preset can scale mass and
inertia separately. A common mass label does not establish equal angular response.
Choose the intended material and authoring model before attributing every handling
difference to solver tuning. [Representation](README.md#representation-and-authority),
[independent vehicle review](cross-review-hydromechanics.md#vehicle-loading-review-and-the-distinct-com-contracts).

## Follow with live Workbench observations

After a numerical candidate preserves the isolated contracts, inspect it in the
ordinary application's public pause, step and resume flow. Use an authored
structure, remove the same supported corner, step once, and compare the visible
pose with authoritative physics telemetry. Resume and examine whether the
interaction remains predictable under cellular activity and changing terrain.
The live procedure must retain the application's actual transaction ordering and
native material ownership; these standalone traces do not qualify that path.

For articulated assemblies, include a component with two constraints, external
collision exceptions and attached authored metadata. For future ships or machines,
include a submerged edited component and inspect both mechanical constraint
continuity and force-integration geometry. Exact collider equivalence by itself
does not guarantee identical hydromechanical quadrature. [Cross-review](cross-review-hydromechanics.md).

An owner observation is evidence about the observed fixture and presentation.
Record disagreement between the instrument and the impression instead of
discarding either: a visually quiet body may have biased equilibrium, while a
measurable subpixel fluctuation may be acceptable at the intended scale. The next
experiment should distinguish the competing interpretations.
