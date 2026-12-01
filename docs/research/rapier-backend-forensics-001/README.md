---
title: Rapier backend forensics — evidence handoff to Renaissance synthesis
status: Current
document-kind: research
scope: Upstream Rapier source, isolated prototypes and migration evidence for RAPIER-BACKEND-FORENSICS-001; Research/Draft-HOLD, with production architecture owned by RAPIER-RENAISSANCE-SYNTHESIS-001
canonical-for: [rapier-backend-forensics-handoff]
last-reviewed: 2026-12-01
related-documents: [version-api.md, kernel-parallelism.md, platform-capability.md, addon-lifecycle.md, ../../decisions/ADR-009-rapier-2d-rigid-body-backend.md]
---

# Rapier backend forensics: synthesis handoff

**Consider upstream Rapier 0.36.1 as the next migration research target, while
retaining CyberSand's selected repaired Godot Rapier 0.35.2 backend.** The selected
addon contains core Rapier 0.35.1; addon and core version numbers are different
identities. The migration exposes real API changes and useful capabilities, but
does not automatically remove the deferred-BVH liveness problem or the newer
addon's compound-lifetime regression. [Version identities](version-api.md#version-identities)
and [lifecycle evidence](addon-lifecycle.md) establish those distinctions.

The architecture owner remains **RAPIER-RENAISSANCE-SYNTHESIS-001**. Its
[PR #825](https://github.com/techrote/cybersand/pull/825), rechecked at
`98e8bd06eca11b4ef47d6bad99cc9492c37f1d15`, retains one main-thread owner per
space, strict generation-fenced value commands, detached observations and
separate native/Rapier pools. Initial intake inspected its earlier
`2266f547aa4e299e34c94ff17c723428b4b3c691` head; the later decision is unchanged.
This dossier supplies facts and small experiments to that decision. It creates
no production bridge, executor, save format or backend selection.

## Answers for the architecture team

| Question | Evidence-backed answer | Detailed evidence |
| --- | --- | --- |
| Which version should be considered? | Core/addon 0.36.1 with Parry 0.31.1 is the latest stable combination observed on 1 December 2026. Keep the repaired selected addon 0.35.2/core 0.35.1 as the control. Addon 0.35.3/0.35.4 retain core 0.35.1 under their original locks. | [Version map](version-api.md#version-identities) |
| What migration breaks? | Low-level step/remove/CCD signatures gain soft-body state; contact data, hooks, solver flags, event handlers and body-kind matches change; Parry query results gain sub-shape identity. Contact-force accounting and joint behavior also change. Opaque snapshots rejected both version crossings tested. | [Concrete migration map](version-api.md#concrete-migration-map) |
| What state is serializable? | In raw core `PhysicsWorld` with serde enabled, bodies/colliders, arenas, joints, persistent islands, broad/narrow phases and integration policy are serialized; 0.36 adds soft bodies. Pipeline execution/work buffers, pools, callback objects and dispatcher implementations are omitted or supplied separately. Pending joint-connectivity queues are skipped; a clean-looking public return is not sufficient to establish a complete capture. | [State boundary](version-api.md#serialization-boundaries) |
| What should CyberSand reconstruct? | The owner's durable authored/native state can recreate supported geometry, body/joint definitions and application identities in new Rapier arenas. Broad/narrow-phase bookkeeping, contacts, warmstarts and sleep/island history are derived runtime state. Reconstructing visible state is a semantic restart, not a promise of exact solver continuation. | [Reconstruction experiment](version-api.md#executable-evidence) |
| What parallel kernels exist? | Parallel broadphase AABB/pair work, rigid-contact/intersection work, body energy/force work, CCD mapping, the staged constraint solver and deferred BVH optimization. Some enter nested Rayon operations. Persistent sleeping islands are not an exposed application job API. | [Scheduling topology](kernel-parallelism.md#actual-scheduling-topology) |
| What can run sequentially? | The complete core step without `parallel`; default query traversals; public Parry serial optimize/refit/traversal operations; a full collision-only pipeline in a nonparallel build. Collision-only processing is mutable and has distinct joint-filter semantics. One-worker Rayon is a different execution contract and still retains scheduler entry points. | [Public boundaries](kernel-parallelism.md#which-operations-are-actually-available-without-an-internal-fork) |
| What Web limitations are real? | Worker startup/progress, shared memory and hosting, SIMD target flags, allocator/pointer width and the Godot Emscripten ABI. Both inspected upstream Godot Web recipes omit Rapier `parallel`, including the pthread-enabled recipe. Ordinary rigid physics semantics need not change. | [Platform matrix](platform-capability.md#capability-matrix) |
| Which assumptions conflict with CyberSand's scheduler? | Rayon joins/scopes can run eligible unrelated jobs; a detached BVH producer can itself schedule nested joins. Configured pool size is not proof of available worker capacity. Raw Rapier requires exclusive mutable world access but has no intrinsic Godot main-thread dependency; that ownership requirement belongs to the integration. | [Dependency-stall relationship](kernel-parallelism.md#relationship-to-the-renaissance-dependency-stall-findings), [platform analysis](platform-capability.md) |

## Deferred-tree state boundary

The zero-duration early-return regression was introduced in 0.36.0 and remains
in 0.36.1; selected core 0.35.1 does not contain that early return.
[Introducing commit](https://github.com/dimforge/rapier/commit/79fd711a97fe42e7bd4a17ef48ef2e4e5e967cf6)

Released core 0.36.1 can return from a zero-duration step while its BVH is owned
by the nonserialized physics pipeline. This occurs in a **sequential** build:
the pending work can remain in the inline task slot. The serializer correctly
serializes the broadphase it receives, but that broadphase is temporarily empty.
This is a pipeline completion defect, not evidence that serde necessarily
captures all state at every public return. [Source and ownership sequence](kernel-parallelism.md#the-zero-dt-tree-ownership-defect)

The retained 128-collider experiment distinguishes a merely delayed query tree
from actual snapshot loss:

| Boundary | Released 0.36.1 | Isolated one-line candidate |
| --- | ---: | ---: |
| Live-position queries after zero-dt step | 0/128 | 128/128 |
| Queries immediately after deserialization | 0/128 | 128/128 |
| Queries in restored world after positive step | 0/128 | 128/128 |
| Queries in original unsaved world after positive step | 128/128 | 128/128 |

The [candidate diff](../../../research/rapier-backend-forensics-001/kernel-parallelism/patches/rapier-0.36.1-zero-dt-join.patch)
adds `join_deferred_bvh_optimize` before the early return. A separate source copy
was audited: exactly one line differs among 239 core source files. The
[candidate receipt](../../../research/rapier-backend-forensics-001/version-api/zero-dt-candidate-evidence.json)
also retains an exact 240-step ordinary snapshot continuation. Its core was
compiled at opt-level 0 to fit the shared cloud host, while the stock comparison
used opt-level 2. This is functional evidence, not a performance result.

**This candidate does not repair the blocking parallel receive.** The zero-dt
ownership repair and CyberSand's existing cooperative deferred-join repair answer
different questions. Neither finite success nor a larger pool establishes general
executor liveness. [Kernel analysis](kernel-parallelism.md)

## Continuation, reconstruction and migration are different contracts

After 96 warm-up steps, full same-version snapshots reproduced body bits and
all serialized world bytes for 240 subsequent steps in both core 0.35.1 and
0.36.1. The fixture uses seven standard-shape bodies and one revolute joint,
fixed inputs/order and a completed positive-time capture. It does not establish
arbitrary callback, custom-shape, pending-edit or version compatibility.
[Completed raw-core receipt](../../../research/rapier-backend-forensics-001/version-api/evidence.json)

Reconstruction from explicit stable application IDs and body/joint data matched
initial pose, velocity, sleep state and mass, and changed at least one raw handle.
It then diverged from the original world on the first continuation step. Two
independently reconstructed worlds did repeat exactly for 240 steps. Explicit
semantic transfer worked in both version directions; bounded decoding of opaque
binary snapshots rejected both. Preserving a meaningful initial scene and
preserving the solver's exact future are therefore separate outcomes.
[State and reconstruction details](version-api.md#serialization-boundaries)

The source also exposes an inherited adapter assumption: core 0.36.1 supplies
`NarrowPhase::set_query_dispatcher`, while the addon's import comment says no
setter exists. Rebinding without discarding the contact graph compiled in the
fixture. It is only one part of a custom-shape import solution: generic Parry
deserialization rejects custom shared shapes, and custom contact workspace
codecs have separate limits. A setter alone does not qualify separation-ray
snapshots. [Dispatcher and custom-shape analysis](version-api.md#inherited-assumptions)

## Pending edits and joint behavior

The hosted pending-state matrix covers 27 edits, two capture boundaries and two
core versions: **108 case records on each OS**. All 54 completed-step captures
on each OS matched serialized continuation for 120 steps in those cases.
Pending joint insertions, removals, rewires and multibody lifecycle changes can
instead lose queued island-connectivity edits in both versions. The island
partition can differ on step 1 while visible body differences wait until a
delayed wake on step 61. A no-motion interval is therefore insufficient evidence
that the snapshot retained the pending edit. Public re-marking repairs only a
subset of the tested 0.36.1 cases. [Pending-state evidence](version-api.md#pending-edits-are-a-separate-capture-boundary)

The original, unsnapshotted worlds expose a separate migration behavior: six of
54 old/new endpoints differ after joint enable/disable edits. Core 0.35.1 can
retain stale island membership, unnecessarily waking a disabled joint's other
body or letting an enabled joint's stimulated body move alone. Core 0.36.1
corrects those tested relationships. Matching a snapshot to a buggy original is
not proof of intended joint semantics. [Version comparison](../../../research/rapier-backend-forensics-001/snapshot-queue-candidate/original-version-comparison.json)

The isolated source experiment now confirms this serialization cause: all 80
stock/candidate cases satisfy their preconditions. Stock reproduces six pending
serialized divergences in 0.35.1 and nine in 0.36.1; preserving the skipped queues
removes every divergence in all 40 candidate cases. The paired original worlds match at the measured pre-edit and final
observations in all 40 pairs; intermediate original-versus-original frames
were not compared. This deliberately alters the experimental wire layout and
does not fix the older original world's enabled-joint behavior.
[Queue candidate](../../../research/rapier-backend-forensics-001/snapshot-queue-candidate/README.md),
[source-bound hosted run](https://github.com/techrote/cybersand/actions/runs/46565889653)

**Even a completed positive step is not a universal snapshot-fidelity boundary.**
The old core can retain a stale CCD fixed-target cache after a wall moves during
a step with `max_ccd_substeps = 0`. Its original live world lets the projectile pass the moved
wall to x approximately 5.00000048 after CCD is re-enabled with
`max_ccd_substeps = 1`; the restored world rebuilds the skipped cache
and clamps it near x=2.43499994. Copying the original live CCD solver into the
restored world reproduces the original for all six continuation steps. Both
positive controls and all 0.36.1 controls agree. This is a raw-core witness of
restore repairing stale runtime state, rather than a reason to persist the stale
cache. [CCD-cache control](../../../research/rapier-backend-forensics-001/ccd-cache-crossing/README.md)

The selected addon caches its CCD setting at startup; ordinary runtime settings
edits do not establish the same sequence. Its public velocity/impulse setters
also mark bodies modified, which re-evaluates the cache if the next step runs
CCD. No constant-setting addon failure is claimed. Its `SpaceExport` is also
narrower than raw core `PhysicsWorld`: server integration settings and per-space
default gravity are not included in that exported state. [Selected wrapper scope](kernel-parallelism.md#selected-addon-ccd-lifetime-and-settings)

## Feature profiles and exported numeric values

The [feature-crossing campaign](../../../research/rapier-backend-forensics-001/snapshot-feature-crossing/README.md)
executed six captures and 18 replay processes across sequential and parallel
builds of both cores. All decodes, immediate reserializations and 240 subsequent
body and full-world serialized frames matched within each version. The Cargo
graph audit found only the five expected Rayon/Crossbeam additions. Configured
capacity four does not establish that four solver workers ran in this small
scene, and this was a native Linux exchange, not a native/WASM snapshot transfer.

The [Windows addon campaign](platform-capability.md) repeated all four source
variants and 360 processes. Its 24/66/78/90 progression matches Linux. After excluding exactly `godot`, `thread_environment` and
`thread_name_counts`, parsed JSON agrees for 318 of 360 paired observations;
42 remain unequal. A
separate [runtime-only bit-export witness](../../../research/rapier-backend-forensics-001/platform-bit-export/README.md)
reused the archived binaries for 32 processes and directly encoded the retained
Godot Variant values after the original output and cleanup. All 4,048 numeric
field pairs have equal f64 bytes and equal f32 projections, while default JSON
still differs in 14 of 16 pairs. Seven explicit f32 constants reproduce the
formatting difference. For example, the same value 751.3326416015625 prints as
751.332641601562 on Linux and 751.332641601563 on Windows in this path.

That result establishes a formatter boundary for these observations. It does
not erase the original exact-JSON failures, inspect all internal state or explain
the architecture owner's separate coupled Windows/Linux rest differences.

## Scheduling facts that constrain integration

The current selected core already has the major 0.35 sleeping/solver rewrite:
persistent connected sleep islands, a staged solver for the awake set, ordinary
four-lane SIMD, optional Rayon and enhanced determinism. An upgrade to 0.36 does
not newly acquire those capabilities. The internal staged solver and contact
computation are not public pluggable kernels. Public serial Parry operations are
a much narrower useful boundary. [Version analysis](version-api.md#inherited-assumptions)

The actual deferred maintenance body can enter nested Parry refits above 2,048
leaves. Parallel BVTT traversal has a separate 512-leaf threshold. The original
logical maintenance/join point matters because pair ordering and change flags
are part of the calculation. R01's bounded target-specific claiming result
depends on a finite producer that does not schedule other work; the public serial
Parry kernels explain that narrower capability. The closed synthesis selection
retains separate pools. Claiming an internally scheduling producer is insufficient.
[Actual task topology](kernel-parallelism.md#actual-scheduling-topology)

Serial substitution must also preserve the operation's semantics:
`refit_without_resolve` retains change flags that ordinary `refit` resolves.
The BVH itself serializes optimizer cursors and free-slot reuse order because
they affect future topology. Rebuilding the same AABBs does not reconstruct
that entire continuation state. [Kernel and state details](kernel-parallelism.md)

Neither pool size nor a Web Worker count measures actual solver participation.
The staged solver adapts its worker count to workload. The platform specimen
compares configured feature/pool profiles and their traces, not a claim that
every configured worker executes constraints. The 0.36.1 addon's process-wide pool
also sizes itself on first use and assumes spaces are stepped one at a time.
[Platform limits](platform-capability.md), [addon pool source](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/physics_world.rs)

Collision-only processing is not a neutral query refresh. In the hosted joint
fixtures it creates contacts and `Started` events despite the joint disabling
contacts; the next full step removes them and emits `Stopped`. Whole-world
snapshot bytes differ even when the measured motion fields agree. The
saved-broadphase query overlay controls preserve the next full snapshot. The
0.36.1 wrapper's saved pre-query tree is itself serialized state while that overlay is
pending. [Query and collision semantics](kernel-parallelism.md#query-overlay-and-collision-only-semantics)

## Experimental evidence and its limits

| Evidence family | What was actually established | Important limit |
| --- | --- | --- |
| Version/API | Both raw step signatures, baseline state controls and all 108 pending-state cases executed on Linux and Windows; 118 exported JSON reports agree across OS | f32/2D raw-core fixtures, not the complete coupled addon/application graph |
| Snapshot repair | Released zero-dt tree loss reproduced; isolated one-line candidate retained all 128 queries and ordinary snapshot continuation | Sequential functional candidate; separate optimization profile and no production patch adoption |
| Sequential/parallel step | Sixteen native processes on Linux/Windows plus six raw-WASM replays match every recorded tick: 128 bodies, 768 steps, final digest `21f0cccee30b7cfe` | Finite fields/fixture, not universal determinism, speedup, coupled application lockstep or arbitrary scheduler liveness |
| Queries/BVH | 292 hosted kernel controls match their oracles, including 48 expected zero-dt failures; another 48 collision-policy cases include eight expected joint-filter negatives. Every paired Linux/Windows observation agrees | Expected backend failures remain negative results; no timeout occurred in either finite corpus |
| Addon lifecycle | 180 initial Linux binary-comparison processes plus 720 controlled source-variant processes across Linux and Windows isolate lifetime, placement and geometry-refresh defects; each OS reproduces the 24/66/78/90 correct-result progression | Four actual release builds per OS; finite RID-level Godot fixtures, not production or physical-owner acceptance |
| Feature-crossing snapshots | Six captures and 18 replay processes cover both cores with sequential, parallel-capacity-1 and parallel-capacity-4 builds; every initial state and 240 body/serialized-world continuation frames agree within each core version | Native Linux seven-body fixture; six same-profile controls and 12 cross-profile transfers, not an actual native-to-WASM snapshot exchange |
| Cross-host numeric export | After the three declared metadata exclusions, addon observations match exactly in 318/360 pairs; 42 JSON inequalities remain. A separate 32-process witness matches all 4,048 retained-value f64 byte pairs and f32 projections | This explains the isolated decimal-format boundary; no claim about hidden solver state or the synthesis owner's coupled fixture |
| Platform/build | Native Windows execution, Linux execution, three raw-WASM builds, SIMD feature checks and allocator observations completed | The original Linux job failed three signed-integer trace checks; corrected-wrapper replay is separately recorded. Five actual browser cases separately establish contact-worker participation and the hosting refusal boundary |

Sleeping is observable physics state: explicit sleep zeros velocity; wake flags
and persistent forces affect later motion. In both tested versions automatic CCD
protected the fast body against a fixed target even without the bullet flag;
the kinematic-target control required that flag. Setting zero CCD substeps let
the fixture tunnel. These are useful source-specific controls, not a replacement
for the product's motion/geometry tests. [Detailed results](version-api.md#executable-evidence)

The platform fixture also counted late-step allocations: 257 allocation calls in
the last 64 sequential ticks, 614 in the native parallel profiles and 613 in
the raw-WASM parallel-feature fallback, despite 125 of
128 bodies sleeping at the end. Buffer reuse is real, but an allocation-free warm
step is not a general guarantee. [Allocator observations](platform-capability.md#allocation-footprint-and-deployment)

## What Web actually permits

The raw unadapted WASM build with `parallel` enabled executed through a
one-worker fallback. The separate worker-adapted browser specimen shows actual Rapier narrowphase participation across workers: both four-worker repetitions recorded 20,480 Rapier contact-filter
calls spread across all four worker indices, with zero on the coordinator.
One-worker repetitions executed the same number on their single worker.
Instrumented and uninstrumented diagnostic worlds used the same contact-recycling
setting and produced identical recorded trajectories. [Browser evidence](platform-capability.md)

The four browser repetitions also reproduce the original 128-body, 768-step
control trace, joining the sixteen native and six corrected raw-WASM traces.
That equality is a finite observation under pinned inputs and build profiles.
It does not establish universal lockstep or explain the synthesis owner's
retained coupled-platform rest differences.

Nonisolated hosting instantiated the module and then explicitly refused shared
memory transfer with a `DataCloneError`. The diagnostic's
`instanceof SharedArrayBuffer` result there is inconclusive because the constructor
is hidden. The isolated cases used COOP/COEP and actual worker-backed shared
memory. [Independent review](../../../research/rapier-backend-forensics-001/wasm-threads/README.md)

The inspected Godot Web recipes still omit Rapier `parallel`; a threaded host
build alone does not enable that feature. The raw module and the Godot Emscripten
side-module ABI remain separate deployment artifacts. [Platform matrix](platform-capability.md#capability-matrix)

## Handoff, reproducibility and remaining qualification

The [fixture index](../../../research/rapier-backend-forensics-001/README.md)
routes the isolated baseline and follow-on experiments with locked Cargo graphs,
bounded process runners, source hashes, compact results and preserved candidate
diffs. Build outputs, downloaded runtimes and caches stay outside application
source. Exactly three specialist lanes handled version/API, kernel scheduling
and platform capabilities; the principal reviewed the boundary claims, added
addon lifecycle controls and reconciled the evidence with the architecture owner.

The [campaign index](../../../research/rapier-backend-forensics-001/campaign-index.json)
records exact executed commits, trees, locks, jobs and artifact identities for
16 separately scoped entries. The privately delivered original-evidence bundle
preserves 16 unchanged Actions archives and 4,187 member hashes beyond their
hosted retention window. The [retention receipt](../../../research/rapier-backend-forensics-001/evidence-retention.json)
identifies the 45,642,110-byte bundle by SHA-256
`96af689d451fc9e234ab3db79c91b6d62e4c9a858cbe540a8114125c1cb13ee3`.

The completed Windows addon campaign qualifies the same finite source-patch
controls as Linux. Promotion still requires the owner's selected scope:
application-level lifetime/update regression coverage; equivalent deferred-join
liveness evidence; custom shape/dispatcher capture boundaries if opaque snapshots
are desired; the actual Godot Web export artifact; and physical owner acceptance. Existing R01/R02/R03
and #808 reports remain evidence under their original source identities. Their
results are not added to this mission's fresh case counts.

No production source, runtime pin, selected library, default setting or save
schema is changed. Repository documentation routes are additive research routes.
The published [PR #836](https://github.com/techrote/cybersand/pull/836) remains
**Research / Draft-HOLD**. Review, architecture adoption and merge are separate
decisions. The architecture owner was rechecked at the same `98e8bd06` qualified
source; its selected design remains closed unless falsified.
