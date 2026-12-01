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
| What state is serializable? | With serde enabled, bodies/colliders, arenas, joints, persistent islands, broad/narrow phases and integration policy are serialized; 0.36 adds soft bodies. Pipeline execution/work buffers, pools, callback objects and dispatcher implementations are omitted or supplied separately. Capture timing matters. | [State boundary](version-api.md#serialization-boundaries) |
| What should CyberSand reconstruct? | The owner's durable authored/native state can recreate supported geometry, body/joint definitions and application identities in new Rapier arenas. Broad/narrow-phase bookkeeping, contacts, warmstarts and sleep/island history are derived runtime state. Reconstructing visible state is a semantic restart, not a promise of exact solver continuation. | [Reconstruction experiment](version-api.md#executable-evidence) |
| What parallel kernels exist? | Parallel broadphase AABB/pair work, rigid-contact/intersection work, body energy/force work, CCD mapping, the staged constraint solver and deferred BVH optimization. Some enter nested Rayon operations. Persistent sleeping islands are not an exposed application job API. | [Scheduling topology](kernel-parallelism.md#actual-scheduling-topology) |
| What can run sequentially? | The complete core step without `parallel`; default query traversals; public Parry serial optimize/refit/traversal operations; a full collision-only pipeline in a nonparallel build. One-worker Rayon is a different execution contract and still retains scheduler entry points. | [Public boundaries](kernel-parallelism.md#which-operations-are-actually-available-without-an-internal-fork) |
| What Web limitations are real? | Worker startup/progress, shared memory and hosting, SIMD target flags, allocator/pointer width and the Godot Emscripten ABI. Both inspected upstream Godot Web recipes omit Rapier `parallel`, including the pthread-enabled recipe. Ordinary rigid physics semantics need not change. | [Platform matrix](platform-capability.md#capability-matrix) |
| Which assumptions conflict with CyberSand's scheduler? | Rayon joins/scopes can run eligible unrelated jobs; a detached BVH producer can itself schedule nested joins. Configured pool size is not proof of available worker capacity. Raw Rapier requires exclusive mutable world access but has no intrinsic Godot main-thread dependency; that ownership requirement belongs to the integration. | [Dependency-stall relationship](kernel-parallelism.md#relationship-to-the-renaissance-dependency-stall-findings), [platform analysis](platform-capability.md) |

## Most consequential new state-boundary result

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
are part of the calculation. The synthesis team's target-specific claim plus
finite serial kernel is consistent with this source; claiming an internally
scheduling producer is insufficient. [Actual task topology](kernel-parallelism.md#actual-scheduling-topology)

Neither pool size nor a Web Worker count measures actual solver participation.
The staged solver adapts its worker count to workload. The platform specimen
compares configured feature/pool profiles and their traces, not a claim that
every configured worker executes constraints. The addon's process-wide pool
also sizes itself on first use and assumes spaces are stepped one at a time.
[Platform limits](platform-capability.md), [addon pool source](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/physics_world.rs)

## Experimental evidence and its limits

| Evidence family | What was actually established | Important limit |
| --- | --- | --- |
| Version/API | Both raw step signatures compiled; same-version continuation, reconstruction, two transfer directions, sleeping/forces and CCD controls executed | Raw Linux f32/2D core fixture, not the original complete addon dependency graph |
| Snapshot repair | Released zero-dt tree loss reproduced; isolated one-line candidate retained all 128 queries and ordinary snapshot continuation | Sequential functional candidate; separate optimization profile and no production patch adoption |
| Sequential/parallel step | Eight Linux processes, 128 bodies and 768 steps each, matched the specified bit digest in sequential and configured 1/2/4-worker profiles | Finite fields/fixture, not universal determinism, speedup or arbitrary scheduler liveness |
| Queries/BVH | Query-refresh and real Parry kernel fixtures preserve explicit positive/negative controls | Read the [kernel receipt](../../../research/rapier-backend-forensics-001/kernel-parallelism/results-linux-x86_64.json) for completed arms; interrupted builds are not cases |
| Addon lifecycle | Fresh pinned-Godot official/selected-runtime comparisons isolate compound mutations and actual falling-body contact | The [lifecycle report](addon-lifecycle.md) separates binary comparison from an unqualified source-patch candidate |
| Platform/build | Target profiles, feature rejection, allocator observations and bounded raw-WASM attempts are recorded separately | Raw Wasm, Godot side-module/browser behavior and physical Windows acceptance are separate evidence classes |

Sleeping is observable physics state: explicit sleep zeros velocity; wake flags
and persistent forces affect later motion. In both tested versions automatic CCD
protected the fast body against a fixed target even without the bullet flag;
the kinematic-target control required that flag. Setting zero CCD substeps let
the fixture tunnel. These are useful source-specific controls, not a replacement
for the product's motion/geometry tests. [Detailed results](version-api.md#executable-evidence)

The platform fixture also counted late-step allocations: 257 allocation calls in
the last 64 sequential ticks and 614 in each parallel profile, despite 125 of
128 bodies sleeping at the end. Buffer reuse is real, but an allocation-free warm
step is not a general guarantee. [Allocator observations](platform-capability.md#allocation-footprint-and-deployment)

## Handoff, reproducibility and remaining qualification

The [fixture index](../../../research/rapier-backend-forensics-001/README.md)
routes four isolated experiment directories with three locked Cargo graphs,
bounded process runners, source hashes, compact results and preserved candidate
diffs. Build outputs, downloaded runtimes and caches stay outside application
source. Exactly three specialist lanes handled version/API, kernel scheduling
and platform capabilities; the principal reviewed the boundary claims, added
addon lifecycle controls and reconciled the evidence with the architecture owner.

Promotion still requires the owner's selected scope: adapter lifetime and update
regressions; equivalent deferred-join liveness evidence; custom shape/dispatcher
capture boundaries if opaque snapshots are desired; exact Windows/Godot/Web
artifact qualification; and actual physical owner acceptance. Existing R01/R02/R03
and #808 reports remain evidence under their original source identities. Their
results are not added to this mission's fresh case counts.

No production source, runtime pin, selected library, default setting or save
schema is changed. Repository documentation routes are additive research routes.
The branch remains **Research / Draft-HOLD**; publication, review, architecture
adoption and merge are separate decisions.
