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

Completed publication reuses the bridge’s linear/angular velocity and sleep samples taken after query flushing. It still reads every authoritative transform, including inactive bodies and poses changed by a query-flush callback, and publishes fresh detached value arrays. The production reduction removes three repeated server getter calls per body without changing observation frequency or the deep-copy boundary of `observe()`. `test_rapier_publication_frontier.gd` compares every published field with actual server state, exercises sleeping relocation and real contact-callback mutation, and verifies that returned or older observations cannot mutate later publication. Its unchanged 321-check witness passes before and after the reduction while recording two versus one dynamic refresh per turn; coupled timing remains a separate matched measurement.

The completion successor additionally captures copied value arrays at every completed
frontier and builds the ten-field-per-body `states` representation on the first
`observe()` for that frontier. Subsequent reads copy the retained representation.
No observation is read from live bodies later, and no completed step or generation
is skipped. Both ordinary and packed arrays require explicit copies: GDScript
assignment alone aliases the array. `test_rapier_observation_demand.gd` changes
actual body state and refreshes bridge caches before the first delayed read,
exercises 90 unobserved turns, command publication, mutation of returned values,
retirement with an unread snapshot and generation reuse. `observation_statistics()`
reports bounded materialization counters and the last flattening duration without
forcing a read. A benchmark of this change must include the observation cost for
its actual read cadence; moving work outside a timer is not a speed improvement.

`capture_frontier()` refuses queued commands, active steps, retirement, uninstalled/failed terrain and incomplete publication. With no host record, the result explicitly covers only the physics session. Coupled capture requires an exact host attestation containing integer `generation`, `physics_step`, `native_tick` and boolean `native_pending`, `response_pending`, `material_pending`, `replacing`; mismatched identities or any pending flag refuse. This adapter cannot inspect a native worker through a boolean: the host must derive that attestation from its actual owner boundary. The API does not serialize solver caches or change existing save bytes.

`initialize_compatibility`, `step_compatibility` and `shutdown_compatibility` delegate to the existing bridge without a second physics step. Both admission routes reserve the same exclusive scalar space lease and fresh generation. Owned/compatibility and compatibility/compatibility collisions refuse in either admission order; a refused claimant or repeated retired-owner shutdown cannot remove a successor's lease. A live owned session refuses compatibility stepping/retirement. A cleanup refusal retains the old lease until repeated shutdown closes every retained terrain resource. Plain historical base adapters do not participate in this seam and must not be attached to a leased space. Workbench integration owns the explicit opt-in selection and complete turn admission.

Compatibility cleanup retains its route flag while that lease still owns refused resources, even though initialization and all stepping authority have already closed. Clearing the flag on the first failed release prevented the explicit compatibility shutdown delegate from ever retrying. `test_rapier_compatibility_retirement.gd` retains the three failed pre-fix checks and requires actual later release, exact allocation balance, failed-claimant isolation, no hidden step and successful subsequent owned acquisition of the same space.

`PhysicalActorSession.close()` closes command authority and independently retires rig nodes. Its `retirement_custody()` value must be captured after closing and retained before the session or its viewport is freed whenever `rows().complete` is false. The custody retains the shut-down bridge and exact `World2D`; `retry()` performs only main-thread resource retirement. `rows()` retains the full allocation/release ledger, `terrain_rids` and `retained_worlds`. A host drains pending custody in its existing process path, without a second mechanical scheduler, and reports unresolved shutdown rows instead of claiming zero. Reconfiguration refuses while that session's prior retirement remains pending. `test_rapier_application_retirement.gd` exercises this through actual ordinary Workbench replacement and optional graphical review capture; its original control retired 128 unrelated bodies and 52 shapes but dropped the space beneath one refused terrain RID.

The actual Workbench retirement fixture also rejects three fully prepared private physical candidates before native admission. It requires the existing playable owner and its epoch to survive, candidate nodes to retire independently, exact pending World/resource rows to remain, and the existing Main process to complete release. The focused `test_rapier_shared_space_retirement.gd` uses a direct physical session and an unrelated live body in one World. It checks actual motion under active integration, no motion while paused, and unchanged space activation through refused, successful and repeated cleanup. Restoring the discarded cleanup-time space deactivation fails both the activation and actual-motion witnesses.

A provisional `PreparedPhysicalSession` also retains its session custody before an internal capture/preparation refusal frees the scene graph. After `prepare()` fails, the host calls `close()` and retains `retirement_custody()` if its rows remain incomplete; the candidate cannot prepare again while old raw resources remain. This earlier failure frontier precedes assignment of Main’s pending candidate. `test_rapier_preparation_retirement.gd` exercises the actual ordinary Workbench failure branch with a refused detached sample and one refused terrain RID, followed by independent Main cleanup and a successful ordinary replacement.

