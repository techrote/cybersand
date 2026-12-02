---
title: Rapier owned physics sessions
status: Current
document-kind: contract
canonical-for: [rapier-synthesis-owner-candidate]
scope: Draft/HOLD synthesis decision, opt-in physics owner interface and qualification boundaries
keywords: [Rapier, physics, generation, concurrency, reconstruction, ObjectShard, vehicles]
last-reviewed: 2026-12-02
related-documents: [../decisions/ADR-009-rapier-2d-rigid-body-backend.md, ../reference/level-saves-and-replay.md]
---

# Rapier owned physics sessions

**Disposition: Draft/HOLD production candidate.** This page records the RAPIER-RENAISSANCE-SYNTHESIS-001 decision and opt-in implementation. Accepted main remains the released behavior; no sibling programme is promoted.

## Architectural decision

**CyberSand should retain the selected repaired Godot Rapier 0.35.2 integration and main-thread physics ownership, introduce a generation-fenced command/publication boundary, and keep the native and Rapier worker pools separate.** Existing runtime libraries, fixed simulation laws and save schemas remain selected. A backend upgrade is a separately qualified substitution, not a prerequisite for ObjectShard or vehicles.

R01 reproduced real scheduler dependency cycles that structured joins and unique task ownership alone did not eliminate. R03 established a plausible cross-platform 0.36.1 substitution, but not owner Windows desktop acceptance. R001 found an actual compound-shape removal collision defect in that candidate lineage. R02 established reconstruction contracts independent of opaque solver snapshots, while disproving exact continuation from pose/velocity/sleep alone. Together these findings favor improving the accepted ownership boundary.

The opt-in `CyberRapierOwnedSession` derives from the current physics bridge and uses real PhysicsServer2D/Rapier spaces and scene bodies. The production-convergence successor preserves the selected backend line, adds the shared command and terrain-lifetime corrections below, and keeps ordinary consumers on an explicit compatibility route unless enabled. A separate save-capture correction preserves completed native response values across level copying.

## Production convergence successor — 2 December 2026

`can_advance()` supplies read-only admission before a host applies native responses or changes actor controls. It checks owner thread, initialization, live body membership, terrain completion, failed terrain installation and retirement. It neither consumes commands nor changes a physical or publication counter. The caller still owns the complete native/actor turn: a successful preflight alone does not mean an integration occurred.

The value command interface additionally supports `impulse_at {body_id, impulse, offset}`, `force {body_id, force, torque}`, `force_at {body_id, force, offset}` and `torque {body_id, torque}`. Each record also carries its exact `kind`. Forces and torque apply for one fixed integration; producers resubmit sustained loads at each admitted turn. Offsets use world axes relative to body origin, matching PhysicsServer2D; they are neither absolute world points nor displacements from the centre of mass. Backend COM handling must therefore not be subtracted a second time. Existing `impulse`, `velocity` and `sleep` records retain their schemas. Complete validation and detached copying precede admission.

`command_status()` separately reports accepted sequence, retained record count, dispatched sequence, completed step and published sequence/step. The legacy `applied_sequence` name continues to mean that the application call was dispatched. It is not a claim that the intended mechanical response occurred. Analytical direct-server witnesses and deliberate omitted/wrong-body/duplicate/linear-loss/angular-loss treatments qualify physical delivery independently.

`capture_frontier()` refuses queued commands, active steps, retirement, uninstalled/failed terrain and incomplete publication. With no host record, the result explicitly covers only the physics session. Coupled capture requires an exact host attestation containing integer `generation`, `physics_step`, `native_tick` and boolean `native_pending`, `response_pending`, `material_pending`, `replacing`; mismatched identities or any pending flag refuse. This adapter cannot inspect a native worker through a boolean: the host must derive that attestation from its actual owner boundary. The API does not serialize solver caches or change existing save bytes.

