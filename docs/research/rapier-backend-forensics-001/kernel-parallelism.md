---
title: Rapier backend forensics - scheduling and query boundaries
status: Current
document-kind: research
scope: Source archaeology and isolated Rapier 0.36.1 and Parry 0.31.1 native experiments; research evidence only, with production ownership retained by RAPIER-RENAISSANCE-SYNTHESIS-001
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [../../architecture/simulation-tick-and-threading.md, ../../architecture/data-ownership-and-lifetimes.md]
---

# Scheduling and query boundaries

**Disposition: Research / Draft / HOLD.** This lane supplies kernel facts and
small reproducible fixtures to the synthesis owner. It introduces no second
CyberSand bridge, scheduler, production dependency change or upstream contribution.

## Findings the synthesis team can use

1. **Rapier has a complete sequential execution path.** In both relevant core
   versions, the same staged solver runs inline with one worker when `parallel`
   is absent. Parallel BVH refitting is an execution choice: Parry also exposes
   explicit serial refit and traversal methods in parallel-enabled builds.
   The serial methods are the narrow useful operations that can avoid recursively
   entering Rayon. A one-worker Rayon build still contains Rayon entry points;
   it is a different contract from compiling without that feature. [R1], [R2], [P1]
2. **The released solver does not expose independent persistent-island jobs to
   an application executor.** Rapier solves the awake set with one internal
   staged solver; persistent islands principally establish connected sleep/wake
   units and solve-group membership. The staged solver and its graph types are
   crate-private. Replacing its scheduler is an upstream implementation change,
   not selection of a public execution-policy argument. [R2], [R3]
3. **The detached BVH operation is not intrinsically a non-scheduling job.**
   In a parallel build it calls `refit_without_resolve_parallel`, whose Parry
   implementation enters nested `rayon::join` above 2,048 leaves. The explicitly
   serial `refit_without_resolve` avoids this entry. [R4], [P1]
4. **Upstream 0.36.1 retains the blocking deferred-BVH receive.** Its guard checks
   configured worker count, not available worker capacity. CyberSand's existing
   cooperative repair remains a separate liveness intervention. Completing the
   query-boundary patch below does not replace that repair. [R1], [R2], [C1]
5. **A zero-length step is a defective query boundary in released 0.36.1.**
   After qualifying leaf changes, the broadphase tree can still be owned by
   nonserialized pipeline scratch when `step()` returns. Native execution
   reproduced a completely empty query BVH, including misses for untouched
   colliders. The adjacent version lane additionally reproduced permanent loss
   of that tree after a snapshot taken at this boundary. [R5], [E1], [E2]
6. **Query refresh, collision-only stepping and full physics stepping have
   distinct state effects.** The released core has `PhysicsWorld::detect_collisions`,
   not `PhysicsWorld::update_query_pipeline`. The Godot addon supplies
   `update_queries`, an AABB/pose overlay whose saved broadphase is restored
   before the next simulation step. These are different APIs and should remain
   distinct in the migration contract. [R6], [R7], [G1]

## Inspected identities and evidence classes

| Component | Exact inspected source | Role |
| --- | --- | --- |
| Rapier 0.35.1 | `3e12c2679cb1940a876bde93af9cec0cf2f57944` | Core bundled with CyberSand's selected Godot addon line; original join/solver topology |
| Rapier 0.36.1 | `3406750a38286a0d3c7d0f4be2f9d53153e81d90` | Released candidate core; query and kernel experiments |
| Parry 0.31.1 | `3383f51cbbe9af70565427e7a66c605e1557c1fc` | Actual BVH algorithms beneath the 0.36.1 experiment |
| Godot Rapier 0.36.1 | `7bd25b62de20078419f059e6a157df5ded350902` | Wrapper query overlay, shared-pool and main-thread integration contracts |
| R01 review | `36676c8747808c64746dc234f3754534adb296fd` | Prior independently qualified scheduler counterexamples; not rerun here |
| Synthesis decision inspected | PR #825 at `98e8bd06eca11b4ef47d6bad99cc9492c37f1d15` | Architecture selection closed; one main-thread owner, explicit value commands/observations, separate pools; PR remains open Draft/HOLD |