Adapter initialization preserves pre-existing authoritative sleeping state after registering friction/CCD policy; it does not run a warm-up step. Terrain replacement allocates the changed shape set before detaching prior shapes. A partial shape/body allocation refuses while retaining old geometry, pending installation and any queued command. The caller can retry the same packet. Invalid rectangle dimensions and packets above 32,768 rectangles refuse. Exact unchanged rectangle identities remain reusable.

`terrain_resource_accounting()` reports allocation and release-call counts, remaining registered resources, and unresolved per-resource release refusals. Release processing continues independently; repeated shutdown retries unresolved resources, and their presence prevents reinitialization. The executable refusal fixture demonstrates this contract without hiding failed resources. These records describe adapter custody and release calls; backend memory reclamation is a separate external measurement.

Focused actual-engine regression is `godot/tests/test_rapier_production_ownership.gd`; it covers sleeping acquisition, compatibility exclusivity, observational preflight, pending native/command capture refusal, staged allocation recovery, exact physical impulse delivery after recovery, the rectangle cap and independent cleanup. Fresh source/platform receipts, the selected repaired backend and full application admission remain separate qualification gates. Original synthesis results below retain their original source scope.

Workbench snapshot serials identify mailbox publications. A later paused material refresh can repeat the exact native response under a newer serial without another native tick or another physical application. `test_workbench_physics_publication.gd` therefore joins bounded actual step/application receipts to the exact immutable response and its World generation/revision, owner epoch, material tick, native completion time, body sample and terrain revision. It still requires exactly one real accepted response with the existing one-step age bound. A deterministic real paused-refresh control retains the serial-only false negative, while detached omission, duplicate, changed-owner and changed-payload controls challenge the source join. This apparatus correction changes no production publication or scheduling behavior.

## Native application-point reaction

The production candidate retains each displaced cell's reaction point and each material/body boundary face point in `CyberNativeCellWorld::record_impulse_at`. Inputs are absolute native-cell coordinates and linear impulse in the existing coupling units: authored body mass times cells per second. One native cell maps to one Godot 2D length unit; angular impulse consequently uses authored mass times cells squared per second. These are game units, not an SI calibration. The accumulator stores angular impulse about the sampled occupancy-proxy centre; Workbench rebases that moment once to the coherent body's sampled centre of mass. This applies to ordinary single rectangles as well as compound occupancy. The optional stylized Water spray launch reaction uses its source-cell point through the same function.

Previously the linear reaction survived while the per-cell moment was lost. One off-centre partial Water cell produced a nonzero linear response with zero angular response on a single rectangular body. The actual-engine regression `test_rapier_native_application_points.gd` retains the selected native library as a negative source/runtime control and exercises the corrected native packet through real Workbench admission and Rapier integration. It includes centred, mirrored and quarter-turned bodies, displacement and boundary pressure, exact native quantity/state-byte/storage-temperature readback, duplicate response refusal, and deliberate missing/reversed angular delivery. It is an extracted consumer fixture, not full boat/tank/flyer integration.

Existing linear reaction magnitudes and the 3-unit legacy reaction cap remain. Intermediate clipping scales both parts of the accumulated wrench together. Final coherent-body clipping also bounds angular impulse divided by the existing hull radius, so a large opposing-force couple cannot evade the cap through a small net force. Ordinary aggregate contact observations that do not carry a point remain located at their proxy centre; ballistic droplet impact accumulation still lacks an exact point moment. The older rectangular-demo wire remains linear-only. Those limits are explicit and are not generalized angular-contact qualification.

Native cell relocation still uses `World::relocate_stored_cell`; this change neither copies cells into the mechanical owner nor changes temperature, state bytes, quantity ledgers, save schemas or thermal laws. It improves the application of the existing approximate displacement/pressure reaction. That reaction is not an exact reciprocal momentum or energy exchange with the cellular simulation. Exact material accounting must not be read as mechanical energy conservation.