`initialize_compatibility`, `step_compatibility` and `shutdown_compatibility` delegate to the existing bridge without a second physics step. Both admission routes reserve the same exclusive scalar space lease and fresh generation. Owned/compatibility and compatibility/compatibility collisions refuse in either admission order; a refused claimant or repeated retired-owner shutdown cannot remove a successor's lease. A live owned session refuses compatibility stepping/retirement. A cleanup refusal retains the old lease until repeated shutdown closes every retained terrain resource. Plain historical base adapters do not participate in this seam and must not be attached to a leased space. Workbench integration owns the explicit opt-in selection and complete turn admission.

Adapter initialization preserves pre-existing authoritative sleeping state after registering friction/CCD policy; it does not run a warm-up step. Terrain replacement allocates the changed shape set before detaching prior shapes. A partial shape/body allocation refuses while retaining old geometry, pending installation and any queued command. The caller can retry the same packet. Invalid rectangle dimensions and packets above 32,768 rectangles refuse. Exact unchanged rectangle identities remain reusable.

`terrain_resource_accounting()` reports allocation and release-call counts, remaining registered resources, and unresolved per-resource release refusals. Release processing continues independently; repeated shutdown retries unresolved resources, and their presence prevents reinitialization. The executable refusal fixture demonstrates this contract without hiding failed resources. These records describe adapter custody and release calls; backend memory reclamation is a separate external measurement.

Focused actual-engine regression is `godot/tests/test_rapier_production_ownership.gd`; it covers sleeping acquisition, compatibility exclusivity, observational preflight, pending native/command capture refusal, staged allocation recovery, exact physical impulse delivery after recovery, the rectangle cap and independent cleanup. Fresh source/platform receipts, the selected repaired backend and full application admission remain separate qualification gates. Original synthesis results below retain their original source scope.

## Native application-point reaction

The production candidate retains each displaced cell's reaction point and each material/body boundary face point in `CyberNativeCellWorld::record_impulse_at`. Inputs are absolute native-cell coordinates and linear impulse in the existing coupling units: authored body mass times cells per second. One native cell maps to one Godot 2D length unit; angular impulse consequently uses authored mass times cells squared per second. These are game units, not an SI calibration. The accumulator stores angular impulse about the sampled occupancy-proxy centre; Workbench rebases that moment once to the coherent body's sampled centre of mass. This applies to ordinary single rectangles as well as compound occupancy. The optional stylized Water spray launch reaction uses its source-cell point through the same function.

Previously the linear reaction survived while the per-cell moment was lost. One off-centre partial Water cell produced a nonzero linear response with zero angular response on a single rectangular body. The actual-engine regression `test_rapier_native_application_points.gd` retains the selected native library as a negative source/runtime control and exercises the corrected native packet through real Workbench admission and Rapier integration. It includes centred, mirrored and quarter-turned bodies, displacement and boundary pressure, exact native quantity/state-byte/storage-temperature readback, duplicate response refusal, and deliberate missing/reversed angular delivery. It is an extracted consumer fixture, not full boat/tank/flyer integration.

Existing linear reaction magnitudes and the 3-unit legacy reaction cap remain. Intermediate clipping scales both parts of the accumulated wrench together. Final coherent-body clipping also bounds angular impulse divided by the existing hull radius, so a large opposing-force couple cannot evade the cap through a small net force. Ordinary aggregate contact observations that do not carry a point remain located at their proxy centre; ballistic droplet impact accumulation still lacks an exact point moment. The older rectangular-demo wire remains linear-only. Those limits are explicit and are not generalized angular-contact qualification.

Native cell relocation still uses `World::relocate_stored_cell`; this change neither copies cells into the mechanical owner nor changes temperature, state bytes, quantity ledgers, save schemas or thermal laws. It improves the application of the existing approximate displacement/pressure reaction. That reaction is not an exact reciprocal momentum or energy exchange with the cellular simulation. Exact material accounting must not be read as mechanical energy conservation.

## Bounded semantic replacement

