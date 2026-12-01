---
title: Rapier backend forensics — versions, API migration and state boundaries
status: Current
document-kind: research
scope: Branch-local source investigation and bounded raw-core experiments for RAPIER-BACKEND-FORENSICS-001; Research/Draft-HOLD, not production or physical acceptance
canonical-for: [rapier-backend-forensics-version-api]
last-reviewed: 2026-12-01
related-documents: [README.md]
---

# Rapier versions, API migration and state boundaries

**The next upstream candidate to investigate is Godot Rapier 0.36.1 with Rapier
0.36.1 and Parry 0.31.1. This is a migration target, not a recommendation to replace
CyberSand's selected repaired 0.35.2 addon immediately.** The synthesis owner has
selected the existing backend while the newer compound-removal regression and
other qualification questions remain open. The experiments here expose another
specific boundary: a 0.36.1 zero-time step can leave the BVH outside serialized
world state, so snapshotting at that point loses the query tree on restore.

Full snapshots after an ordinary positive-time step did reproduce 240 subsequent
steps exactly in both tested core versions. Rebuilding the same visible bodies and
joint preserved the initial body values, but diverged from the original on the
first subsequent step. A separate 0.35.1 counterexample now qualifies the capture
boundary: moving a fixed wall during a CCD-disabled positive step leaves a stale
live CCD cache. Restoring the snapshot reconstructs that cache and corrects the
next sweep, so it differs from the uninterrupted original despite identical
serialized capture bytes. These are different persistence contracts. This dossier
supplies evidence to RAPIER-RENAISSANCE-SYNTHESIS-001; it does not add a CyberSand
bridge or select a competing ownership model.

A separate feature-profile campaign exchanged completed snapshots between
sequential and parallel builds configured with one or four workers. All eighteen
same-version replays matched the initial state and every one of 240 subsequent
body and serialized-world frames. That bounded interchange was observed in both
the selected core 0.35.1 and candidate core 0.36.1; it does not require a version
upgrade. The experiment ran natively on Linux and does not establish actual
native/WASM snapshot exchange.

## Contents