Rig collision rectangles remain authored relative to the body origin. `WorkbenchBridge.pack_sample` converts their centres to offsets from the authoritative local COM, while publishing each proxy centre and COM as world points. Native admission verifies that rotation plus this COM-relative offset reconstructs each proxy point. Compound occupancy rectangles need not have their area centroid at an explicitly authored COM: the coherent body owns mass and inertia independently of those occupancy shapes. Per-shape finite bounds, non-overlap, the 128-unit aggregate envelope, common COM/kinematics and immutable admitted geometry remain enforced. A live COM or shape change requires a prepared owner/World replacement. Ordinary zero-COM packets retain their geometry values. `test_rapier_native_geometry_admission.gd` covers single, symmetric and asymmetric compounds, multiple coherent owners, rotated/nonzero COM, invalid geometry/identity controls and recovery after refused mutation; actual native-to-Rapier angular delivery is qualified separately.

Each sampled body record also carries its authoritative `local_com` vector, bounded to 128 native-cell units on each axis. Older packets that omit it retain the zero-COM contract. Native admission checks its type, finiteness, bounds and immutability for the admitted roster. World preparation derives the actual body origin from the world COM and rotated local offset, retaining the existing comparison against the separate physical pose receipt. The prepared mechanical-input digest uses `cybersand-workbench-physical-input-v2` and binds that offset. The worker's completed native display publication rebases COM-relative proxy geometry to the body origin and verifies the sampled COM separately; a render pose remains an observation and cannot grant mechanical authority. These are transient admission/publication values, not a change to existing CYPS/CYSD1 save formats.

The native prepared-origin comparison retains its four-float32-epsilon representation bound and scales it by the sampled COM, local offset and physical origin operands. Scaling only by a small reconstructed origin incorrectly refused valid large-offset cancellation: three of thirty actual preparations near the supported COM bounds reproduced that refusal. `test_rapier_native_origin_precision.gd` preserves those cases and shifted-origin negative controls. Rotation, mass and velocity checks retain their existing independent comparisons; this representation bound permits no physical step, native mutation or trajectory error.

Each completed native body response independently reports its admitted `local_com`. The worker requires exact agreement with the consumed member before granting display provenance. World COM and proxy points alone cannot certify body origin: compensating changes to claimed origin and local COM can preserve both world-space witnesses. The independent consumed-origin control reproduced twelve false publications before this binding. A legacy omitted local COM is still zero; a missing completed local-COM witness cannot certify a nonzero custom-COM origin.

`test_rapier_native_replacement.gd` is an extracted shared lifecycle contract for downstream coherent applications. It prepares single, compound and fragment cohorts in separate inactive spaces and replaces their admitted native roster through the existing cell-retaining World transaction. Every replacement checks exact material IDs, partial Water quantities, state bytes and stored temperature bytes, then exercises actual native response delivery and one completed Rapier step. Invalid geometry/origin/COM, stale source revisions, retired or duplicate preparation tokens and stale/duplicate response packets refuse without destroying the current owners. Pending native material preparation and retained responses refuse full owned capture. The fixture invokes the production native publication collector on a worker thread with positive and deliberately mismatched origin/COM/proxy controls; ordinary application scheduler execution remains a separate gate. Its temperature seed is ambient, and this retained-cell reset starts a fresh native clock: it does not establish thermal-law correctness, full coupled continuity or ObjectShard/vehicle feature integration. Geometry, mass-property or membership changes need fresh native admission; downstream feature owners still provide their material ledger and authored mechanical replacement state.

## Bounded semantic replacement

`godot/scripts/rapier_semantic_reconstruction.gd` is a reusable preparation and replacement helper over the same owned session. It owns the assembly it creates; it does not infer arbitrary pre-existing scene topology. Its explicit value schema supports stable body IDs, authored orthonormal rest/current transforms, linear/angular velocity, positive authored mass/inertia and custom centre of mass, sleep eligibility/state, collision filters, friction/damping/gravity, rectangle/circle compounds, pins with limit/motor settings, and damped springs. Limits are 256 bodies, 1,024 shapes and 512 joints. Unsupported geometry, joints, missing or duplicated IDs, stale references, nonfinite values, scaled transforms and incompatible static/sleeping motion refuse before allocation.

`stage(tree, snapshot)` prepares a private inactive World and viewport, constructs constraints from their authored rest transforms, restores current public motion, acquires a fresh owned generation and verifies the result. It executes zero physics steps and does not replace an existing World. An allocation refusal retires prepared resources through the same accounted deletion boundary as ordinary retirement. `activate(previous, live_host_boundary)` checks both the prepared candidate and a fresh capture of the previous owner before switching; complete snapshot equality detects same-step edits as well as changed generation/step. A failed activation preserves the previous playable owner. A successful activation makes the new owner available before retiring the old one and returns the previous retirement receipt.