`godot/scripts/rapier_semantic_reconstruction.gd` is a reusable preparation and replacement helper over the same owned session. It owns the assembly it creates; it does not infer arbitrary pre-existing scene topology. Its explicit value schema supports stable body IDs, authored orthonormal rest/current transforms, linear/angular velocity, positive authored mass/inertia and custom centre of mass, sleep eligibility/state, collision filters, friction/damping/gravity, rectangle/circle compounds, pins with limit/motor settings, and damped springs. Limits are 256 bodies, 1,024 shapes and 512 joints. Unsupported geometry, joints, missing or duplicated IDs, stale references, nonfinite values, scaled transforms and incompatible static/sleeping motion refuse before allocation.

`stage(tree, snapshot)` prepares a private inactive World and viewport, constructs constraints from their authored rest transforms, restores current public motion, acquires a fresh owned generation and verifies the result. It executes zero physics steps and does not replace an existing World. An allocation refusal retires prepared resources through the same accounted deletion boundary as ordinary retirement. `activate(previous, live_host_boundary)` checks both the prepared candidate and a fresh capture of the previous owner before switching; complete snapshot equality detects same-step edits as well as changed generation/step. A failed activation preserves the previous playable owner. A successful activation makes the new owner available before retiring the old one and returns the previous retirement receipt.

Prepared position, velocity, angular velocity and semantic orientation are checked within two float32 ULPs for engine/backend representation. Rotation is compared by angle, retaining the existing orthonormal-basis admission bound. A real 91-step motor fixture reproduced a raw-basis normalization difference of about 5.87e-7 while both angles and origins were identical; testing every sine/cosine component as persistent solver state falsely refused that valid reconstruction. Meaningful same-step rotation still refuses against the complete old capture witness. These are representation checks, not permitted continued-trajectory errors.

`stage_transaction(tree, expected_capture_state, replacement_state)` separately admits bounded authored structural changes. Both value records are validated before allocation; replacement must name the same source generation, completed step and fixed delta. The old completed witness is retained independently from the new body/shape/joint description. `activate(previous, host_boundary)` requires that previous owner and checks its complete fresh capture against the old witness, including same-step edits and pending work. Ordinary `stage` reconstruction retains its complete equality requirement. A structural receipt identifies added, removed and changed logical body/joint IDs, and the successful replacement obtains a fresh generation. Stale commands cannot reach a reused logical ID.

This transaction supports the helper's existing rectangle/circle geometry, authored mass/inertia/COM, sleep settings, supported pin/spring constraints and motor parameters. It uses private preparation rather than piecemeal edits to a live mechanism. The application must supply its intended new mass, velocities and material ownership; this mechanical transaction neither invents a fragmentation law nor certifies native quantity, momentum or energy conservation. `test_rapier_structural_transactions.gd` checks a specifically authored momentum-preserving split, actual changed collider and first-input response, body removal, pin-to-spring replacement and actual restoring force, joint retirement and free continuation, stale/malformed input, partial allocation, pending commands and exact final resource rows.

`submit_commands`, `advance`, `observe`, `capture` and `retire` use the existing session boundary. Inactive candidates cannot step or receive commands through this interface. Capture refuses pending commands/material/native response work, mismatched host frontiers and unregistered configuration drift. Snapshots contain detached values; no RIDs, nodes or solver caches are serialized. Captured generation/step identify a particular owner lifetime; a reconstructed owner starts a fresh generation and zero newly executed steps while retaining the source identity in its preparation receipt.

Retirement immediately closes command/step/capture authority, shuts down the owner, deactivates its space and releases raw joints. The private viewport subtree is queued for Godot's safe deletion boundary, including when a caller retires from `_exit_tree` while its common parent is busy removing children. Stored descriptions and live references are cleared; scalar instance IDs retain exact pending node accounting. `resources().retired` records closed authority, while `retirement_complete` and `retire().complete` require actual node destruction. Counts remain nonzero until that boundary. Repeating `retire()` refreshes the receipt; callers requiring final rows must allow a process-frame deletion boundary and require complete zero body/joint/viewport counts. This wait performs no manual physics integration and does not establish backend allocator reclamation.