The crates.io Rapier package reports VCS `475caa3ff4646fd9a796b67d14116256f4962bc7`
and `dirty=true`; its source files are not identified solely by that metadata.
The version lane compared all 239 packaged Rapier source files and all 344
Parry source files with the tag checkouts and found them identical. The kernel
runner independently checks the exact SHA-256 of the modified upstream file
before preparing its one-line candidate. Cargo.lock and result receipts identify
the actual dependency graph. [E1], [E2]

`Source` below means inspected implementation. `Observed` means an actually
completed process in the current receipt. `Prior evidence` is explicitly linked
to R01 or synthesis; it is not added to this lane's case count. A receipt whose
status is `IN_PROGRESS` is an interrupted partial campaign, not a complete pass.

## Actual scheduling topology

| Stage or operation | Released 0.36.1 implementation | Scheduling consequence |
| --- | --- | --- |
| Whole step | An optional configured `ThreadPool::install`; otherwise direct `step_inner` | A caller may already be on another pool, or outside any pool. No native/CyberSand executor interface is accepted. [R1] |
| Broadphase update | Parallel AABB batches, parallel BVTT traversal, parallel read-only filtering, ordered sequential mutation | Enabling `parallel` affects more than solving constraints. The full update is not a non-scheduling kernel. [R8] |
| Deferred BVH maintenance | `rayon::spawn` when current pool size exceeds one; inline task otherwise | Payload is extracted from the broadphase; every later tree consumer must meet the join boundary. [R2], [R4] |
| Rigid contact update | Blocks of 64; `rayon::broadcast` for more than 64 candidates; sorted mutation reduction | The call targets all workers in the current registry. It cannot promise target-only helping in a pool shared with arbitrary dependencies. [R9] |
| Sensor intersection update | Parallel candidate mapping, ordered result collection/event application | Parallel detection and deterministic publication are separate mechanisms. [R10] |
| Body energy/force update | `par_chunks(256)` with ordered reduction | Per-body work is independent; island sleep decisions follow the reduction. [R2] |
| Island maintenance | Persistent connected components, pending removal/split reconciliation, whole-island sleep logic | There is no public "submit this sleep island to my executor" API. [R2], [R3] |
| Constraint solve | One scoped staged solver; worker count clamped by approximate work, workers 1..N spawned, worker zero inline | `in_place_scope` provides a completion/lifetime boundary, not protection against arbitrary eligible Rayon work. [R11], [C2] |
| Stage synchronization | Work-unit completion advances a stage; static slices can be stolen; spin then OS yield | This is not an all-workers-arrive barrier. A preempted worker's unclaimed work can be stolen, but a claimed unfinished batch still prevents advancement. The wait does not itself call Rayon yield. [R12] |
| CCD | Public CCD methods, with parallel per-body mapping for sufficiently large sets | Public accessibility does not imply absence of nested scheduling. Cache invalidation is the caller's responsibility when bypassing the pipeline. [R13] |
| Scene query | Borrowed BVH plus live collider/body tables and query dispatcher/filter | Default query traversal is serial and requires a valid restored tree. User callbacks/custom dispatchers carry their own contracts. [R14] |

The broadphase has two relevant Parry thresholds. Parallel BVTT traversal falls
back to sequential traversal at 512 leaves; parallel refit falls back at 2,048
leaves. Both cap recursive split depth at six. These values are implementation
details of the inspected release, not application scheduling guarantees. [P1], [P2]

The deferred maintenance task deliberately runs **after** the pair traversal
that requested it. Moving it earlier changes the tree seen by that traversal
and can change candidate ordering. A sequential alternative must preserve the
original join point, not merely execute the same arithmetic somewhere in the
frame. [R4]

## Which operations are actually available without an internal fork?