Prepared position, velocity, angular velocity and semantic orientation are checked within two float32 ULPs for engine/backend representation. Rotation is compared by angle, retaining the existing orthonormal-basis admission bound. A real 91-step motor fixture reproduced a raw-basis normalization difference of about 5.87e-7 while both angles and origins were identical; testing every sine/cosine component as persistent solver state falsely refused that valid reconstruction. Meaningful same-step rotation still refuses against the complete old capture witness. These are representation checks, not permitted continued-trajectory errors.

`stage_transaction(tree, expected_capture_state, replacement_state)` separately admits bounded authored structural changes. Both value records are validated before allocation; replacement must name the same source generation, completed step and fixed delta. The old completed witness is retained independently from the new body/shape/joint description. `activate(previous, host_boundary)` requires that previous owner and checks its complete fresh capture against the old witness, including same-step edits and pending work. Ordinary `stage` reconstruction retains its complete equality requirement. A structural receipt identifies added, removed and changed logical body/joint IDs, and the successful replacement obtains a fresh generation. Stale commands cannot reach a reused logical ID.

This transaction supports the helper's existing rectangle/circle geometry, authored mass/inertia/COM, sleep settings, supported pin/spring constraints and motor parameters. It uses private preparation rather than piecemeal edits to a live mechanism. The application must supply its intended new mass, velocities and material ownership; this mechanical transaction neither invents a fragmentation law nor certifies native quantity, momentum or energy conservation. `test_rapier_structural_transactions.gd` checks a specifically authored momentum-preserving split, actual changed collider and first-input response, body removal, pin-to-spring replacement and actual restoring force, joint retirement and free continuation, stale/malformed input, partial allocation, pending commands and exact final resource rows.

`submit_commands`, `advance`, `observe`, `capture` and `retire` use the existing session boundary. Inactive candidates cannot step or receive commands through this interface. Capture refuses pending commands/material/native response work, mismatched host frontiers and unregistered configuration drift. Contact friction and bounce are checked for fixed and dynamic bodies alike; ignoring fixed-body drift would reconstruct stale terrain or anchor contact properties. Snapshots contain detached values; no RIDs, nodes or solver caches are serialized. Captured generation/step identify a particular owner lifetime; a reconstructed owner starts a fresh generation and zero newly executed steps while retaining the source identity in its preparation receipt.

Retirement immediately closes command/step/capture authority, shuts down the owner, deactivates its space and releases raw joints. The private viewport subtree is queued for Godot's safe deletion boundary, including when a caller retires from `_exit_tree` while its common parent is busy removing children. Stored descriptions and live references are cleared; scalar instance IDs retain exact pending node accounting. `resources().retired` records closed authority, while `retirement_complete` and `retire().complete` require actual node destruction. Counts remain nonzero until that boundary. Repeating `retire()` refreshes the receipt; callers requiring final rows must allow a process-frame deletion boundary and require complete zero body/joint/viewport counts. This wait performs no manual physics integration and does not establish backend allocator reclamation.

The same final rows also require `terrain_rids == 0` and `retained_worlds == 0`, including the bridge's default raw terrain body even when no terrain shapes were installed. If a per-resource release refuses, the semantic helper retains its shut-down owner, old space lease and exact `World2D` resource for retry while independently retiring joints and scene nodes. The physics space therefore outlives every retained raw body, even after its viewport is deleted. Later `retire()` calls retry that raw cleanup before releasing the World and preserve cumulative release failures and exact allocation/release counts. The resource completion flag cannot become true merely because deferred scene deletion finished. `test_rapier_semantic_cleanup.gd` retains the reproduced false-completion and premature-space-retirement controls and exercises independent cleanup, continued capture/step refusal, actual body-to-space membership after viewport deletion, real retry and idempotent final accounting. Engine diagnostics remain qualification failures even when scalar final rows close.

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

`submit_commands({generation, sequence, target_step, commands})` admits the strict next sequence for the exact next fixed step. The seven supported operation kinds below have exact schemas, logical IDs and finite bounded components. The whole batch is validated and copied before changing authority. Malformed values/fields, stale generations, wrong steps, repeated/out-of-order sequences and a full queue refuse with reasons. One bounded batch of at most 4,096 records is queued; admission does not mutate bodies. This is a main-thread API, not an implicit cross-thread queue.

Every command has `kind` and integer `body_id`; the following fields are additionally required, including zero-valued fields. One native cell is one Godot 2D length unit. Mass is the authored game mass, time is seconds, and angles are radians.

