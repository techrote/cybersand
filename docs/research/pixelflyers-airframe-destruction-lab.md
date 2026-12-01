---
title: PixelFlyers airframe destruction laboratory
status: Current
document-kind: research
scope: AIRFRAME-DESTRUCTION-LAB-001 research donor, value interfaces, comparative evaluator and source-specific cloud qualification; no production or physical-owner acceptance
canonical-for: [airframe-destruction-lab-handoff, airframe-damage-to-aero-contract, airframe-crash-transition]
last-reviewed: 2026-12-01
related-documents: [../systems/cellular-airframe-structure.md, ../architecture/data-ownership-and-lifetimes.md, ../reference/status-and-roadmap.md]
---

# PixelFlyers airframe destruction laboratory

**Research / Draft-HOLD.** [Draft PR #833](https://github.com/techrote/cybersand/pull/833)
provides native cellular aircraft whose damage changes regional aerodynamic
state before bounded coherent breakup. Integration remains
[PIXELFLYERS-AEROGENESIS-001 / #820](https://github.com/techrote/cybersand/pull/820)
or its explicit successor; physics architecture remains
[RAPIER-RENAISSANCE-SYNTHESIS-001 / #825](https://github.com/techrote/cybersand/pull/825)
or its accepted successor.

Cloud evidence is distinct from owner-operated physical Windows flight/destruction
acceptance, which is unavailable. This branch changes no production default,
selected runtime, general ObjectShard policy, atmosphere or material law.

## Representation and authority

The [structural contract](../systems/cellular-airframe-structure.md) owns the
native roster, material/support graphs, local loads, mass properties and actual
World-return semantics. The model contains no Godot objects or physics handles.
Godot receives copied values; its main-thread host owns the coherent Rapier
bodies. An intact aircraft primarily has one body, with an exact bounded
rectangle cover. Structural pixels do not become independent bodies.

The fixtures are a 464-cell monoplane, 620-cell unpowered glider, 584-cell
twin-engine proxy and 768-cell heavy airframe. Skin, spars, ribs, control
linkages, engines, payloads and gear attachments carry distinct roles.
Material adjacency and structural support are separate: surviving skin can
remain attached after loss of the spar that supports its aerodynamic area.

The roster is bounded to 64 by 64 cells, sixteen regions, eight live fragment
identities, sixteen anchors and 128 aggregate parent/fragment rectangles.
Damage batches are local. Current connectivity and changed-geometry publication
rebuild the bounded roster; they do not scan the whole World and are not yet
incremental within the aircraft. An exact rectangle budget overflow refuses
atomically; it does not fill holes with a convenient bounding box.

## Damage-to-aerodynamics contract

[Native aerodynamics](../../native/include/cybersand/airframe_aerodynamics.hpp)
consumes revision plus complete structural signature. A reset or reconstructed
aircraft reusing a revision cannot inherit another geometry's cached coefficients.
At most sixteen independently addressable regions are published.

| Value | Meaning and downstream responsibility |
| --- | --- |
| Region ID, kind and side | Wings, tail, controls and engines remain independently addressable |
| Reference, retained and effective area | Original shape, material still present and supported lifting area are distinct |
| Lift point and drag point | Local application points; the motion owner supplies their transform |
| Lift/stall modifiers | Explicit comparative geometry penalties; final coefficient law stays PixelFlyers-owned |
| Drag coefficient and damage increment | Exposed-edge, scar and leading/trailing-edge proxies |
| Control authority, root and linkage flags | Remaining material, structural support and control linkage can fail independently |
| Engine thrust fraction | Structural availability for the downstream propulsion owner |
| Mass, COM and polar inertia | Current native coherent-custody properties |

Overlapping aileron/elevator/rudder regions add command forces without counting
passive wing/tail area twice. Partial control damage scales area once.
Left-wing loss does not symmetrically reduce the undamaged right wing.

The neutral proxy accepts dynamic pressure, lift/drag axes, coefficients, angle
of attack, stall angle and control commands. It returns a fixed sixteen-slot
force array and total force/torque about native COM. Apply the individual forces
at their points, or the central aggregate plus torque, once. Atmosphere sampling,
final flight coefficients and propulsion remain downstream.

The ordinary force forms follow
[NASA lift](https://www1.grc.nasa.gov/beginners-guide-to-aeronautics/lift-equation/),
[drag](https://www1.grc.nasa.gov/beginners-guide-to-aeronautics/drag-equation/)
and [force application points](https://www1.grc.nasa.gov/beginners-guide-to-aeronautics/center-of-pressure/).
Damage coefficients are authored laboratory proxies, not measured aircraft data.

Unchanged native update is O(1); force sampling is O(regions), with no cell scan
and no native allocation on its successful path. Changed geometry scans at most
4,096 cells by sixteen regions. The Godot dictionary/array bridge and damage
transactions allocate; the native hot-path result does not qualify the complete
host as allocation-free.

## Breakup and source-motion custody

The [breakup planner](../../native/include/cybersand/airframe_breakup.hpp)
prepares a plan bound to host generation, revision and signature without moving
matter. The consumer reserves real bodies, colliders and debris capacity, then
commits that exact plan. Stale, replayed, tampered or incomplete reservations
refuse without consuming the live structure.

The sample promotion floor is twelve cells, with positive mass/inertia floors.
A wing, tail, engine pod or payload can become one coherent body. Small sections
become pending cellular parcels. Large sections exceeding reservation capacity
remain explicitly deferred and accounted. No unbounded body creation occurs.

Crash stages expose intact coherent, damaged coherent, structural failure,
fragments and pending debris. They describe topology and custody rather than a
single aircraft health value. The laboratory contact/impulse damage law produces
at most 64 local edits; it is not finite-element fracture or calibrated crash
energy absorption.

### Replacement and secondary impact

[The host](../../godot/scripts/airframe_lab/host.gd) stages replacement bodies
with exact shapes and native properties. Each new COM velocity derives from
the source body's translation and angular point velocity. Admission must
establish usable mass/inertia in the selected backend before applying forces.
Derived motions must satisfy codec bounds before the old cohort retires.
A refused admission must preserve the previous native owner, body identities,
generation and exportable state, including cleanup of provisional nodes.

A second impact on a moved fragment transforms contact through that actual
body and edits only its cells. A coherent survivor requires updated shape,
mass and inertia. The
[secondary-fragment policy](../../native/include/cybersand/airframe_fragment_damage.hpp)
demotes an incoherent remainder and retires its body. It creates no recursive
daughter bodies; that policy belongs to downstream general fragmentation.

Every new parcel seals its world release position and point velocity under its
serial. Later source motion and impacts must not overwrite older blocked
placements. The source fragment ID remains provenance after its body disappears.

### Demotion and real material return

The sample settling policy requires 90 quiet supported steps, speed at most
0.5 and angular speed at most 0.1. These are lab thresholds, not a new general
ObjectShard policy. Demotion changes coherent custody to pending debris.
It does not claim the material is already in the World.

The [actual World-return helper](../../native/include/cybersand/airframe_world_return.hpp)
admits at most 64 explicit parcel destinations inside a permitted region no
larger than 128 by 128 cells. It checks stored material and transient occupancy,
then acknowledges only observed successful native writes. Blocked or unexecuted
transfers stay pending, successful subsets are explicit, and replay refuses.

The graphical project has no production World worker. Its coral parcel marks
show pending obligations and never fabricate acknowledgement. The separate
World-return corpus executes real native material placement and reconstruction.

Current conservation preserves authored material identities, counts and mass.
Returned material uses default definition state bytes; arbitrary temperature,
wetness and combustion history are not carried. This serialized in-process
transfer is not a crash-atomic transaction across independently saved World and
airframe stores. Downstream checkpoints must bind both owners and outstanding
parcel placements.

## Gear, water and environment seams

[Landing gear](../../godot/scripts/airframe_lab/gear_fixture.gd) uses two actual
wheel bodies, two groove joints and two damped-spring joints. Extension,
retraction, hard landing and asymmetric collapse change the real articulation.
Each wheel has auxiliary mass 0.25, separate from the native material ledger;
native gear attachment cells stay in the parent. A production material-backed
wheel partition needs explicit ownership, so this fixture remains **LAB**.

The native 128-rectangle cap excludes the two auxiliary wheel colliders.
Staging can temporarily hold old and new cohorts, so a downstream global
allocator must reserve transient peak bodies as well as steady-state capacity.

Ground specimens cover belly, nose, wingtip, cartwheel and high-speed impact.
The ditching specimen uses a water plane, bounded impact edits and neutral
buoyancy/damping for coherent and detached sections. It is not native cellular
water, calibrated hydrodynamics or Pixelboats.

Heat, burning, smoke, engine fire and flooding remain future event/value
consumers. This branch exposes structural/material identity and local damage
input without implementing their behaviour. Fuel consumption is not implemented;
distributed mass changes are demonstrated by damage and payload release.

## Evaluator and reconstruction

[Build and run commands](../../tools/airframe_lab/README.md) reproduce the isolated project.

The isolated project loads only the research GDExtension and existing selected
Rapier plugin. It does not replace the normal game scene or production native
extension. It pins Godot 4.7.stable.official.5b4e0cb0f, godot-cpp
101ae38034304346a46ea9ea84ae156d3e860496 with API 4.7, and verifies the existing
platform-specific repaired Rapier provenance.

Choose a fixture and damage scenario, run/pause or reset, puncture locally, and
inspect support/material/strength overlays. Pressure/control inputs, gear
extension/collapse, impact specimens, settled demotion and JSON reconstruction
are exposed. Space pauses, R resets, D damages, G toggles gear and Q/E apply
opposite control commands. Left/right effective area, mass, COM, custody and
physics counts stay observable.

Fixed neutral flow supplies an intact reference trim that balances gravity,
drag and torque. The native glider remains unpowered; the apparatus can supply
external balancing force for comparison. There is no atmosphere sampling,
speed-derived pressure, complete flight control law or forward-flight claim.

The strict [session codec](../../godot/scripts/airframe_lab/session_codec.gd)
stores authored/current native cells, coherent motions, per-parcel placements,
force settings and gear values. It rejects malformed/nonfinite/out-of-range
values, missing or extra fields, foreign rosters and opaque solver state.
Reconstruction derives fresh geometry and fresh bodies; it does not replay
opaque solver memory.

## Source-specific qualification

Cloud-local files were lost before their first publication. The durable branch
was reconstructed and tested again. Earlier local observations do not qualify
different recovered bytes. Cancelled and failing campaigns remain historical
evidence rather than being reclassified as passes.

| Checkpoint | Outcome |
| --- | --- |
| d869d3b3 | Linux/MSVC structure and aero passed; World-return compile failed before the breakup header was published |
| c3303037 | Linux native/sanitizers passed; superseding push cancelled Windows, so no whole-run cross-platform pass |
| ce41bddc | [Run 46557240306](https://github.com/techrote/cybersand/actions/runs/46557240306): native corpus passed on Linux and Windows; focused Linux ASan/UBSan/leak checks passed |
| 1e6f3ade | [Run 46558016315](https://github.com/techrote/cybersand/actions/runs/46558016315): all six native suites passed on both platforms; five focused Linux sanitizer suites passed |
| 513d4f8d | [Run 46559720190](https://github.com/techrote/cybersand/actions/runs/46559720190): bridge, codec and crash apparatus passed on both platforms; host failed four intact-trim assertions |

Recovered build failures identified a missing OS class in the reduced godot-cpp
profile and required MSVC C++ reporting/typed-method-binding ABI flags. The
isolated harness was corrected; existing runtime binaries were unchanged.

At 513d4f8d the four host fixtures drifted 2.249908 pixels over 120 steps, with
zero rotation and no unwanted fragments. That is a retained host failure.
Passing first-impulse checks did not by itself qualify force/gravity ordering.

### Native corpus and measured envelope

| Native suite at 1e6f3ade | Assertions per optimized platform | Additional witnesses |
| --- | ---: | --- |
| Structure | 249,984 | 4,096 stress operations; 512 damaged reconstructions |
| Aerodynamics | 315 | Four fixtures, mirrored asymmetry, controls, spars, payload and cache |
| Breakup | 2,418 | 128 lifecycle cycles; 36 momentum/energy witnesses |
| Scenarios | 403,487 | 63 cases, 59 accepted combinations and explicit glider-engine refusal |
| Existing-fragment damage | 6,292 | 64 replacement cycles, 66 incoherent demotions, zero daughter bodies |
| Actual World return | 12,695 | 297 placements and 32 World-owner replacements |

Linux ASan/UBSan with leak checking passed structure, aerodynamics, breakup,
scenarios and fragment damage. The aero allocation interceptor is disabled
under ASan, giving 314 assertions there. World return was not sanitized.

| Optimized hosted timing at 1e6f3ade | Linux | Windows/MSVC |
| --- | ---: | ---: |
| Structure damage p50 / p95, microseconds | 190.448 / 355.129 | 174.4 / 326 |
| Structure damage maximum, microseconds | 550.640 | 1,492.2 |
| Cached native update plus force, mean microseconds per call | 0.139021 | 0.209720 |
| Capacity aero rebuild, one sample in microseconds | 688.791 | 644.4 |
| Breakup plan p50 / p95, 128 samples, microseconds | 12.503 / 18.407 | 13.1 / 38.7 |

These timings describe narrow hosted runs. They do not establish a many-aircraft,
renderer or large-world frame budget. The copied Godot values and coherent-body
replacement have additional costs.

The puncture drag ratio was 1.4297052; mirrored wingtip lift moments were about
-226.8874 and +226.8874 in laboratory units. Cutting both monoplane spars left
124 retained surface cells and zero supported area. These reproducible effects
belong to explicit proxy mappings, not real-aircraft calibration.

### Actual crash apparatus and CCD limits

At 513d4f8d the selected Rapier backend passed 656 crash/gear/water assertions
per platform, alongside 194,057 native-bridge and 255 codec assertions.
The crash apparatus used 1/60-second steps, 27 CCD specimens, five ground
impact cases, gentle/hard gear landings, three water-plane cases and 64 teardown
cycles.

Translation speeds were 240, 2,000, 8,000 and 32,000 laboratory units per second
against thin walls, one-cell terrain and detached sections. Rotating thin
sections used angular speeds 8, 60 and 240. Highest-speed/rotation specimens
remain **LAB**. Requested shape-cast mode 2 was reported as effective mode 1
by the backend. Both disabled and enabled translational controls stopped without
observed tunnelling. This establishes neither an incremental CCD benefit nor
a universal safe maximum speed.

The dense water-plane negative case sank while a light fragment floated.
Hard landing collapsed both gear legs and removed four joints; gentle landing
retained them. Asymmetric collapse retained two joints and a detached moving
wheel. These are actual physics workloads with explicitly neutral material and
water assumptions.

Across 2,901 crash-apparatus solve-and-flush samples, Linux p50/p95 was 31/68
microseconds and Windows was 69/116 microseconds. These exclude graphical
rendering and do not turn the failing complete-host checkpoint into a pass.

## Qualified coherent host at ea41c24f

[Run 46561782448](https://github.com/techrote/cybersand/actions/runs/46561782448)
passed all four actual-engine suites on Linux and Windows at
ea41c24f572ae6bab6e4527780820bc58f21c462: native bridge 194,057 assertions,
codec 255, crash apparatus 656 and complete host 878.
[Structured evidence](evidence/airframe-runtime-ea41c24f.json) retains both
platforms, hashes, results and the separate Linux rendering failure.
That workflow's graphical process reported an ALSA open error on the audio-less
runner; successful physics does not reclassify the overall workflow as passed.

The host now publishes its complete held force/torque budget and clears it every
tick and before freeze. Per-call forces in the selected adapter had used
last-delta impulses while gravity integrated within substeps. Held forces give
them a shared integration boundary. All four intact fixtures now show exactly
zero displacement and rotation over 120 reference ticks. Rapier binaries and
architecture were unchanged.

| Actual monoplane response after eight solver steps | Left lift | Right lift | Angular velocity |
| --- | ---: | ---: | ---: |
| Intact reference before damage | 1,848.104 | 1,848.104 | 0 |
| Puncture | 1,811.435 | 1,848.104 | -0.018976 |
| Leading-edge loss | 1,181.731 | 1,848.104 | -0.329447 |
| Wingtip loss | 1,057.204 | 1,848.104 | -0.354631 |
| Wing-root separation, one rigid wing | 0 | 1,848.104 | -0.712898 |

Values are laboratory units. Control and linkage loss each remove left authority
while retaining right authority; measured command response is about half the
intact response. Puncture retains a damaged coherent aircraft; root failure
separates a coherent section. These are solver responses to the neutral proxy.

Eight malformed/physical-admission/derived-value refusals preserve native
identity, generation, exported state and recursively enumerated scene bodies.
A codec-valid physical-floor case and valid source spin/origin that would
overflow derived motion are included. No provisional body survives refusal.

A moved, rotated wing receives a second impact. Interior puncture emits one
0.027-mass parcel, reduces survivor mass from 6.21 to 6.183 and preserves an
exact collider hole. Internal sever emits all 6.21 in 119 parcels and retires
the body. Both preserve seven older sealed parcels; new release-position and
point-velocity errors are zero. Reconstruction and immediate physical impulse
response are tested after either outcome.

Across four root-separation cases, linear-momentum residual is at most
0.00003412 in laboratory units. Angular residual after removed-cell spin
accounting reaches 0.004386. Point parcels do not export each cell's intrinsic
spin; its omitted contribution is reported separately. Material/mass
conservation is not exact whole-solver mechanical-energy conservation.

The complete host's 1,136 process/solve/flush samples give Linux p50/p95
102/398 microseconds and Windows 148/401 microseconds. Maxima of 47.524 and
70.884 milliseconds include mutation/host work. These tails are explicit;
the medians are not isolated physics cost or a guaranteed frame budget.

## Final cloud delivery at 0bc0b6e9

The complete [runtime campaign 46564174843](https://github.com/techrote/cybersand/actions/runs/46564174843)
passed on both hosted platforms at executable source
0bc0b6e9d70fe225113280188385c3a494a1f6b8. Both source projects again passed
194,057 bridge, 255 codec, 656 crash and 878 host assertions. The
[Linux evidence and principal visual review](evidence/airframe-final-linux-0bc0b6e9.json)
and [Windows package evidence](evidence/airframe-final-windows-0bc0b6e9.json)
record exact engine/native/stage identities and explicit verdicts.
Subsequent handoff/evidence edits do not change the qualified executable files.

### Rendered evaluator and portable application

The [Linux artifact](https://github.com/techrote/cybersand/actions/runs/46564174843/artifacts/15447323092)
contains the actual 1440 by 900 evaluator PNG, software OpenGL receipts and
runtime logs. The capture identifies RapierPhysicsServer2D, one separated wing
and zero material error. Its visible ledger is 464 initial cells:
338 parent, 119 fragment and seven pending parcels. The principal inspected the
derived preview: controls and readouts are readable, the separated section and
surviving aircraft are visible, and the live metrics panel scrolls.

PNG SHA-256:
415ea7d1932f095410558fc74ed0d3dd70237f38ce1a3eef134686b147da8b8f.

The [Windows artifact](https://github.com/techrote/cybersand/actions/runs/46564174843/artifacts/15447018035)
contains the inner portable archive `airframe-windows.zip`, its receipt,
source/extracted test results and the staged project. The inner archive is
87,634,827 bytes with 39 authored payload files. Extract that inner ZIP and use
`Airframe-Destruction-Lab/launch.cmd`; it selects its bundled engine/project
and stores application data locally. The payload includes verified engine and
native binaries, selected Rapier, app-local runtime dependencies and their
notices. It is a private research evaluator, not a published release.

Portable ZIP SHA-256:
56801930dd278dd49c52c02d8cfb1325d8df1cc012447a35cba311b92c9578f9.

Qualification used a new extraction path containing spaces. Both missing-engine
probes refused with exit three; a real Godot exit 37 propagated unchanged.
All four suites repeated successfully through the bundled launcher, and the
ordinary evaluator scene started and exited zero. The pristine inventory and
post-smoke authored payload/archive checks passed. This is cloud execution,
not physical owner Windows or GPU acceptance.

Earlier graphical failures remain separate evidence: ea41c24f reported an ALSA
open error on the audio-less runner; 2c085083 passed source/extracted suites but
its ordinary scene exposed a capture-variable type-inference parse error.
The final source uses the Dummy capture audio driver and explicit Boolean
capture verdict. Future process timeouts retain captured output and a failed
structured campaign. No earlier failed/cancelled run is relabelled as passing.

Artifacts are retained for 90 days. Committed source, hashes, contracts and build
instructions remain the durable reproduction path.

### Documentation and retrieval qualification

The [scoped documentation run 46562948417](https://github.com/techrote/cybersand/actions/runs/46562948417)
passed provider policy, documentation, default repository identity, historical
M11, complete-branch whitespace and both retrieval evaluations at 2c085083.
Its [retained review](evidence/airframe-destruction-documentation-review-2c085083.json)
records 201 documents, 361 canonical claims, 4,717 links, 826 heading anchors,
18 historical records and 28 historical source hashes. Default repository
checking here does not assert runtime materialization.

The unchanged frozen lexical set hit canonical documents first for 19 of
33 questions and within five for 31. The additive airframe set hit first for
11 of twelve and within five for all twelve. First-hit factual review found
six chunks insufficient to cover every expected qualifier; one first result
belongs to a different flight programme. Those gaps remain recorded.
Consult the relevant canonical sections rather than treating a document-path
hit as answer correctness. This is a development lexical baseline, not an
embedding-system or held-out retrieval claim.

## Selective integration disposition

| Donor | Disposition | Adoption condition |
| --- | --- | --- |
| Local roster, exact geometry, deterministic damage and ledger | **PRODUCTION CANDIDATE** | Preserve validation, refusal, identity and owner lifetime rules |
| Cached mass/COM/inertia and signature-aware observations | **PRODUCTION CANDIDATE** | Choose units; update bodies through the selected physics owner |
| Reserved breakup and parcel provenance | **PRODUCTION CANDIDATE** for native custody | Reserve real transient capacity and retain blocked placements |
| Actual native World return | **PRODUCTION CANDIDATE** within its serialized owner boundary | Extend condition-state payload and pair persistent stores |
| Material/support separation and local load routing | **CANDIDATE** | Author support topology and meaningful loads; current strength law is a proxy |
| Conservative secondary-fragment demotion | **CANDIDATE** | Retain shape refresh, retirement and placement obligations |
| Regional damage-to-aero schema | **CANDIDATE** | Final model owns coefficients, atmosphere, axes and propulsion |
| Current coefficients, trim, auxiliary gear and water plane | **LAB** | Comparative apparatus; downstream modelling and physical evaluation needed |
| Per-pixel rigid bodies, global damage flood and one aircraft HP value | **REJECT** design choices | Conflict with coherence, bounded work and meaningful topology; no separate benchmark claimed |
| Universal CCD guarantee inferred from these cases | **REJECT** | Disabled controls also stopped and backend mode mapping needs qualification |

Take native structure and tests, then regional observations, then reserved
breakup and return contracts as independent donors. Wholesale branch adoption
is unnecessary. The host is an executable reference for the selected backend,
not a replacement physics architecture.

The recipient must choose physical units, support authoring, coefficient law,
global admission budget, material condition payload, paired persistence and
World placement policy. Preserve generation/revision/signature checks,
independent left/right regions, exact shape refusal, sealed per-parcel motion
and meaningful negative controls. This branch remains Research / Draft-HOLD;
cloud evidence cannot supply the unavailable physical owner acceptance.