| Operation | Public API? | Can avoid Rayon within the default implementation? | Boundary to preserve |
| --- | --- | --- | --- |
| Full `PhysicsPipeline::step` | Yes | Compile without `parallel`; one-worker parallel mode retains scheduler APIs | Exclusive mutable access to every passed state set; callbacks follow feature contract |
| `CollisionPipeline::step` / `PhysicsWorld::detect_collisions` | Yes | Compile without `parallel` | Consumes modification/removal queues and updates contact/intersection state; not a read-only refresh |
| `BroadPhaseBvh::update` | Yes | Compile without `parallel` | Caller supplies consistent modified/removed handles and consumes pair events; pending optimization runs on a later update if the physics pipeline does not extract it |
| `BroadPhaseBvh::set_aabb` | Yes | Yes | Changes one query leaf and pending broadphase bookkeeping; does not reconcile contacts or propagate body transforms |
| Default `QueryPipeline` point/ray/shape traversal | Yes | Yes | Borrowed current BVH and current shapes; no concurrent mutation |
| Parry `optimize_incremental` + `refit_without_resolve` | Yes | Yes | Preserve change flags and logical optimization boundary; use an owned tree/workspace |
| Parry `refit_without_resolve_parallel` | Yes, feature-gated | Only the small-tree fallback; larger trees schedule nested joins | Same input tree; independent mutable ranges and completion before publication |
| `CCDSolver::update_ccd_active_flags` | Yes | Yes | Correct active-body set and pre/post-solve motion convention |
| `CCDSolver::find_first_impact` / `solve_continuous` | Yes | Compile without `parallel`; small inputs may use a serial branch | Restored broadphase, valid cache, correct phase and body motion |
| Narrowphase contact computation / staged solver / extracted deferred task | No complete external kernel API | Internally available | Key methods/types are `pub(crate)` or `pub(super)`; external scheduling requires a maintained source change |

The visibility claim follows actual module exports, not a `pub fn` text search:
`StagedIslandSolver` is re-exported only as `pub(crate)`; the solver module is
crate-private; contact and intersection computation are also crate-private.
Parry's explicit serial refit and traversal methods are public and remain
callable when its parallel feature is enabled. [R3], [R9], [R10], [P1], [P2]

There is no need to fork Rapier to run a complete sequential backend, to call
serial Parry BVH operations, or to perform a bounded query overlay. Extracting
the production deferred task for a custom executor would cross a private
boundary. This lane does not propose doing that. [R1], [R4], [G1]

### State contracts of an owned serial tree

The two refit variants are semantically different. Ordinary `Bvh::refit`
resolves pending change flags and clears flags that were already resolved;
`refit_without_resolve` preserves those flags. Rapier's deferred quality
maintenance deliberately uses the latter because the pair-traversal phase has
already resolved the current changes. A replacement execution policy must keep
this precise variant and its original completion boundary. Matching final AABB
geometry alone would not establish matching change-filtered pair traversal.
This follows the flag transition code, independently of the serial/parallel
byte-and-pair comparisons. [P1], [P2], [P3], [R4]

`BvhWorkspace` contains temporary buffers and can be recreated between completed
operations. The tree carries additional continuation state: its incremental
optimizer's frame/start cursors and the ordered free-node slots used by future
insertions are serialized. The source explicitly keeps both in `Bvh` because
they affect future topology and deterministic continuation. Identical leaf
geometry reconstructed into a new tree is therefore a weaker state contract
than preserving the tree. Rapier adds serialized previous-updated leaf and
pending `set_aabb` bookkeeping around it. This does not make the temporary
`DeferredBvhOptimize` payload disposable while it owns the live tree. [P3], [P4], [R4]

## The zero-dt tree-ownership defect

The relevant ownership sequence is source-explicit:

1. Broadphase update requests quality maintenance.
2. `take_deferred_optimize` replaces the broadphase's tree with an empty `Bvh`
   and moves tree/workspace into `DeferredBvhOptimize`.
3. Normal stepping performs narrowphase/solver work while that task is detached
   or waiting inline.
4. A later join returns the tree before CCD, soft-body synchronization or final
   collider-AABB work uses it.
5. Released 0.36.1's `dt <= 0` branch returns before this restoration. [R4], [R5]