| `kind` | Additional value fields | Mechanical meaning and units |
| --- | --- | --- |
| `impulse` | `impulse: Vector2`, `torque: number` | Central linear impulse (mass × length / time), plus angular impulse (mass × length² / time). The historical field name `torque` here denotes an impulse. |
| `impulse_at` | `impulse: Vector2`, `offset: Vector2` | Linear impulse at a world-axis offset from body origin; offset is length, never an absolute point or COM-relative vector. |
| `force` | `force: Vector2`, `torque: number` | Central force (mass × length / time²) and torque (mass × length² / time²), retained for one admitted fixed integration. |
| `force_at` | `force: Vector2`, `offset: Vector2` | One-step force at the same body-origin/world-axis offset convention. |
| `torque` | `torque: number` | One-step torque; this is not an angular impulse. |
| `velocity` | `linear: Vector2`, `angular: number` | Explicit length/time and radians/time replacement, followed by wake. |
| `sleep` | `sleeping: bool` | Explicit sleep/wake request; actual state and response still require observation. |

There is no queued body-creation, shape-edit, joint-edit or generic actuator operation in this schema. Those changes use the bounded semantic replacement helper where its supported assembly contract applies; existing actor controllers remain inside the ordinary Main-owned turn. `PhysicalActorSession.advance(delta)` prepares actor work, while `CyberRapierOwnedSession.advance()` performs physical integration. A consumer must not call the latter and then call the bridge's `step()` for the same turn.

`advance()` applies an admitted batch once, steps the accepted bridge once, then publishes detached values. It refuses before applying commands while terrain installation is incomplete; the owner drains a bounded install budget and retries with commands retained. Reentrant admission/advance during query flush refuses. A callback requesting shutdown causes retirement after the backend returns, never RID destruction inside an active step.

`observe()` returns a copied record: schema, generation, completed step, retired flag, IDs, fixed delta, applied sequence and ten values per body (x/y, angle, vx/vy, angular velocity, mass, width/height, sleep). Reading does not step or spend a native sample. No RIDs or scene objects cross the boundary. These are solver observations, not ownership of native cells/authored geometry.

`shutdown()` explicitly cancels queued work and releases the lease when its raw resources retire; a cleanup refusal retains that old lease for retry. The caller owns scene body nodes. Removed/moved membership causes refusal/retirement. Inheritance still exposes trusted owner-only legacy bridge APIs: the new value boundary is not a sealed thread-access wrapper around every inherited method. Composition can close that surface when consumers migrate.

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

## Contact observations and completed impulse accounting

The selected addon exposes `RapierPhysicsServer2D.body_get_total_contact_impulse`,
`bodies_get_contact_impulse`, `body_get_max_contact_impulse` and
`body_get_total_friction_impulse`. These read the final narrow-phase solver
manifolds; they are not an admitted ledger of every impulse delivered during a
completed step containing CCD substeps. The `contact_impulse_frontier` reduction
at apparatus commit `7ba8200d3b50306b4216ee49c7f109620588f4f5` preserves four
aggregate/pair failures on the selected production Linux runtime from
`8ff43e35fb03c53ec469dced2e7cd9b66a006e41`. A gravity/friction-free box striking
a fixed wall at 12,000 length units per second changes momentum by 12,000 or
24,000 mass-length units per second for masses one and two, while both getters
miss that completed-step change. Matched 120-unit-per-second controls pass.
Changing reported-contact capacity from zero to 32 leaves the physical and
aggregate traces identical; reporting does not repair the aggregate contract.

Current production consumers do not call these four getters. The owned
publication contains authoritative pose, velocity, mass, dimensions and sleep
state. `WorkbenchBridge.pack_sample` samples those body properties and authored
COM/geometry; `apply_packet` consumes independently computed native World
reactions. Native `transient_contact_impulse_x/y` belong to the cellular
occupancy/contact accumulator and are not the similarly named Rapier getter.
Physical actor support sensing reads capped contact counts, collider identities,
normals and positions; the workshop displays capped contact counts. The
adversarial machinery diagnostic's `_pair_impulses()` does call the pair getter,
so those diagnostic values cannot independently certify completed CCD impulse
delivery. The source audit covers the combined production tree, not unmerged
application branches.

ObjectShard collision damage, articulated load limits, vehicle impact damage
and future branch stress must therefore qualify their own completed-step load
observation before adopting these APIs. Do not interpret a zero aggregate as
absence of impact, use it as a complete momentum ledger, or add a reported
collision impulse to the native response: authoritative physical motion already
includes collision resolution. The reporting-enabled reduced fixture retains
the expected **per-contact impulse magnitude**, but does not establish vector
sign, reciprocal vector sums, arbitrary multi-contact completeness or uncapped
coverage. Its isolated momentum witness is valid because no other force, joint,
gravity or velocity edit acts during the measured step; the same subtraction
cannot attribute individual contacts in an ordinary driven assembly.