The selected 0.35.2 backend implements CCD as enabled/disabled and reports `CAST_RAY` for either enabled Godot mode. The schema retains the authored requested enum and verifies only the effective on/off distinction. Godot exposes no PhysicsServer2D disabled-shape-slot getter; this exclusive helper retains its authored CollisionShape2D flag, and raw out-of-band slot mutation is outside the supported contract. Installed bridge-owned terrain and unregistered viewport children explicitly refuse semantic capture; static floors and anchors must be authored as supported body records. No getter result is treated as proof of CCD trajectory correctness.

`godot/tests/test_rapier_semantic_reconstruction.gd` exercises free motion, sleeping, compound geometry, loaded pins, enabled pin motors and damped springs, plus malformed values, partial body/joint allocation, pending capture, stale and same-step replacement, private-state tampering, detached snapshots and first-input response. `test_rapier_reconstruction_frontiers.gd` retains the motor normalization reduction and actual busy-parent scene-exit retirement. Omitted-joint controls independently witness lost load transfer and spring response. These are real-engine mechanics fixtures. They do not claim arbitrary application integration, exact solver-cache continuation, native material custody transfer, a new production save schema, browser qualification or owner acceptance. Existing CYPS/CYSD1 and authored Workbench saves retain their existing contracts.

## Evidence and alternatives

The accepted base inspected was `2e8d81dd9510657e537e52a6e9e493e9576bf89c`, tree `9a4b712956c51bed0d918cc4e8acac57206ab904`.