This early return was introduced by commit
`79fd711a97fe42e7bd4a17ef48ef2e4e5e967cf6` (upstream PR #1012), present in both
0.36.0 and 0.36.1. Its stated purpose is to skip dynamics for a zero-length step.
The 0.35.1 source has no such early return and reaches the final AABB refresh,
which joins deferred optimization. Thus the missing-return-boundary defect is
introduced in the 0.36 source line. The version lane then executed the same
128-fixed-body control on both releases in hosted Linux: 0.35.1 retains all
128 hits after zero time, after restore, and after the next positive step;
0.36.1 has zero hits after zero time and restore, with only the original instance
recovering on the next positive step. This qualifies fixed-body query/snapshot
behavior and makes no dynamic zero-time safety claim. [R16], [R17], [E11]

This is independent of the blocking-channel liveness defect. It occurs without
the parallel feature, when the task simply remains in `deferred_bvh_inline`.
The first directly observed fixture used 64 fixed balls, moved 32 by 1.25 units,
then performed a zero-length step: leaf count and all live-position hit counts
were zero. An untouched sentinel also missed. Collision-only and ordinary
positive-step controls retained all 64 hits at each of three refreshes. [E0]

The preserved candidate adds only
`self.join_deferred_bvh_optimize(broad_phase);` inside that early-return branch.
It restores the missing boundary, while preserving the released task body,
optimizer, solver and other join locations. It does **not** change the blocking
receive in a parallel build. Its fixture and result must be assessed separately
from CyberSand's cooperative-join repair. The same query issue was already
reported upstream in open PR #1067; this mission independently checks its
relevance to the exact released 2D core. [E3], [E4], [E5], [U1]

The adjacent version/snapshot lane reproduces the stronger state consequence:
128 moved fixed bodies, zero-dt step, immediate serialize/deserialize, then a
positive step. The original instance recovers all 128 hits; the deserialized
instance retains zero because the pending tree was skipped with the pipeline
workspace. A separately compiled sequential candidate with the one-line join
retained all 128 queries before and after serialization. That candidate used an
unoptimized core profile after the shared host exhausted compiler resources; it
is functional evidence. The later hosted kernel matrix executes the candidate
in both sequential and parallel profiles on Linux and Windows. [E2], [E3], [E4], [E5]

## Query overlay and collision-only semantics

Godot Rapier 0.36.1's `update_queries` visits enabled modified colliders in
handle order, derives their current world pose from body and local pose, writes
query AABBs with prediction/contact margins, and saves one broadphase clone
before changing the first leaf. The next actual wrapper step restores that
clone before Rapier processes the still-pending changes. Kinematic targets
remain targets until stepped; an immediate pose setter is different. This is
wrapper logic, not a new core query-pipeline type. [G1]

The saved `broad_phase_before_queries_update` is part of the wrapper's
`PhysicsObjects`: it is cloned and serialized, with `serde(default)` for absent
values rather than `serde(skip)`. An in-progress overlay therefore carries two
relevant trees in that wrapper state. This is distinct from the raw core's
skipped pipeline workspace; the source does not support treating the saved
pre-query tree as disposable scratch during an overlay capture. [G1]

The local public-core-API analogue applies this overlay to a known changed set,
performs queries, restores the original broadphase and then executes a normal
step. Its directly observed dynamic 64-body case retained all queries and
produced a byte-identical serialized PhysicsWorld after that next step compared
with a no-query control. The hosted matrix additionally passed all 24 overlay
cases per host across fixed, kinematic and dynamic bodies at two population
sizes and four build/pool profiles. These are bounded public-core-API analogues;
Godot FFI and the complete wrapper have separate qualification. [E0], [E4], [E5]

`CollisionPipeline::step` has a broader effect: it drains modification/removal
queues, handles user changes, refreshes broadphase and narrowphase, emits events
and clears changes. Its contact calculation uses empty joint sets and it does
not maintain sleeping islands as a full simulation step does. Passing the query
visibility control does not qualify it as an interchangeable refresh during an
existing jointed/sleeping simulation. [R7]

A concrete difference is **joint contact filtering**. Normal narrowphase
computation rejects pairs whose impulse joints disable contacts; it also checks
multibody self-contact and joint-contact policies. Collision-only stepping
supplies newly empty joint sets to that computation. [R7], [R15]
The same empty-set arguments already exist in 0.35.1's collision pipeline;
that source limitation predates the migration. The runtime specimens below
qualify 0.36.1 specifically. [R18]

The separate collision-semantics fixture uses overlapping dynamic balls and
generic joints with no constrained axes. Its hosted campaign at source commit
`1dc8c449fdd8842bbc40a5545bae8a57db5e02f1` completed **24 cases per host** on
Linux and Windows, across a build without `parallel` and a parallel-enabled
configured two-worker pool: **48 oracle matches, eight expected joint-policy
negative controls and zero timeouts**. Both impulse and multibody variants
reproduce the same contact-policy boundary when their joint disables contacts.
The two-body specimen qualifies the build/pool profiles; it does not establish
how many solver workers execute. [E8], [E9], [E10]

| Refresh operation | Immediately after refresh | After the next full physics step |
| --- | --- | --- |
| Collision-only | Active contact and a `Started` collision event | Contact removed and a `Stopped` event |
| Full physics step | No active contact or collision event | No active contact or collision event |
| Saved-broadphase query overlay | No active contact or collision event | No active contact or collision event |

Enabled-contact controls retain real contacts. All observations retain query
visibility. All 32 overlay/full-step specimens across the hosts match complete
snapshots after matched numbers of full steps. All 16 collision-only specimens
produce different whole-world snapshot bytes after the next step while the five
recorded body motion fields (x, y, vx, vy and angular velocity) still match the
no-refresh controls bit for bit. This identifies a state/history boundary; it
does not identify every differing internal field. [E8], [E9], [E10]

All 24 emitted observation objects match between Linux and Windows. Complete
snapshot bytes are compared within each process and are not exported for a
cross-host byte comparison. Both ZIP digests, all 48 stdout/stderr pairs, the
exact case-name sets, and fixture/runner/lock bytes were verified against the
receipts and canonical source commit. The earlier 12-case local sequential
receipt remains separately preserved with its reused version-lane dependency
graph and guarded fixture-only compilation. [E7], [E10]

This result is a reason to keep query refresh and collision-only stepping
separate in the migration contract. It does not replace the synthesis owner's
selected integration.

## Selected addon: CCD lifetime and settings

The raw-core CCD-cache result in the version lane does not by itself reproduce
a Godot addon defect. The exact selected addon source is
`172c66f5a88bf1164c2b8cf2d775ed889edefd75` (addon 0.35.2, core 0.35.1). Its
`PhysicsObjects` retains one `CCDSolver`, and both sequential and parallel
ordinary-step branches pass that same mutable solver to Rapier. The selected
cooperative repair changes deferred-BVH waiting, not CCD cache handling.
These are inspected source facts, separate from the executed raw-core result.
[G2], [C1], [C4], [E12]

| Selected-addon operation | Effective CCD solver lifetime |
| --- | --- |
| New world | `CCDSolver::new()` creates a fresh solver |
| Ordinary step | The existing `PhysicsObjects.ccd_solver` is reused |
| `PhysicsObjects::clone` | The solver, including its live cache, is cloned |
| Reset of an empty world | New world objects replace the old objects, including the solver |
| World import | A new wrapper is constructed, then its objects are replaced by the supplied `PhysicsObjects`; the effective solver comes from those objects. For serde-deserialized input, the core's skipped fixed-target cache is absent |

The import distinction matters: constructing a new wrapper does not mean that
an arbitrarily supplied cloned `PhysicsObjects` has a fresh cache. In core
0.35.1, cloning retains the cache and serde omits it. [G2], [R19]

There is also a settings boundary. `RapierPhysicsServerImpl::default` reads
`max_ccd_substeps` once into a private field, and every later `space_step`
copies that field into `SimulationSettings`. The selected source has no later
setter for it. Thus the executed raw fixture's `1 -> 0 -> 1` substep-setting
sequence is not established through ordinary runtime ProjectSettings edits.
The timestep and default space gravity are supplied on each step; they are
different integration inputs from this cached setting. [G3], [G4]

The serialized container differs from the raw core's convenience `PhysicsWorld`.
The selected addon's `SpaceExport` contains `RapierSpaceState` and
`PhysicsObjects`, rather than a core world. Those two exported types do not
contain the server's cached integration parameters. The space's default gravity
direction/value are fields on `RapierSpace`, outside `RapierSpaceState`, and the
next timestep arrives from the caller. Restoring those execution inputs is an
outer integration concern; the raw-core result that its own world serializes
gravity/integration parameters must not be generalized to this addon export.
This identifies an existing container boundary, not a proposed save format.
[G2], [G3], [G4], [G8], [R6]

The old core also skips `solve_continuous` when no body is CCD-active; its
scene-change invalidation signal is consumed only when that pass runs. The
wrapper adds no unconditional per-frame CCD reset. With no fluid work, area
updates or queued velocity edits, ordinary active-body synchronization reads
Rapier poses back into wrapper state rather than mutating every Rapier body.
Those source paths do not provide an independent invalidation barrier. This is
a conditional reachability observation, not an executed constant-setting addon
reproduction. [R17], [R19], [G4], [G6], [G7]

A fresh public velocity or impulse command is a different condition: the
selected wrapper obtains the body with `RigidBodySet::get_mut`, and that public
accessor enqueues it in `modified_bodies`. If the ensuing step runs CCD, it
receives that scene-change signal and re-evaluates the cache. A proposed sequence
that edits a wall while CCD is inactive and then explicitly launches the body
with such a command must not be assumed to reproduce the stale-cache result.
No additional executable control for that sequence was run in this lane.
[G5], [R20], [R17], [R19]

## Relationship to the Renaissance dependency-stall findings

R01 already established that Rayon scopes and joins improve completion and
lifetime reasoning without restricting execution to the target task. Its
counterexamples retain dependent younger jobs, target-claimed-but-running
owners, outside-pool callers, failure and disconnect behavior. This lane does
not rerun or aggregate those synthetic scheduler counts. [C2]

The source facts explain the remaining obligation for a target-specific claim:
the actual deferred BVH task can invoke Parry's nested joins. A known running
owner is not proof that it can finish independently. Pairing target ownership
with **explicitly serial** `optimize_incremental` and
`refit_without_resolve` narrows that obligation. The local BVH fixture compares
actual serialized tree bytes and both ordinary and change-filtered pair
sequences across the 512/2,048 boundaries, and separately checks that the serial
operations do not execute a queued unrelated marker while the other worker is
occupied. An explicit Rayon yield immediately after the serial operations is
the positive control: it executes that same eligible marker while the reserved
worker remains occupied. Both sizes passed on both hosted operating systems.
These finite observations do not establish arbitrary executor liveness.
[P1], [P2], [E4], [E5]

These findings fit the inspected synthesis choice: one main-thread physics
owner, detached value commands/observations, and separate native/Rapier worker
pools. They supply evidence for that owner; they do not select a replacement
architecture. Calling a default serial Parry kernel from an exclusive worker is
a much narrower capability than turning that worker pool into a general Rayon
registry. [C3]

## Hosted kernel evidence

The source-bound campaign at CyberSand commit
`c19fe8bccb1c69bca792464f5d2d26bcf95c8414` completed on both GitHub-hosted Linux
x86_64 and Windows x64/MSVC with Rust 1.100.1. Each host executed 146 child
processes: **146 oracle matches, 24 retained expected query failures and zero
timeouts**. The following counts are per host. [E4], [E5], [E6]

| Experiment class | Processes per host | Observed result |
| --- | ---: | --- |
| Released zero-dt defect | 24 | First refresh has an empty query BVH and zero hits; the next two refreshes recover the declared colliders |
| Collision-only, positive-dt and query-overlay controls | 72 | All three query refreshes satisfy the declared visibility contract; all 24 overlays preserve the next matched full snapshot |
| One-line candidate zero-dt | 24 | All three refreshes retain the declared colliders |
| BVH serial self-controls | 6 | Full serialized tree bytes and ordinary/change-filtered ordered pairs match through six churn cycles |
| BVH serial-versus-parallel APIs | 18 | The same exact byte and pair-order comparisons match through six cycles, including sizes on both sides of the 512/2,048 thresholds |
| Serial queued-marker witness | 2 | The 2,048/8,192-leaf serial operations leave the marker queued; explicit Rayon yield then executes it |
| **Total** | **146** | **24 expected negative controls remain query-contract failures** |

The build/pool profiles are no `parallel` feature and parallel-enabled configured
pools of 1, 2 and 4 workers. Queries use two and 640 colliders with fixed,
kinematic and dynamic bodies. BVH inputs are 1, 512, 513, 2,048, 2,049 and 8,192
leaves, with partial updates, removal and reinsertion. The marker witness uses
a two-worker pool with one worker explicitly occupied. These are functional
checks with unoptimized release code; elapsed process times are not benchmarks.

Across the two hosts, all 146 emitted observation objects match. The BVH byte
and pair-vector equality checks themselves run within each process: those raw
vectors were not exported for a cross-host byte comparison. This evidence also
does not measure adaptive constraint-solver worker participation. [E6]

Both original ZIP archives were downloaded and checked against GitHub's artifact
digests. Every one of the 292 stdout/stderr pairs was rehashed and its JSON
matched to the retained receipt. The actual candidate source bytes are the same
single-line LF change on both platforms. Windows checkout uses CRLF for the
Rust and Cargo files, so some raw source/lock hashes differ: each was matched to
an LF or CRLF transformation of its exact canonical Git blob. Python/patch bytes
remain LF, and the patched Cargo lock content is identical. This normalization
proof is retained without replacing the original hashes. Target binaries are
excluded from the archives; their SHA-256 values are recorded per case. [E6]

## Reproduction and result custody

The fixture source is under
`research/rapier-backend-forensics-001/kernel-parallelism/`:

- `src/query_boundaries.rs`: original zero-dt negative control, collision-only,
  positive-dt and saved-broadphase query-overlay controls.
- `src/bvh_kernels.rs`: real Parry optimize/refit/traversal comparison and the
  restricted non-scheduling serial-kernel witness.
- `case_oracles.py`: shared schema, input, observation-count and outcome checks;
  missing observations cannot pass through an empty `all(...)` reduction.
- `patches/rapier-0.36.1-zero-dt-join.patch`: isolated one-line upstream experiment.
- `run_matrix.py`: pinned source checks, separate patched source copy, 20-second
  outer child deadlines, raw-output hashes and incremental structured receipts.
- `Cargo.lock`: recovered actual resolved dependency graph, retained unchanged.
- `results-linux-x86_64.json`: historical local partial receipt, retained unchanged.

The historical local receipt contains 30 sequential processes: 24 query controls
and six serial-self-control BVH sizes. It does not establish parallel execution.
The completed hosted receipts, original provenance and artifact/hash checks live
in the sibling `kernel-evidence/` directory. The separate joint-filter source,
runner and local receipt live in `collision-semantics/`; its complete hosted
receipts and custody records live in `collision-evidence/`.
[E1], [E4], [E5], [E6], [E7], [E8], [E9], [E10]

Run with Rust/Cargo available and a writable scratch work directory outside
the source tree:

```bash
python research/rapier-backend-forensics-001/kernel-parallelism/run_matrix.py \
  --work-dir /path/to/scratch/kernel-runs \
  --target-dir /path/to/scratch/kernel-target \
  --build-timeout 600 --case-timeout 20 \
  --output /path/to/results.json
```

Use `CARGO_BUILD_JOBS=1` on a resource-constrained shared host. The runner is
portable to native Windows (including the `.exe` suffix); completed hosted
execution is recorded for both Linux x86_64 and Windows x64/MSVC. It does not create a Godot runtime, test a browser,
or measure owner hardware. Original expected query failures remain marked as
query failures even when the negative-control oracle matches. Source build
completion is not a substitute for an executed fixture result. [E1]

The local environment encountered storage exhaustion and executor outages
before the complete matrix. Those failed preparations remain separate from the
subsequent hosted campaign. The runner records completed observations
incrementally. Elapsed times are process receipts, not benchmarks. [E1], [E6]

The separate contact-filter campaign reuses the frozen sibling manifest and lock
in a scratch package:

```bash
python research/rapier-backend-forensics-001/collision-semantics/run.py \
  --work-dir /path/to/scratch/collision-work \
  --target-dir /path/to/scratch/collision-target \
  --build-timeout 600 --case-timeout 20 \
  --output /path/to/collision-results.json
```

## Sources

[R1]: https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/physics_pipeline/mod.rs
[R2]: https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/physics_pipeline/solve.rs
[R3]: https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/mod.rs
[R4]: https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/geometry/broad_phase_bvh/mod.rs
[R5]: https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/physics_pipeline/substep.rs
[R6]: https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/physics_world.rs
[R7]: https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/collision_pipeline.rs
[R8]: https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/geometry/broad_phase_bvh/update.rs
[R9]: https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/geometry/narrow_phase/contacts.rs
[R10]: https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/geometry/narrow_phase/intersections.rs
[R11]: https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/solver/staged_island_solver/init.rs
[R12]: https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/solver/staged_island_solver/sync.rs
[R13]: https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/ccd/ccd_solver.rs
[R14]: https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/query_pipeline.rs
[R15]: https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/geometry/narrow_phase/pair_update.rs
[R16]: https://github.com/dimforge/rapier/commit/79fd711a97fe42e7bd4a17ef48ef2e4e5e967cf6
[R17]: https://github.com/dimforge/rapier/blob/3e12c2679cb1940a876bde93af9cec0cf2f57944/src/pipeline/physics_pipeline/substep.rs
[R18]: https://github.com/dimforge/rapier/blob/3e12c2679cb1940a876bde93af9cec0cf2f57944/src/pipeline/collision_pipeline.rs
[P1]: https://github.com/dimforge/parry/blob/3383f51cbbe9af70565427e7a66c605e1557c1fc/src/partitioning/bvh/bvh_refit.rs
[P2]: https://github.com/dimforge/parry/blob/3383f51cbbe9af70565427e7a66c605e1557c1fc/src/partitioning/bvh/bvh_traverse_bvtt.rs
[P3]: https://github.com/dimforge/parry/blob/3383f51cbbe9af70565427e7a66c605e1557c1fc/src/partitioning/bvh/bvh_tree.rs
[P4]: https://github.com/dimforge/parry/blob/3383f51cbbe9af70565427e7a66c605e1557c1fc/src/partitioning/bvh/bvh_optimize.rs
[G1]: https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/physics_world.rs
[C1]: https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/third_party/patches/rapier-0.35.1-cooperative-bvh-join.patch
[C2]: https://github.com/techrote/cybersand/blob/36676c8747808c64746dc234f3754534adb296fd/research/rapier-renaissance-r01/OWNERSHIP-AND-SHARED-POOL-REVIEW.md
[C3]: https://github.com/techrote/cybersand/blob/98e8bd06eca11b4ef47d6bad99cc9492c37f1d15/docs/architecture/rapier-owned-physics-sessions.md
[U1]: https://github.com/dimforge/rapier/pull/1067
[E0]: ../../../research/rapier-backend-forensics-001/kernel-parallelism/initial-query-observations.json
[E1]: ../../../research/rapier-backend-forensics-001/kernel-parallelism/results-linux-x86_64.json
[E2]: ../../../research/rapier-backend-forensics-001/version-api/evidence.json
[E3]: ../../../research/rapier-backend-forensics-001/version-api/zero-dt-candidate-evidence.json
[E4]: ../../../research/rapier-backend-forensics-001/kernel-evidence/hosted-linux-46558576033.json
[E5]: ../../../research/rapier-backend-forensics-001/kernel-evidence/hosted-windows-46558576033.json
[E6]: ../../../research/rapier-backend-forensics-001/kernel-evidence/comparison-46558576033.json
[E7]: ../../../research/rapier-backend-forensics-001/collision-semantics/local-smoke.json
[E8]: ../../../research/rapier-backend-forensics-001/collision-evidence/hosted-linux-46565889673.json
[E9]: ../../../research/rapier-backend-forensics-001/collision-evidence/hosted-windows-46565889673.json
[E10]: ../../../research/rapier-backend-forensics-001/collision-evidence/comparison-46565889673.json
[E11]: ../../../research/rapier-backend-forensics-001/snapshot-queue-candidate/evidence-hosted-linux.json
[R19]: https://github.com/dimforge/rapier/blob/3e12c2679cb1940a876bde93af9cec0cf2f57944/src/dynamics/ccd/ccd_solver.rs
[R20]: https://github.com/dimforge/rapier/blob/3e12c2679cb1940a876bde93af9cec0cf2f57944/src/dynamics/rigid_body_set.rs
[G2]: https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/rapier_wrapper/physics_world.rs
[G3]: https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/servers/rapier_physics_server_impl.rs
[G4]: https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/spaces/rapier_space.rs
[G5]: https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/rapier_wrapper/body.rs
[G6]: https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_body.rs
[G7]: https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_collision_object_base.rs
[C4]: https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/third_party/rapier-bvh-build.lock.json
[E12]: ../../../research/rapier-backend-forensics-001/ccd-cache-crossing/evidence-hosted-linux.json
[G8]: https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/spaces/rapier_space_state.rs