Keep contact reporting bounded and enabled only for a consumer that needs it.
A complete CCD-substep aggregate contract requires a separately qualified
backend observation correction and an exact runtime identity. This limitation
does not authorize another physics step, a reporting-wide performance policy,
or a change to native matter ownership.

## Workload and programme handoff

| Workload | Owner/handoff |
| --- | --- |
| Sand, fluids, combustion, erosion, growth, displacement and tiny debris | Native cellular simulation. No rigid body per cell. |
| Coherent actors, large fragments, hulls, wheels, payloads and mechanisms | Rapier with application-owned identity, geometry, mass/inertia and lifecycle. |
| Destructible vehicles/structures, filled containers, buoyancy and terrain contact | Hybrid value coupling: native owns materials/completed response; physics applies it at its admitted step. |
| Fragment demotion | Explicit material/mass custody transfer with capacity outcome. Sleep/low velocity alone does not establish demotion correctness. |

Adopt the shared boundary through these concrete seams:

1. Select one physical owner. Ordinary Workbench uses `production_owned_requested` through `PhysicalActorSession.configure` when launched with `--rapier-production-owned`; the explicit compatibility route remains the default. Direct consumers use `initialize_owned` with application-stable logical IDs. A World/rebuild receives a fresh generation, and old commands are refused even when logical IDs recur.
2. Admit the whole coupled turn before applying a native response or actor input. Use the read-only `can_advance()` result, execute one physical step, verify actual manual-step completion, then call the application's completion/publication path. `submit_commands` acceptance and `command_status` dispatch are not mechanical-effect receipts. Application tests still require actual linear/angular response and contact or material outcomes.
3. Keep native identity distinct from physical identity. `WorkbenchBridge.configure_instances`, `actor_body_index`, `actor_body_count`, `proxy_for_body` and `actor_proxy_range` map logical actors, articulated body parts and occupancy proxies. Compound proxies do not each own another mass or inertia. Workbench's default owned body IDs are sequential physical slots; an authored actor instance ID or native proxy ID is not interchangeable with that command identity.
4. Retain shutdown custody until strict rows close. Capture `PhysicalActorSession.retirement_custody()` or `PreparedPhysicalSession.retirement_custody()` after close, including failed preparation before pending admission. Retry through the host's existing process path, preserve the dependent World, and require exact final resources. Cleanup grants no authority to change a shared space's integration policy.

For native exchange, `WorkbenchBridge.pack_sample(drives)` supplies detached body-origin display poses, authoritative `local_com`, COM-relative occupancy geometry, world proxy centres and world COM. The native owner calls `CyberNativeCellWorld.prepare_workbench_coupling(...)` and reads `workbench_coupling_results()` on its own thread between ticks. Main applies the complete validated result through `WorkbenchBridge.apply_packet(snapshot_serial, packet)` and retains `last_application` for per-body accepted/refused outcomes. The current bridge admits at most one-step-old samples and limits corner travel to 0.5 cell; fast motion beyond that native-response bound must be refused or prepared afresh, not silently relabeled as valid contact. Rapier CCD and this response-freshness bound are different contracts.

Ship the matching native and GDScript changes together for custom COM. The body's `local_com`, immutable geometry and mass properties must match the admitted native roster. Completed native rows independently bind `local_com`; the worker also checks the exact consumed origin/COM/proxy relationship before display publication. Ordinary omitted `local_com` means zero. Geometry, mass/COM or body-membership changes require fresh prepared native admission. The existing `CyberDemoBridge.prepare_liquid_world` / `commit_liquid_world` / `discard_liquid_world` transaction, with `workbench_retain_cells`, provides the tested cell-retaining roster replacement: stale source or consumed/discarded tokens refuse. It resets the native clock and is not a full coupled-world checkpoint.

`rapier_semantic_reconstruction.gd.stage_transaction(tree, old_capture_state, replacement_state)` prepares rectangle/circle body assemblies and pin/damped-spring constraints. `activate(previous, live_host_boundary)` compares a fresh complete old witness before activation; it refuses a changed same-step pose, velocity, configuration or pending frontier. It supports added/removed bodies, collider replacement, pin motor/limit configuration, pin-to-spring replacement and joint removal within its authored schema. It does not adopt arbitrary existing scene graphs, serialize solver caches, implement a general winch/prismatic-joint persistence API, or transfer native matter. The downstream application supplies new mass/inertia/COM, velocities, topology and its exact source/destination material ledger. Reuse Main's prepared native/physical protocol for coupled replacement; two independent successful method calls do not establish an atomic coupled replacement. A semantic-only reconstruction must be presented as such; any pending native/material response makes full coupled capture refuse.