| Evidence source | Inspected head | Finding and limit |
| --- | --- | --- |
| [#808](https://github.com/techrote/cybersand/pull/808) | `5e3c44ee47e9a183af25dd4af3a872ed5661bfa2` | Applied mechanics and upgrade hazards, including actual removed-shape ghost collision in the 0.36.1 compound path. Retained source repair was not a selected qualified binary. Sleeping contact data is not automatically fresh load evidence. |
| [#809](https://github.com/techrote/cybersand/pull/809) | `9412623a92bf42e7130721d0a030b2a21379befb` | Main-thread RID/manual stepping remains useful. Native work, terrain mutation, contact refresh and publication can dominate; mass/inertia/joints require mechanical tests. |
| [#810 — R03](https://github.com/techrote/cybersand/pull/810) | `ac8cd18ce40d0a55d238e76f3324a5166b0066e5` | Common source/lock/patch lineage with target feature profiles. Retained Linux and browser corpus passed; Windows native was built, not physically exercised. Exact repeat agreement is corpus-bound. |
| [#811 — R02](https://github.com/techrote/cybersand/pull/811) | `469399ac95ff0c4c00b7ddf69ab49e77f62aaa19` | Same-build opaque StateManager restoration can repeat exact state; 13/13 emitted 0.35.2-to-0.36.1 snapshots refused. Application reconstruction does not promise identical future contacts. |
| [#812 — R01](https://github.com/techrote/cybersand/pull/812) | `36676c8747808c64746dc234f3754534adb296fd` | Phase-verified join/scope deadlocks and uniquely claimed producers stalling through nested scheduling. Target claim plus a finite non-scheduling kernel remained the useful narrow alternative. |

All five branches supplied evidence; none was merged as a production implementation.

| Candidate | Decision | Reason |
| --- | --- | --- |
| Main-thread owner, explicit generations/commands/publications, existing independent pools | **Select** | Preserves actual Godot ownership and native coupling while making lifetime/admission explicit, without adding a scheduler dependency edge. |
| Shared native/Rapier executor with target-specific claiming | **Do not install** | The real BVH prototype supports bounded non-scheduling target work. The native pool is exclusive dispatch, not a recursive general scheduler; full Rapier liveness, fairness, shutdown and trajectory equivalence remain unproved. |
| Dedicated asynchronous physics owner | **Defer** | Adds queue/publication latency, synchronization and Godot API ownership problems without measured application benefit. It does not itself repair terrain or save semantics. |

## Ownership and reusable interface

The main thread owns spaces, body membership, stepping, solver access, terrain installation and release. Native workers call no Godot APIs. The selected backend may use its own workers internally; application consumers do not concurrently step multiple spaces into a shared backend pool.

`initialize_owned(space, bodies, sizes, logical_ids)` validates live membership, space, unique positive exact-integer IDs and finite state. A session acquires one scalar lease per space and a monotonically increasing process-local generation. The lease covers owned and explicit compatibility participants; callers must not attach a plain legacy base adapter to the same space. A replacement receives a new generation even if logical IDs recur. RIDs are never persistent identities. Membership is a nonempty fixed cohort up to existing coupling capacity; topology changes currently require owner-controlled rebuilding. Zero-body Worlds remain valid native/space workloads without claiming an initialized bodyless session.

`submit_commands({generation, sequence, target_step, commands})` admits the strict next sequence for the exact next fixed step. Impulse, velocity and sleep records have exact schemas, logical IDs and finite bounded components. The whole batch is validated and copied before changing authority. Malformed values/fields, stale generations, wrong steps, repeated/out-of-order sequences and a full queue refuse with reasons. One bounded batch of at most 4,096 records is queued; admission does not mutate bodies. This is a main-thread API, not an implicit cross-thread queue.

`advance()` applies an admitted batch once, steps the accepted bridge once, then publishes detached values. It refuses before applying commands while terrain installation is incomplete; the owner drains a bounded install budget and retries with commands retained. Reentrant admission/advance during query flush refuses. A callback requesting shutdown causes retirement after the backend returns, never RID destruction inside an active step.

`observe()` returns a copied record: schema, generation, completed step, retired flag, IDs, fixed delta, applied sequence and ten values per body (x/y, angle, vx/vy, angular velocity, mass, width/height, sleep). Reading does not step or spend a native sample. No RIDs or scene objects cross the boundary. These are solver observations, not ownership of native cells/authored geometry.

`shutdown()` explicitly cancels queued work and releases the lease; the caller owns scene body nodes. Removed/moved membership causes refusal/retirement. Inheritance still exposes trusted owner-only legacy bridge APIs: the new value boundary is not a sealed thread-access wrapper around every inherited method. Composition can close that surface when consumers migrate.

## Concurrency restriction supported by experiment

The [scheduler decision](../../research/rapier-synthesis-001/SCHEDULER-DECISION.md) tests actual Parry BVH optimization/refit in two locked dependency graphs. Each local Linux graph passed 53 positive cases, 19 unchanged R01 oracles, nine cross-worker state-sequence comparisons and two forced claim-winner comparisons. The oracles include four expected phase-verified deadlocks: join-dependent, scope-dependent, claimed-running-dependent and concurrent-install-blocking. Those timeouts preserve negative evidence.

A safe target-claim contract identifies one world/generation/target, grants exactly one producer, and runs a finite kernel which neither schedules nor waits for unrelated work. Pending cancellation and retirement of a running result are explicit. Result readiness is distinct from detached wrapper quiescence.

Full same-version BVH Debug state and independent leaf AABBs matched serial/parallel paths at nine sizes from zero through 32,768 leaves and 1/2/4/6 workers under successive mutations. This supports the bounded kernel, not arbitrary admission fairness, complete solver trajectory equivalence, Godot teardown or universal deadlock freedom. Serial-first kernel timings are descriptive. No target-claim patch, pool replacement or dependency upgrade is installed in production here.

If profiling later makes BVH scheduling material, the executable optimization is this restricted kernel behind existing ownership, followed by complete event/trajectory and platform requalification.

## Persistence and capture boundary

[Persistence evidence](../research/rapier-renaissance-synthesis-001/persistence-and-reconstruction.md) owns the detailed adversarial matrix.

| Contract | Authority and continuation | Refusal/limit |
| --- | --- | --- |
| CYPS2 native checkpoint | Exact native continuation within admitted native state | Live rigid masks/actors and unsupported solver state refuse; not a full Rapier checkpoint. |
| CYSD1 level/demo save | Fixed 1024-by-1024 level state and admitted zero-to-three pit bodies; reconstructs runtime physics from application values | Unsupported extent/identity/version/payload refuses. No broadphase/contact-cache serialization. |
| Workbench authored save | Authored starting state | Not a running solver replay contract. |
| StateManager apparatus | Opaque same-build solver snapshot where supported | Cross-version snapshots/custom unsupported shapes do not silently migrate. |

Application contracts own identity, authored shape/material association, transform, velocity and logical ownership where supported. Handles, islands, broadphase structures, contact manifolds, warm-start caches and worker queues are derived. Session generations fence process lifetimes; they are not persistent identity. No general joint/vehicle save schema is invented here.

Existing admitted CyberSand save bytes require **no migration for this owner prototype**. Loading reconstructs the runtime as before. A backend upgrade must requalify reconstruction semantics; pose/velocity restoration alone cannot promise exact continued contacts. Invalid or unsupported data refuses; future schema expansion needs explicit versioning/conversion.

A capture-only control exposed an existing defect: native level copying cleared a completed cellular response before the next physics turn consumed it. The candidate host fix retains response values at capture, fenced by native object/generation, bridge object, native tick and completed Rapier step. The next ordinary owner turn consumes it once; repeated saves preserve the first retained copy, and replacement/exit retires it. No response is applied early during save. The original negative matrix, focused repair results and any full final-source campaign are reported separately. An interrupted campaign is incomplete.

## Workload and programme handoff

| Workload | Owner/handoff |
| --- | --- |
| Sand, fluids, combustion, erosion, growth, displacement and tiny debris | Native cellular simulation. No rigid body per cell. |
| Coherent actors, large fragments, hulls, wheels, payloads and mechanisms | Rapier with application-owned identity, geometry, mass/inertia and lifecycle. |
| Destructible vehicles/structures, filled containers, buoyancy and terrain contact | Hybrid value coupling: native owns materials/completed response; physics applies it at its admitted step. |
| Fragment demotion | Explicit material/mass custody transfer with capacity outcome. Sleep/low velocity alone does not establish demotion correctness. |

**ObjectShard next step:** migrate one bounded coherent fragment cohort to `initialize_owned`, using stable fragment IDs and fresh generation per World/rebuild. Stage shape, mass, inertia and center-of-mass changes at the owner boundary; submit impulses and consume detached observations. Qualify stale commands, support removal, repeated fracture/rebuild, capacity release and cellular demotion accounting against existing M4 fixtures. Preserve current motion/material custody and capacity-recovery leases. The existing main-owned bridge remains valid; capacity/accounting/observer/packaging defects are not automatically fixed by a backend upgrade. This is not permission to merge #797 or finish M4 wholesale.

**Vehicle next step:** boats, tanks and flyers consume one shared identity/admission/observation/retirement interface. Extend its versioned contract for topology, joints, mass/inertia/center-of-mass changes and continuous bounded forces after mechanical qualification. Boats keep water/buoyancy material response native and coherent hull/cargo dynamics rigid. Tanks use wheel/suspension/turret constraints plus native terrain and explicit debris transfer; hundreds of track links are not assumed free. Flyers use coherent bodies with explicit changing mass, landing gear, impacts and breakup; aerodynamic laws remain application-owned. The proxies test architecture; they do not implement those programmes.

## Owner evaluation scene

The portable Windows evaluator opens `godot/rapier_synthesis.tscn` through the generated **Open Physics Workshop.cmd** entry point. It verifies the sealed manifest and every shipped input, imports the packaged project, and opens the pinned Godot 4.7 compatibility renderer at 1920-by-1080. The evaluator launches silently so physics evaluation does not depend on audio-device availability. It resolves the engine and project relative to its own location, including a freshly extracted path containing spaces; no development tools or repository checkout are required. A manifest/file refusal occurs before engine startup and names the failed item. The source-bound artifact review exercises the actual generated entry point, including negative controls and process exit status. Its receipt identifies the exact final ZIP and separates any unavailable hosted graphics from owner physical acceptance.

Six selectable real-World specimens cover bodies with native sand (1/2/3/8/32/64/256 bodies), two independently supported terrain bodies, a coherent fragment pile, eight actual pinned links, a three-body hull/wheel proxy, and release of eight actual pins into breakup. The joint and vehicle specimens provide an enlarged view drawn from detached observations. These are bounded mechanical proxies, not imports of ObjectShard or vehicle programme branches. The wheel collider is circular in Rapier; the existing cellular coupling footprint remains the admitted bounding rectangle.

Controls admit impulses and sleep/wake commands, pause/single-step, remove support, release breakup joints, replace the World and return through F2. Generation, completed physics/native tick counts, terrain-install backlog, stale refusals, sleeping bodies, capped contact reports, pin-anchor error and replacement cost are visible. Timing tails retain at most 360 samples: coupled-step work includes owner/native/diagnostic work but excludes texture refresh/rendering; frame intervals are wall time between process callbacks; publication cost is snapshot construction, not display latency. A stalled counter or pathological tail is evidence to record, not an automatic performance PASS.

**Record PASS / Record FAIL** saves a separate JSON observation under `user://rapier-synthesis-evaluation`; **Open reports** opens that directory. Each record contains package/source identity, runtime/platform/CPU/renderer, complete current body observations, counters, timing scope and the user's note. PASS requires at least 180 completed steps with no stopped diagnostic failure; terrain additionally requires support removal, and breakup requires joint release. FAIL is available immediately. These are declared observations, explicitly not automatic physical acceptance. The six records, repeated replacement/F2, process exit and owner machine inspection form the physical review.

The bounded `--rapier-synthesis-smoke` mode executes 240 coupled steps, replacement and stale-command refusal, then verifies actual launcher navigation, old-scene release and retired space-lease release. A separate real-scene regression exercises all six specimens, actual constraints, support removal, release, observation files and teardown. Runtime evidence belongs to the exact qualified source; a generated fixture or successful parse alone is not qualification. The evaluator does not add a main-menu default or change the selected architecture. Its full-cell visual projection is deliberately simple, not a rendering performance optimization.

## Platforms and promotion gates

Windows, Linux, Web compatibility and Web threaded share identity, command semantics, fixed-step laws, observation schema and reconstruction. Compatibility Web requires no pthreads. A threaded engine does not automatically enable Rapier parallelism or desktop executor topology. R03 supports one pinned source/lock/patch lineage with target feature profiles; this new owner still needs actual browser qualification.

The [workload report](../research/rapier-renaissance-synthesis-001/workloads-and-platforms.md) describes real native World plus Rapier cases: zero/one/8/32/64/256 bodies, resting fragments, native sand, an articulated chain, vehicle proxy, breakup, support removal and wider terrain. An initial 56-process Linux campaign completed with repeat trace agreement. Environment loss prevented preservation of its full raw corpus; explicitly recovered observations are not a substitute for a fresh final-source campaign.

Initial matched 256-body observations were about 5.8 ms total coupled work for the owner versus 5.4–5.6 ms for the old bridge. Bridge-only overhead was more visible due to validation/publication. The choice is justified by ownership/lifetime semantics; no speedup or owner-PC acceptance is claimed.

The owner fixture passed 78 assertions on pinned Godot 4.7 Linux and selected runtimes, including foreign-thread refusal, multiple independent Worlds, replacement, malformed/late commands, actual query-flush reentrancy, deferred retirement and terrain admission. Source-specific results and final campaign status belong to retained reports/CI artifacts. Earlier failures remain evidence.

Before promotion: complete exact-candidate Windows/Linux and documentation/provenance gates; test actual compatibility/threaded browsers; have the owner evaluate Windows 11, Ryzen 5 5600X, TITAN RTX, 1920-by-1080 and supported Godot compatibility settings. Inspect frame tails, command/publication cost, terrain changes, F2/replacement, repeated entry/exit and shutdown. Hosted/headless success does not satisfy the physical gate. **No automatic mainline merge.**
