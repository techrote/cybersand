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
steps exactly in the two bounded fixtures. Rebuilding the same visible bodies and
joint preserved the initial body values, but diverged from the original on the
first subsequent step. These are different persistence contracts. This dossier
supplies evidence to RAPIER-RENAISSANCE-SYNTHESIS-001; it does not add a CyberSand
bridge or select a competing ownership model.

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
| 0.36.0 | `b716d375efc0201003f0cd9ef7168eee0b62c177` | Soft-body integration/API changes; CCD cache and zero-time fixes; Parry 0.31 migration |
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
| CCD | Fixed-target cache invalidation is moved to scene-change handling; direct users gain `invalidate_fixed_targets_cache`; fast-body force prediction includes mass properties | The full pipeline handles invalidation. A hand-driven CCD caller must preserve that obligation. Moving/removing fixed colliders during a no-CCD step is a relevant migration regression. |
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
| CCD solver workspace/cache | Skipped by world | Skipped by world | Recreated from scene state; direct callers must honor cache invalidation |
| Query dispatcher, hooks and event handler objects | Dispatcher skipped; callbacks supplied separately | Same, with public dispatcher rebind | Application extension behavior must be reattached deliberately |

Source: the
[0.35.1 world](https://github.com/dimforge/rapier/blob/3e12c2679cb1940a876bde93af9cec0cf2f57944/src/pipeline/physics_world.rs),
[0.36.1 world](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/physics_world.rs),
[broad-phase fields](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/geometry/broad_phase_bvh/mod.rs),
and [narrow-phase fields](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/geometry/narrow_phase/mod.rs).

"Workspace" does not mean that every omitted field is harmless at every instant.
For example, joint island events and modified-joint tracking are skipped, while
body/collider modified sets are retained. More sharply, the deferred BVH owns the
tree temporarily inside the nonserialized physics pipeline. A completed ordinary
positive-time step joined that work in this fixture; the zero-time early return
did not. The resulting failure is observed below, not merely inferred from an
annotation.

CyberSand can reconstruct application identities, body definitions, supported
geometry, transforms/velocities, material properties and joint descriptions into
fresh handles. This fixture demonstrates a deliberately narrow version of that
transfer, using seven known bodies and one revolute joint. It omits contact
warmstarts, persistent islands, sleep timers and solver graph state, so it is an
application reconstruction experiment rather than an exact solver-continuation
codec. No new production save format is introduced.

## Executable evidence

The fixture uses Linux x86_64, Rust 1.100.1, f32/2D, default block solver,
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

All four stock probe processes completed. The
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

## Provenance and reproduction

Run the same source on Linux or Windows with a Rust toolchain and Python 3.11+:

```text
python research/rapier-backend-forensics-001/version-api/run.py --output OUTSIDE_REPOSITORY --summary-file RESULT_JSON
```

The runner builds with `--locked`, defaults to one Cargo build job, runs both
versions and both transfer directions with 60-second process timeouts, and writes
raw files outside the repository. `CARGO_TARGET_DIR` must also be outside the
repository. The summary includes exact source digests and package checksums.
The old/current package experiment is raw-core sequential; it does not reproduce
or certify the selected parallel-BVH repair, Windows execution or browser use.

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