Capacity contracts are separate: Workbench defaults to eight logical actors and 64 bodies/proxies, its authored ceiling is 4,096 with at most eight parts per actor and eight occupancy rectangles per body, and the semantic helper admits 256 bodies, 1,024 shapes and 512 joints. Terrain retains the 32,768-rectangle cap. These are admission bounds, not a universal useful performance population.

| Programme | Immediate shared adoption | Downstream obligation and current limit |
| --- | --- | --- |
| ObjectShard M4 convergence | Stable fragment IDs, fresh generation after rebuild, structural replacement for supported geometry, native retained-cell admission, exact retirement custody. Reuse `test_rapier_native_replacement.gd` and structural/refusal fixtures. | Preserve the M4 material/capacity recovery ledger, real obstruction/support-removal and breakup controls. No Structures default change or wholesale #797/#851/#852 merge; no generic demotion transaction is supplied here. |
| Pixelboats | `force_at` for offset buoyancy/drag inputs, actual angular response, admitted Water packet application and cargo-driven mass/COM reconstruction. | Hydrodynamic laws and loading/unloading ownership remain the boat's responsibility. Native reaction caps and approximate reciprocal exchange remain explicit; exact material retention does not prove energy conservation. |
| PixelTanks | Body/proxy mapping for wheels and compound hulls; pins/springs where supported; fresh occupancy/native admission after geometry changes. | Supply traction, suspension and terrain-work laws plus real material debit/credit receipts. Contact-footprint freshness and actuator load must be qualified; no cheap unbounded track-link population is promised. |
| PixelFlyers | Application-point force/impulse semantics, authored mass/inertia/COM after damage, fresh fragment generations and independent cleanup. | Aerodynamic/stall/control laws and fragment momentum assignments remain application-owned. Thin-wall/high-relative-speed CCD failures need the backend failure ledger; a fixed-target result is not universal aircraft CCD qualification. |
| Megaflora mechanical coupling | Keep cellular growth native; admit selected coherent branches through bounded mechanical ownership and explicit structural transactions. | Branch stress, growth-to-rigid custody, rooting/contact response and thermal exchange are future application work. Large native-world proxy results are not an integrated mechanical vegetation application. |
| Thermal Renaissance | Preserve stored temperature and supported state bytes through native relocation and retained-cell World replacement. | Define heat/material exchange and reciprocal energy accounting separately. Ambient-seeded replacement fixtures do not establish thermal-law accuracy or coupled thermodynamic conservation. |
| Mainline performance convergence | Compare exact owned/compatibility source and runtime identities, native/bridge/publication costs and full latency distributions. | Preserve adverse Linux repeats and workload envelope limits. The publication reduction removes redundant reads while retaining every completed observation; report measured timing separately from that causal work reduction. |
| Web Renaissance | Keep main-thread Godot ownership, copied command/observation values, separate target worker capabilities and existing save schemas. | Build the selected native/Rapier sources for the browser target and execute its actual compatibility/threaded gates. Desktop pools, hosted Windows/Linux success and a Web build alone do not qualify browser execution. |

## Owner evaluation scene

The portable Windows evaluator opens `godot/rapier_synthesis.tscn` through the generated **Open Physics Workshop.cmd** entry point. It verifies the sealed manifest and every shipped input, imports the packaged project, and opens the pinned Godot 4.7 compatibility renderer at 1920-by-1080. The evaluator launches silently so physics evaluation does not depend on audio-device availability. It resolves the engine and project relative to its own location, including a freshly extracted path containing spaces; no development tools or repository checkout are required. A manifest/file refusal occurs before engine startup and names the failed item. The source-bound artifact review exercises the actual generated entry point, including negative controls and process exit status. Its receipt identifies the exact final ZIP and separates any unavailable hosted graphics from owner physical acceptance.

Six selectable real-World specimens cover bodies with native sand (1/2/3/6/8/12/32/64/128/256 bodies), two independently supported terrain bodies, a coherent fragment pile, eight actual pinned links, a three-body hull/wheel proxy, and release of eight actual pins into breakup. The joint and vehicle specimens provide an enlarged view drawn from detached observations. These are bounded mechanical proxies, not imports of ObjectShard or vehicle programme branches. The wheel collider is circular in Rapier; the existing cellular coupling footprint remains the admitted bounding rectangle.