- [Version identities](#version-identities) — distinguish the addon, core crate, dependency lock and selected binaries.
- [Concrete migration map](#concrete-migration-map) — source changes and the required caller adaptations.
- [Inherited assumptions](#inherited-assumptions) — capabilities already present in the current core and missed adapter APIs.
- [Serialization boundaries](#serialization-boundaries) — persistent data, omitted execution state and custom extension limits.
- [Executable evidence](#executable-evidence) — completed comparisons, negative results and exact scope.
- [Provenance and reproduction](#provenance-and-reproduction) — reproducible fixtures, archive identities and interrupted attempts.
- [Migration gates for synthesis](#migration-gates-for-synthesis) — remaining version decisions and evidence needed before promotion.

## Version identities

CyberSand's accepted-main intake is
`2e8d81dd9510657e537e52a6e9e493e9576bf89c`. Its
[runtime lock](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/third_party/rapier2d.lock.json)
selects the Godot Rapier **v0.35.2 addon**. The separate
[build lock](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/third_party/rapier-bvh-build.lock.json)
pins **Rapier 0.35.1**, Rust 1.98.0, the exact addon source and the cooperative
deferred-BVH join patch. Windows/Linux x86_64 select the repaired binaries; the
original Web artifacts remain separately identified. Calling this simply
"Rapier 0.35.2" obscures the core version and repair status.

The addon release tags' actual `Cargo.lock` files give this progression:

| Addon release | Immutable addon commit | Locked Rapier2D | Locked Parry2D | Locked Salva2D | Locked Godot Rust |
|---|---|---|---|---|---|
| 0.35.2, current base | `172c66f5a88bf1164c2b8cf2d775ed889edefd75` | 0.35.1 | 0.30.2 | 0.10.0 | 0.5.5 |
| 0.35.3 | `d6f7a3faccc9c1adbc43ff197d38277084a0db93` | 0.35.1 | 0.30.2 | 0.10.0 | 0.5.5 |
| 0.35.4 | `c593136428e5aa6c37d2141ed2f0db8ab50848fc` | 0.35.1 | 0.30.2 | 0.10.0 | 0.5.5 |
| 0.36.0 | `ea14c11668ded37953610c1e48cbda135785a9c9` | 0.36.0 | 0.31.1 | 0.10.0 | 0.5.5 |
| 0.36.1, latest observed stable addon | `7bd25b62de20078419f059e6a157df5ded350902` | 0.36.1 | 0.31.1 | 0.11.0 | 0.5.5 |

Sources: the five commits' `Cargo.lock` files in
[Godot Rapier](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/Cargo.lock),
read locally at each tag; the
[0.36.1 release](https://github.com/appsinacup/godot-rapier-physics/releases/tag/v0.36.1)
was published on 20 November 2026. The addon range contains 33 commits. **Upgrading
only to addon 0.35.3 or 0.35.4 does not, under those original locks, acquire core
Rapier 0.35.2/0.35.3 fixes.** Unlocked dependency resolution is a different input.

The core's independently versioned tags are:

| Core version | Tag commit | Relevant change |
|---|---|---|
| 0.35.1 | `3e12c2679cb1940a876bde93af9cec0cf2f57944` | Selected addon's core baseline |
| 0.35.2 | `f644d9848b458a3af5885c04acd72d0ef6ce6148` | Contact-force impulse accounting; multibody compliance, Jacobian-row and near-singular mass fixes |
| 0.35.3 | `b82079ac41310a8af438af95b49b8fa551ce650f` | Multibody dry-friction / MJCF friction-loss implementation |
| 0.36.0 | `b716d375efc0201003f0cd9ef7168eee0b62c177` | Soft-body integration/API changes; CCD cache changes and zero-time early return; Parry 0.31 migration |
| 0.36.1 | `3406750a38286a0d3c7d0f4be2f9d53153e81d90` | Public narrow-phase dispatcher setter and further Python multibody exposure |

There are 19 core commits between 0.35.1 and 0.36.1. The source
[changelog](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/CHANGELOG.md)
helps locate changes, but source differences are the authority here. For example,
the useful dispatcher setter is visible in
[commit 0867d42](https://github.com/dimforge/rapier/commit/0867d42eb95de8486a8b54c266aa44184e7c3bf3)
and is not called out in the short 0.36.1 changelog entry. The tag commit's timestamp
is 6 October; the changelog's 0.36.1 heading says 4 October. The immutable commit
and package checksum identify the inspected inputs.

## Concrete migration map

| Area | Verified source change after core 0.35.1 | Consequence for an integration |
|---|---|---|
| Main step and removals | `PhysicsPipeline::step`, `RigidBodySet::remove`, `ColliderSet::remove`, direct CCD and debug render calls acquire soft-body state | Own an empty `SoftBodySet` even in a rigid-only low-level caller; update every lifecycle call together. The shared fixture compiles both raw step signatures. |
| Contact storage | `ContactPair` now distinguishes rigid and soft contacts; direct `manifolds` / `solver_clusters` storage moves into the rigid variant | Use `manifolds()`, `rigid()` and solver-manifold accessors according to the information needed. Do not assume every contact pair has rigid contact fields. |
| Contact hooks | Mutable rigid-contact data moves behind `ContactModificationContext::rigid_mut()` | Update custom one-way or contact modification logic. The addon performs this migration explicitly. |
| Solver flags | `COMPUTE_IMPULSES` becomes `COMPUTE_RIGID_IMPULSES` | Update filters; broad searches for the old symbol catch otherwise easy omissions. |
| Events | `EventHandler` gains `handle_soft_body_tear_event`; the channel collector accepts another sender | Rigid-only event handlers still need an explicit no-op implementation or another deliberate treatment. |
| Body classification | `RigidBodyType::SoftFrame` is added and `is_dynamic()` includes it | Exhaustive matches and "dynamic means directly editable rigid body" assumptions require review. Empty soft-body use avoids creating proxies; it does not remove the enum/API change. |
| CCD | Fixed-target cache invalidation is moved to scene-change handling; direct users gain `invalidate_fixed_targets_cache`; fast-body force prediction includes mass properties | The newer full pipeline handles invalidation even when CCD does not run. The hosted moved-wall control exposes a stale 0.35.1 cache and a corrected 0.36.1 continuation. A hand-driven CCD caller must preserve that invalidation obligation. |
| Islands/joints | Mutably accessed impulse joints are tracked and flushed into persistent-island link/unlink events | Enabled-state changes now affect islands. Capture points before queued changes are applied need separate persistence scrutiny. |
| Solver controls | Per-body `additional_pgs_iterations` is added; multibody motor/limit compliance is honored; contact impulse reporting is corrected in 0.35.2 | Retest vehicle/joint tuning and any thresholds based on reported contact force. Do not assume identical reported impulses across versions. |
| Query results | Parry 0.31 adds sub-shape identity; `intersection_test` returns a `ShapeIntersection` with `intersecting`; composite queries separate the parent part index from result sub-shape data | Update custom dispatchers and shape-index mapping. Preserve the distinction between collider handle, compound part and nested hit sub-shape. |
| Query refresh | Core `PhysicsWorld::detect_collisions` is added; the addon separately adds `space_update_queries` | These APIs have different effects and cannot be treated as spelling variants. The addon saves and later restores the pre-query broad phase to protect stepping order. |
| Snapshot format | Soft bodies/settings, contact variants and related internal state change the serialized layout | There is no cross-version opaque-snapshot migration guarantee; the bounded decoder rejected both tested directions. |

The source locations are
[core world and raw call sites](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/physics_world.rs),
[contact representation](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/geometry/contact_pair.rs),
[hooks](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/physics_hooks.rs),
[events](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/event_handler.rs),
[CCD](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/ccd/ccd_solver.rs),
[joint modification tracking](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/joint/impulse_joint/impulse_joint_set.rs),
[query implementation](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/query_pipeline.rs),
and the addon's
[world/update_queries implementation](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/physics_world.rs).

Parry's 0.30.2→0.31.1 range has seven commits. Besides query result changes, it adds
compound pseudo-normals, analytic ray/capsule intersections and deformable mesh
support. The 0.31.1 follow-up specifically stops the enclosing composite part index
from overwriting a nested result's sub-shape identity. This is directly relevant to
Godot shape-index reporting; it does not establish that every adapter collider
mutation is correct.
([Parry source comparison](https://github.com/dimforge/parry/compare/1be4b1a7cd0a090bd7efb1207b7bc0d453f4132e...3383f51cbbe9af70565427e7a66c605e1557c1fc))

## Inherited assumptions

**The current core already contains the major 0.35 scheduling and sleeping
rewrite.** Persistent islands sleep/wake as units; awake bodies use the staged
solver; SIMD4 is unconditional with scalar fallbacks; `parallel` is optional;
`enhanced-determinism` composes with parallel execution; dedicated thread-pool APIs
exist in compatible feature profiles. These are not newly acquired by moving
from core 0.35.1 to 0.36.1. Both addon 0.35.2 and 0.36.1 force the enhanced
determinism feature for the selected Rapier variant. The platform and kernel
lanes own the detailed execution and target limits.
([0.35.1 core feature manifest](https://github.com/dimforge/rapier/blob/3e12c2679cb1940a876bde93af9cec0cf2f57944/crates/rapier2d/Cargo.toml),
[0.35.2 addon manifest](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/Cargo.toml))

The newer addon's process-wide shared pool replaces a per-world pool. Its source
states that it assumes spaces are stepped one at a time, and sizes the pool on
first use. The configurable thread count is an adapter policy/API change, not the
creation of core Rapier parallelism. It fits the synthesis team's one-owner
direction but does not authorize concurrent access to Godot spaces or reuse of
CyberSand's exclusive native executor.
([addon pool and world code](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/physics_world.rs))

**A missed capability exists in the newer adapter.** Its `world_import` comment
still says there is no way to replace the deserialized narrow-phase dispatcher.
Core 0.36.1 has `NarrowPhase::set_query_dispatcher`, which swaps the dispatcher
without clearing the contact graph. The fixture compiled and called that API on a
restored world; serialized narrow-phase bytes remained unchanged. The adapter
does not call it on import.
([core setter](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/geometry/narrow_phase/mod.rs),
[adapter import](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/physics_world.rs))

That is a repair opportunity, not proof that one setter repairs all custom-shape
saves. The addon's separation ray is a custom Parry shape. Generic Parry
`SharedShape` deserialization rejects custom shapes, and custom contact workspace
deserialization has its own rejection path. A dispatcher rebind, custom shape
reconstruction/codec and the Godot adapter's object identities must all be tested
for the intended snapshot contract.
([separation ray](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/separation_ray.rs),
[shared-shape serde](https://github.com/dimforge/parry/blob/3383f51cbbe9af70565427e7a66c605e1557c1fc/src/shape/shared_shape.rs),
[contact-workspace serde](https://github.com/dimforge/parry/blob/3383f51cbbe9af70565427e7a66c605e1557c1fc/src/query/contact_manifolds/contact_manifolds_workspace.rs))

## Serialization boundaries

The core's convenience `PhysicsWorld` derives serde serialization when enabled.
The raw structures can also be serialized separately. The actual serialized
top-level keys were inspected at runtime:

| State | Core 0.35.1 | Core 0.36.1 | Meaning |
|---|---|---|---|
| Gravity and integration parameters | Included | Included, with soft-body settings | Numeric execution policy is part of a continuation input |
| Bodies, colliders and handle arenas | Included | Included | Raw handles belong to the snapshot's arena graph; they are not application identity |
| Islands | Included | Included | Persistent sleeping/connectivity and active-set state affect continuation |
| Broad phase | Included | Included | Includes the live tree, pair bookkeeping and persistent change metadata |
| Narrow phase | Included | Included | Includes contacts and persistent solver-facing bookkeeping |
| Impulse and multibody joints | Included | Included | Constraint graph and persistent joint state accompany bodies |
| Soft bodies | Absent | Included | New wire layout even when the set is empty |
| Physics pipeline, pool and deferred execution state | Skipped | Skipped | Reconstructed workspace; requires a legitimate capture boundary |
| Collision-only pipeline workspace | Absent | Skipped | Added convenience workspace is not continuation data |
| CCD solver workspace/cache | Skipped by world | Skipped by world | Recreated from scene state; an old stale cache can make that reconstruction change continuation, as the completed-step control below demonstrates |
| Query dispatcher, hooks and event handler objects | Dispatcher skipped; callbacks supplied separately | Same, with public dispatcher rebind | Application extension behavior must be reattached deliberately |

Source: the
[0.35.1 world](https://github.com/dimforge/rapier/blob/3e12c2679cb1940a876bde93af9cec0cf2f57944/src/pipeline/physics_world.rs),
[0.36.1 world](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/physics_world.rs),
[broad-phase fields](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/geometry/broad_phase_bvh/mod.rs),
and [narrow-phase fields](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/geometry/narrow_phase/mod.rs).

This table is about the **raw core `PhysicsWorld`**. The selected addon's
[`SpaceExport`](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/spaces/rapier_space.rs)
instead contains `RapierSpaceState` and `PhysicsObjects`. Default gravity and
damping live on the outer `RapierSpace`, outside the exported state. Cached
server integration settings, including `max_ccd_substeps`, are also outside that
payload, while the timestep is supplied by the caller. The raw world's included
gravity/integration parameters therefore must not be generalized to the Godot
export. This identifies an existing integration boundary, without defining a
new save format. See the kernel lane's
[selected-addon state and settings analysis](kernel-parallelism.md#selected-addon-ccd-lifetime-and-settings).

"Workspace" does not mean that every omitted field is harmless at every instant.
For example, joint island events and modified-joint tracking are skipped, while
body/collider modified sets are retained. More sharply, the deferred BVH owns the
tree temporarily inside the nonserialized physics pipeline. A completed ordinary
positive-time step joined that work in this fixture; the zero-time early return
did not. The resulting failure is observed below, not merely inferred from an
annotation.

Conversely, some internal optimization data is deliberately persistent. Parry
0.31.1 serializes the BVH's incremental rebuild indices and freed wide-node slot
order. The source explicitly requires them for deterministic future topology;
the reusable `BvhWorkspace` buffers are disposable scratch. Thus a reconstruction
that preserves the same leaves can still discard continuation-relevant tree
history. This source distinction does not isolate the cause of the semantic
rebuild experiment's divergence, which also changes other hidden state.
([BVH state and workspace](https://github.com/dimforge/parry/blob/3383f51cbbe9af70565427e7a66c605e1557c1fc/src/partitioning/bvh/bvh_tree.rs),
[incremental rebuild indices](https://github.com/dimforge/parry/blob/3383f51cbbe9af70565427e7a66c605e1557c1fc/src/partitioning/bvh/bvh_optimize.rs))

CyberSand can reconstruct application identities, body definitions, supported
geometry, transforms/velocities, material properties and joint descriptions into
fresh handles. This fixture demonstrates a deliberately narrow version of that
transfer, using seven known bodies and one revolute joint. It omits contact
warmstarts, persistent islands, sleep timers and solver graph state, so it is an
application reconstruction experiment rather than an exact solver-continuation
codec. No new production save format is introduced.

## Executable evidence

The original local fixture uses Linux x86_64, Rust 1.100.1, f32/2D, default block solver,
`serde-serialize` and `enhanced-determinism`, with `parallel` disabled. It pins core
0.35.1/0.36.1 and Parry 0.30.2/0.31.1 exactly. The committed
[lockfile](../../../research/rapier-backend-forensics-001/version-api/Cargo.lock)
fixes the remaining graph. The versions share the compatible resolved math
dependencies in that workspace; this is not a byte-for-byte rebuild of the old
Godot addon's original dependency lock or repaired desktop artifact.

| Experiment | Observed result | Bound on the conclusion |
|---|---|---|
| Raw step API compatibility | Both version-specific signatures compiled | A small caller, not the complete Godot addon |
| Same-version binary snapshot | After 96 warm-up steps, restored bodies and all serialized bytes matched the original for 240 more steps, in both versions | Seven standard-shape bodies, one revolute joint, ordinary completed-step capture |
| Same-version direct JSON text roundtrip | Re-serialized binary world bytes matched exactly in both versions | Direct typed text deserialization; routing through default `serde_json::Value` failed on u128 masks |
| Same-version semantic reconstruction | Initial observable body state and mass matched; at least one raw handle changed; continuation diverged on step 1 in both versions | Shows why rebuilding visible state cannot claim exact continuation |
| Repeat from reconstructed state | Two independently rebuilt worlds matched body bits and serialized bytes for all 240 steps | Same version, features and insertion order |
| 0.35.1→0.36.1 semantic transfer | Pose/velocity/sleep values preserved; destination repeat exact for 240 steps | Explicit narrow fixture schema, not opaque snapshot compatibility |
| 0.36.1→0.35.1 semantic transfer | Same bounded result | Does not extend to soft bodies or new fields |
| Cross-version reconstructed endpoint | The reconstructed source and destination had identical body-observation bits after 240 steps in both transfer directions | Endpoint comparison only; intermediate cross-version steps and internal bytes were not compared |
| Cross-version binary snapshot | Both directions rejected by a bounded decoder | 0.35→0.36 invalid boolean; reverse invalid enum tag; arbitrary snapshots must not be assumed safe |
| Dispatcher rebind | 0.36.1 setter compiled and left serialized narrow-phase bytes unchanged | Default dispatcher used as the API witness; custom separation-ray restore still requires qualification |
| Zero-time snapshot, core 0.36.1 | 128 moved fixed colliders produced 0/128 query hits after the zero-time step. Original world recovered 128/128 at the next positive step; deserialized world stayed at 0/128 | Concrete lost-BVH boundary; retained as negative upstream evidence |
| Isolated one-line zero-time candidate | Joining deferred BVH work before the early return produced 128/128 hits after zero time, immediately after restore and after the next positive step | Sequential functional witness; candidate Rapier package compiled at opt-level 0 / codegen-units 256 under resource pressure |

All four original stock probe processes completed. The
[machine-readable evidence](../../../research/rapier-backend-forensics-001/version-api/evidence.json)
contains source and lock hashes, process command/timeout/return code, exact bit
observations, decoder errors and raw output hashes. Null first-difference fields
mean no difference within the specified finite trace, not a universal guarantee.
The separate [endpoint analysis](../../../research/rapier-backend-forensics-001/version-api/cross-version-endpoints.json)
binds the cross-version endpoint observation to the original raw reports and
transfer inputs by hash.

The kernel lane's isolated
[one-line diff](../../../research/rapier-backend-forensics-001/kernel-parallelism/patches/rapier-0.36.1-zero-dt-join.patch)
was compiled separately and run against this unchanged fixture. The
[candidate receipt](../../../research/rapier-backend-forensics-001/version-api/zero-dt-candidate-evidence.json)
verifies that only the intended source line changed among 239 source files and
that the dependency lock changed only from registry Rapier to that path source.
The ordinary 240-step same-version continuation remained exact in this candidate
run. The candidate uses lower optimization than the stock run, so this is
functional evidence, not a performance comparison. It also reuses the existing
join implementation: this tiny diff does not independently repair the parallel
blocking-receive liveness boundary. Parallel qualification remains separate.

The short CCD controls matched across both versions. A radius-0.05 dynamic ball
at x=-1 with velocity 300 and a 0.04-wide wall crossed when `max_ccd_substeps=0`.
With the default one CCD substep, it stopped at a fixed wall even with
`ccd_enabled=false`. Against a kinematic wall, the same default body crossed;
`ccd_enabled=true` stopped it. This demonstrates the 0.35+ distinction between
automatic fixed-target CCD and bullet scope. The position is clamped before the
velocity response resolves in later steps; a high velocity after the first
clamped step is not by itself evidence of failed CCD.

The five sleep/force controls also matched. Sleeping immediately after moving
was honored at the next step. Force and impulse calls with `wake_up=false` left
the sleeping body stationary; the corresponding `true` calls woke and moved it.
These controls do not measure sleep performance, large-island propagation or
all wake triggers.

### Pending edits are a separate capture boundary

The follow-on [pending-state fixture](../../../research/rapier-backend-forensics-001/version-api/pending-state/README.md)
tests 27 edits on each core at two capture points: immediately after the edit and
after the next completed positive-time step. The qualified local Linux run
completed 108 case processes and four dispatcher/API probes; all case
preconditions passed. The source and dependency graph match published research
commit `c19fe8bccb1c69bca792464f5d2d26bcf95c8414`. Its
[compact complete matrix](../../../research/rapier-backend-forensics-001/version-api/pending-state/evidence-local-linux.json)
preserves each row and the full receipt's hash.

**An owner having exclusive access to the world is not sufficient to make every
pending-edit snapshot an exact continuation.** Both cores serialize the joint
graph but skip its queued persistent-island edits. The tested bodies initially
looked identical after restore; missing connectivity became visible in the island
partition before it became visible in body motion or sleeping state.

| Edit before capture | Core 0.35.1 raw restore | Core 0.36.1 raw restore | Visiting existing impulse joints after restore |
|---|---|---|---|
| Impulse-joint insert | Missing link; partition differs at step 1, body observations at step 61 | Same | Repairs this tested case on 0.36.1 only |
| Impulse-joint remove | Stale link; partition differs at step 1, body observations at step 61 | Same | Cannot recreate the absent joint's unlink event |
| Impulse-joint rewire | Old link remains and the new link is absent | Same | Does not reconstruct the ordered unlink/link change |
| Multibody insert/remove | Connectivity differs at step 1; body observations at step 61 | Same | Does not restore multibody-chain events |
| Joint enable/disable through `get_mut` | Original world already retains the stale island relation; restore matches that existing behavior | Missing pending refresh; partition differs at step 1, body observations at step 61 | Restores exact continuation for these 0.36.1 cases |
| Joint disable through `iter_mut` | Same original-world limitation | Serialized islands differ at step 1; body/partition difference observed at step 91 | Restores exact continuation on 0.36.1 |
| Body removal | Island bytes differ at step 1; no body/partition divergence observed in 120 steps | Same | Does not recover the omitted event |
| Other tested body, collider, sleep/force edits and joint-anchor edit | Exact within the recorded trace | Same | No broader reconstruction guarantee |

All **54 completed-step capture counterparts** matched full serialized bytes for
120 subsequent steps. That result establishes a bounded completed-step contract;
it does not establish that a zero-time step or collision-only refresh is an
equivalent boundary. The old core's original enabled-joint behavior is checked
independently: matching an original-world limitation is not evidence that the
intended graph relation took effect.

The same records also provide a direct behavior-change witness independent of
restoring a snapshot. A [post hoc comparison of the uninterrupted original
worlds](../../../research/rapier-backend-forensics-001/snapshot-queue-candidate/original-version-comparison.json)
found matching pre-edit observations in all 54 old/new pairs, but six different
final endpoints: the three joint enable/disable cases at both capture timings.
Disabling the joint leaves the untouched second body awake in 0.35.1's stale
island; 0.36.1 separates it and leaves it asleep. Enabling the initially disabled
joint in 0.35.1 leaves the second body asleep at x=1 while the stimulated body
moves alone at vx≈0.254648. In 0.36.1 both bodies move together at vx≈0.127324;
their final x values are approximately -0.872675 and 1.127325. The exact body
bits, normalized partitions, query observations and artifact hashes are retained.
Windows independently produced the same full records. This measures the net
version behavior in this fixture; it does not claim that every intermediate
cross-version frame was compared or that a single upstream commit was isolated.

The source explains these distinctions. `ImpulseJointSet::island_events` is
skipped in both versions. The newer core also skips `modified_joints` and
`all_joints_modified`; `get_mut` and `iter_mut` populate that tracking, and
`flush_modified_joints` turns it into links/unlinks at the next step. A rewire
queues an unlink followed by a link. Merely revisiting the surviving joint does
not recover the old endpoint edit. `MultibodyJointSet::island_chain_events` is
also skipped. The serialized `to_join` set does not replace these queues:
`interaction_changed` coordinates activation, while the separate events update
the persistent graph.
([0.35.1 impulse-joint fields](https://github.com/dimforge/rapier/blob/3e12c2679cb1940a876bde93af9cec0cf2f57944/src/dynamics/joint/impulse_joint/impulse_joint_set.rs),
[0.36.1 impulse-joint fields and mutation handling](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/joint/impulse_joint/impulse_joint_set.rs),
[multibody events](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/joint/multibody_joint/multibody_joint_set.rs),
[activation versus connectivity](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/island_manager/manager.rs),
[event consumption](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/physics_pipeline/substep.rs))

The dispatcher probe supplies a stronger witness than the earlier default-setter
compile test. It installs a deliberate contact policy for standard balls,
captures a completed step, and restores the world. Ordinary restore loses that
policy on both cores; body behavior first differs at step 3. Rebinding it with
the 0.36.1 public setter restores exact body and serialized continuation for all
eight recorded steps. This isolates callback behavior from custom-shape codec
support, which remains a separate obligation.

The follow-on source also compiles the version-specific raw removal calls, event
handler, dispatcher trait, solver flag and query-result accesses. Both API probes
reported intersection and zero distance for overlapping balls. The initial
body-enable apparatus qualification failure and its correction are retained in a
[separate history record](../../../research/rapier-backend-forensics-001/version-api/pending-state/apparatus-history.json).

A separate [queue-serialization causal candidate](../../../research/rapier-backend-forensics-001/snapshot-queue-candidate/README.md)
removes only the skip attributes on the identified queues/tracking fields in two
isolated files per core. Hosted [run 46565889653](https://github.com/techrote/cybersand/actions/runs/46565889653)
completed 80 case records, comprising 40 stock/candidate pairs, at commit
`1dc8c449fdd8842bbc40a5545bae8a57db5e02f1`, using the same Opt0/codegen256
profile for both variants and the unchanged pending-state Rust fixture. All
preconditions passed. The stock run reproduced 6/9 pending serialized divergences
for old/new core; **all 40 candidate captures matched full serialized continuation
for all 120 steps**, including the completed-step controls. Stock/candidate
uninterrupted original-world observations also agreed before the edit and at the
final endpoint in every pair. The old enabled-joint connectivity limitation
remained. The [complete compact matrix](../../../research/rapier-backend-forensics-001/snapshot-queue-candidate/evidence-hosted-linux.json)
and [exact-tree source audit](../../../research/rapier-backend-forensics-001/snapshot-queue-candidate/hosted-source-audit.json)
preserve the causal evidence. This changes the opaque snapshot wire layout and
does not propose a production save format.

The same job ran the separate stock fixed-body zero-time version crossing.
**0.35.1 retained 128/128 query hits at every tested boundary**: initial positive
step, zero-time update, immediate deserialize, and the next positive step in
both worlds. **0.36.1 reproduced the lost tree**: zero hits after zero time and
deserialize, 128 in the uninterrupted original after a positive step, and zero
in its restored counterpart. Source commit
[`79fd711a`](https://github.com/dimforge/rapier/commit/79fd711a97fe42e7bd4a17ef48ef2e4e5e967cf6)
introduced the early return present in 0.36.0/0.36.1; the old source reaches its
final refresh and join. The crossing is therefore now measured as well as read
in source. Its fixed-body scope does not establish dynamic zero-time safety.

### A completed step can still carry a stale old CCD cache

The [CCD cache follow-on](../../../research/rapier-backend-forensics-001/ccd-cache-crossing/README.md)
in that hosted run uses unpatched published cores and the same stock dependency
graph. A fast non-bullet ball first populates the fixed-target cache while a wall
is far away. The wall then moves to x=2.5 during a completed positive-time step
with CCD disabled. At capture, the ball is at approximately x=0 and the query
pipeline already sees the moved wall. The uninterrupted original, an ordinary
same-version restore, and a restore with the original live `CCDSolver.clone()`
assigned back all have identical serialized bytes and visible state.

| Control | Core 0.35.1 | Core 0.36.1 |
|---|---|---|
| Wall moved during CCD-disabled positive step; CCD then enabled | Original passes the wall; ordinary restore clamps. Body and full serialized state differ at the first next step | All three branches clamp and match over six steps |
| Same edit with CCD enabled throughout | All branches match over six steps | Same |
| Wall unchanged throughout | All branches match over six steps | Same |
| Restore with original live CCD solver cloned back | Exactly reproduces the original in all three controls, including its incorrect passage through the moved wall | Exactly reproduces the original |

In the disputed old-core case, the next original x is 5.0000004768 while ordinary
restore clamps to 2.4349999428. After six steps the original is near x=30 and the
ordinary restore remains near x=2.440044 with near-zero velocity. The
[retained 36 continuation rows](../../../research/rapier-backend-forensics-001/ccd-cache-crossing/evidence-hosted-linux.json)
include the exact position/velocity bits and full serialized-state comparisons.
The clone control isolates the live CCD cache from the other workspace restored
by Serde; the unchanged/mutation-with-CCD controls limit the result to the disputed
invalidation sequence.

In 0.35.1 the scene-change flag is passed to `solve_continuous` only when that
pass runs. In 0.36.1 the cache is invalidated while handling scene changes,
independently of whether CCD runs that step.
([old scene-change handling](https://github.com/dimforge/rapier/blob/3e12c2679cb1940a876bde93af9cec0cf2f57944/src/pipeline/physics_pipeline/substep.rs),
[old cache validity check](https://github.com/dimforge/rapier/blob/3e12c2679cb1940a876bde93af9cec0cf2f57944/src/dynamics/ccd/ccd_solver.rs),
[new invalidation](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/physics_pipeline/substep.rs))

Reconstruction here corrects a stale cache and changes exact continuation of the
defective old original. Completing a step settles the tested joint queues, but
does not establish that every omitted cache is equivalent to a fresh one in
every version. This is raw-core evidence; the selected Godot adapter's reachability
of the same sequence has not been measured by this fixture.

The selected adapter retains a live CCD solver across frames, but caches its
maximum CCD substep setting when the server is constructed. The executed
`1 -> 0 -> 1` setting sequence is therefore not established through ordinary
runtime ProjectSettings changes. A fresh public velocity or impulse mutation
also queues a body change and can restore the old cache's invalidation signal.
The kernel lane preserves these
[source-level reachability qualifications](kernel-parallelism.md#selected-addon-ccd-lifetime-and-settings);
no constant-setting addon reproduction is claimed here.

Both follow-ons share artifact **15447762966**, 283,194 ZIP bytes with verified
SHA-256 `1745ae457c6eed456e25ce8621a3c0e5064c951db61afb3e6bbccad08cc1e08c`.
Their 14 executed source inputs match published tree
`8e7578aca730c68453057a2c76fc94861e4c0805`, both upstream source copies remain
unchanged after execution, and the CCD follow-on retains the unpatched stock
lock. These identities are separate from the original Opt2 and one-line BVH
candidate receipts.

### Hosted Linux and Windows comparison

[Hosted run 46558576031](https://github.com/techrote/cybersand/actions/runs/46558576031)
completed successfully on Ubuntu x86_64 and Windows Server 2022 x64 at research
commit `c19fe8bccb1c69bca792464f5d2d26bcf95c8414`. Both jobs executed the original
two-core campaign and the complete pending-state matrix. The downloaded artifact
IDs are **15445815268** (Linux) and **15444891789** (Windows); their ZIP bytes were
verified against GitHub's SHA-256 digests. The
[hosted comparison record](../../../research/rapier-backend-forensics-001/version-api/hosted-comparison.json)
preserves artifact identities, source audit, compiler details and raw report
hashes. Separate compact matrices retain the
[Linux](../../../research/rapier-backend-forensics-001/version-api/pending-state/evidence-hosted-linux.json)
and [Windows](../../../research/rapier-backend-forensics-001/version-api/pending-state/evidence-hosted-windows.json)
capture results.

Both used Rust 1.100.1, compiler commit
`20ddd01716a87c0fcf06ae4752d85a4abc15bcdf`, LLVM 23.1.5 and the same dependency
graph. Their compilation targets were `x86_64-unknown-linux-gnu` and
`x86_64-pc-windows-msvc`. Raw source hashes differ for 11 files because the Windows
checkout converted LF to CRLF. Every difference was verified against the exact
Git blob: the Windows hash equals that blob's LF-to-CRLF form. Raw hashes remain
recorded; this is normalized source-content equivalence, not byte-identical
checkouts.

| Within-version cross-OS observation | Core 0.35.1 | Core 0.36.1 |
|---|---|---|
| Serialized world after 96 warm-up steps | Identical 7,668 bytes | Identical 7,980 bytes |
| Exported baseline body endpoints and comparison results | Identical parsed values | Identical parsed values |
| Pending-edit matrix, dispatcher witness and API witness | Identical parsed values | Identical parsed values |

All **118 exported JSON files** agreed, including baseline reports, fixture
transfer inputs and pending-state records. The baseline semantic results also
matched the original local evidence. Thus Windows independently reproduced both
the bounded positive continuation cases and the negative pending-edit cases.
The baseline does not export each intermediate cross-OS frame, so these results
establish the stated snapshot, endpoint and recorded-comparison equivalences,
not a complete cross-OS trajectory proof. They also do not establish Godot addon
equivalence or parallel replay determinism. The current core version already
demonstrates this bounded native capability under the tested profile.

### Same-version snapshots across sequential and parallel builds

The [feature-profile fixture](../../../research/rapier-backend-forensics-001/snapshot-feature-crossing/README.md)
reuses the exact seven-body, one-revolute-joint constructor and observation
function from the original campaign. It builds unpatched published cores with
`parallel` absent and present, while preserving f32, 2D, the default block solver,
`serde-serialize`, `enhanced-determinism` and every existing dependency version,
source and checksum. The parallel graph adds only the audited Rayon/Crossbeam
packages and parallel dependency edges. Both builds use Rust 1.100.1 and
Opt0/codegen256; these are functional comparisons, not timing measurements.

Each core has three execution profiles: sequential, parallel with one global
worker, and parallel with four global workers. Each profile produces a snapshot
after 96 positive steps plus 240 reference continuation frames. Every snapshot
is then consumed by all three profiles of the same core version.

| Observation | Core 0.35.1 | Core 0.36.1 |
|---|---|---|
| Captures and same-version replays | 3 captures, 9 replays | 3 captures, 9 replays |
| Within-version producer snapshots | All three identical; 7,668 bytes | All three identical; 7,980 bytes |
| Within-version producer body and serialized-world traces | All three byte-identical | All three byte-identical |
| Decode, immediate reserialization and initial observations | Exact for all 9 replays | Exact for all 9 replays |
| Every one of 240 body and full serialized-world continuation frames | Exact for all 9 replays | Exact for all 9 replays |

The eighteen replays include six same-profile controls and twelve cross-profile
exchanges. Parallel specimens recorded the actual global worker capacity,
asserted that the caller was outside the Rayon pool, and used no dedicated
pipeline pool. The main thread invoked `world.step()` directly. Four configured
workers do not establish that four solver workers participated in this small
scene, nor that arbitrary nested scheduler arrangements are live.

[Hosted run 46569375383](https://github.com/techrote/cybersand/actions/runs/46569375383)
executed source commit `45579f4322a2b24ad8c888f02be0940b1176e9e5`, tree
`cb9e970b3de934b5cae1cec57b6acede4597d851`, on Linux x86_64. Artifact
**15450295285** is 463,689 ZIP bytes, independently verified with SHA-256
`781d6c1d17b8ca6151d755e46a27f01fefd14aa0e0c058fb9297d11ee7023191`.
The [compact record](../../../research/rapier-backend-forensics-001/snapshot-feature-crossing/evidence-hosted-linux.json)
retains every replay outcome and capture identity; the
[source audit](../../../research/rapier-backend-forensics-001/snapshot-feature-crossing/hosted-source-audit.json)
verifies ten executed inputs, the generated frozen module and the unchanged
execution lock. Raw snapshots and all reference frames remain in that artifact.

The result establishes bounded same-version feature-profile interchange for
these completed captures. It does not erase the pending-joint, zero-time or
stale-CCD-cache boundaries above. The snapshots were not exchanged between core
versions or with an actual WASM binary, and this campaign does not establish
arbitrary-scene determinism or a production save contract.

## Provenance and reproduction

Run the same source on Linux or Windows with a Rust toolchain and Python 3.11+:

```text
python research/rapier-backend-forensics-001/version-api/run.py --output OUTSIDE_REPOSITORY --summary-file RESULT_JSON
```

The runner builds with `--locked`, defaults to one Cargo build job, runs both
versions and both transfer directions with 60-second process timeouts, and writes
raw files outside the repository. `CARGO_TARGET_DIR` must also be outside the
repository. The summary includes exact source digests and package checksums.
The old/current package experiment is raw-core sequential. The original local
record and the hosted Linux/Windows records have separate identities; the
selected parallel-BVH repair and browser behavior require their corresponding
evidence lanes.

The published 0.36.1 Rapier archive's VCS metadata says
`475caa3ff4646fd9a796b67d14116256f4962bc7`, `dirty=true`, rather than the release
tag's `3406750a…`. This was investigated rather than silently treated as identity.
All **239 Rapier source files** matched the tag byte-for-byte. All **344 Parry
0.31.1 source files** likewise matched its tag. Original manifests differed only
in the package-local library path; normalizing that relocation produced exact
matches. The
[source audit](../../../research/rapier-backend-forensics-001/version-api/source-audit.json)
and [reusable audit script](../../../research/rapier-backend-forensics-001/version-api/audit_sources.py)
preserve these scoped comparisons. They do not claim every ancillary package file
is identical to a repository checkout.

The raw fixture work encountered an initial Rust macro error, then a JSON
instrumentation error (`Value` cannot represent all u128 masks without the
appropriate representation), followed by environment loss/SIGKILL and two
no-space build interruptions. Both executables were ultimately rebuilt from the
corrected source before the recorded stock runs. The interrupted attempts are
not counted as successful runtime evidence. The isolated candidate's opt-level 2
and opt-level 1 compilation attempts were also killed; limiting only the Rapier
package to opt-level 0 / codegen-units 256 completed and produced the recorded
functional result. Root-owned final qualification and the independent platform
lane remain separate from this record.
The [execution history index](../../../research/rapier-backend-forensics-001/version-api/execution-provenance.json)
preserves hashes of the retained compiler outputs and initial instrumentation
failure; generated logs themselves remain outside the repository.

## Migration gates for synthesis

1. Keep **core**, **addon**, **Parry**, lockfile, numeric features, platform profile
   and local repair identity separate. Do not promote a version label alone.
2. Qualify the newer adapter's compound-child removal, collider refresh, contact
   generation and lifecycle behavior against the selected control. A successful
   raw-core rebuild does not clear an adapter regression.
3. Preserve the existing liveness repair or establish equivalent source-bound
   evidence. The core version bump does not by itself remove the deferred receive
   boundary investigated by the kernel lane.
4. Use a verified capture boundary for exact same-version snapshots. The exposed
   zero-time return needs repair or exclusion from that contract; a skipped
   pipeline field can contain data that is momentarily authoritative.
5. For version migration, transfer explicit supported application state into new
   handles and report the changed continuation contract. Retest contact-force
   thresholds, joint tuning and any engine-facing sub-shape mapping.
6. If raw snapshots are retained, bind them to exact versions/features and reattach
   dispatchers, callbacks and application identities. Qualify custom shapes and
   pending lifecycle edits explicitly. No generic cross-version byte decoder is
   supplied or recommended by this experiment.

These are evidence requirements for the synthesis owner's selected architecture.
They do not authorize a new bridge, a new production scheduler, a default backend
change or a mainline merge.