Controls admit impulses and sleep/wake commands, pause/single-step, remove support, release breakup joints, replace the World and return through F2. Generation, completed physics/native tick counts, terrain-install backlog, stale refusals, sleeping bodies, capped contact reports, pin-anchor error and replacement cost are visible. Timing tails retain at most 360 samples: coupled-step work includes owner/native/diagnostic work but excludes texture refresh/rendering; frame intervals are wall time between process callbacks; publication cost is snapshot construction, not display latency. A stalled counter or pathological tail is evidence to record, not an automatic performance PASS.

Both evaluator scenes retain an owner and its exact `World2D` when a raw-resource release refuses. The synthesis scene reuses `PhysicalActorSession.RetirementCustody`; the mechanical bench adapts its retired semantic candidate to the same `retry()`/`rows()` protocol. Existing scene callbacks retry cleanup without stepping physics. Navigation hands pending value custody to the next Main or workshop through the existing SceneTree metadata boundary, and records nonzero pending rows instead of claiming final retirement. `retirement_rows()` exposes that state, and the synthesis scene refuses a PASS observation while prior cleanup remains incomplete. The [actual-scene refusal fixture](../../godot/tests/test_rapier_evaluator_retirement.gd) checks replacement, reconstruction, structural split, both workshop handoff directions, independent cleanup, retained live spaces and exact final resources. Ordinary successful scene teardown remains covered by the unchanged evaluator fixtures.

**Record PASS / Record FAIL** saves a separate JSON observation under `user://rapier-synthesis-evaluation`; **Open reports** opens that directory. Each record contains package/source identity, runtime/platform/CPU/renderer, complete current body observations, counters, timing scope and the user's note. PASS requires at least 180 completed steps with no stopped diagnostic failure; terrain additionally requires support removal, and breakup requires joint release. FAIL is available immediately. These are declared observations, explicitly not automatic physical acceptance. The six records, repeated replacement/F2, process exit and owner machine inspection form the physical review.

The bounded `--rapier-synthesis-smoke` mode executes 240 coupled steps, replacement and stale-command refusal, then verifies actual launcher navigation, old-scene release and retired space-lease release. A separate real-scene regression exercises all six specimens, actual constraints, support removal, release, observation files and teardown. Runtime evidence belongs to the exact qualified source; a generated fixture or successful parse alone is not qualification. The evaluator does not add a main-menu default or change the selected architecture. Its full-cell visual projection is deliberately simple, not a rendering performance optimization.

## Platforms and promotion gates

Windows, Linux, Web compatibility and Web threaded share identity, command semantics, fixed-step laws, observation schema and reconstruction. Compatibility Web requires no pthreads. A threaded engine does not automatically enable Rapier parallelism or desktop executor topology. R03 supports one pinned source/lock/patch lineage with target feature profiles; this new owner still needs actual browser qualification.

The [workload report](../research/rapier-renaissance-synthesis-001/workloads-and-platforms.md) describes real native World plus Rapier cases: zero/one/8/32/64/256 bodies, resting fragments, native sand, an articulated chain, vehicle proxy, breakup, support removal and wider terrain. An initial 56-process Linux campaign completed with repeat trace agreement. Environment loss prevented preservation of its full raw corpus; explicitly recovered observations are not a substitute for a fresh final-source campaign.

Initial matched 256-body observations were about 5.8 ms total coupled work for the owner versus 5.4–5.6 ms for the old bridge. Bridge-only overhead was more visible due to validation/publication. The choice is justified by ownership/lifetime semantics; no speedup or owner-PC acceptance is claimed.

The owner fixture passed 78 assertions on pinned Godot 4.7 Linux and selected runtimes, including foreign-thread refusal, multiple independent Worlds, replacement, malformed/late commands, actual query-flush reentrancy, deferred retirement and terrain admission. Source-specific results and final campaign status belong to retained reports/CI artifacts. Earlier failures remain evidence.

Before promotion: complete exact-candidate Windows/Linux and documentation/provenance gates; test actual compatibility/threaded browsers; have the owner evaluate Windows 11, Ryzen 5 5600X, TITAN RTX, 1920-by-1080 and supported Godot compatibility settings. Inspect frame tails, command/publication cost, terrain changes, F2/replacement, repeated entry/exit and shutdown. Hosted/headless success does not satisfy the physical gate. **No automatic mainline merge.**
