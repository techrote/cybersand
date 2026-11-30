---
title: RAPIER-RENAISSANCE-002 structural mechanics dossier
status: Current
document-kind: reference
scope: Draft/HOLD source investigation and isolated research apparatus; no production qualification
canonical-for: [rapier-renaissance-002-structural]
last-reviewed: 2026-11-30
related-documents: [../README.md, physics-protocol.md, outage-and-evidence.md]
---

# Structural mechanics, geometry and lifecycle

**Draft/HOLD applied research.** CyberSand needs a backend that can install changing pixel-derived geometry without losing authority, inventing mass, leaving stale contacts or turning local erosion into an unbounded amount of interface work. The present application already makes several deliberate bounded-work choices; those choices must be understood before proposing alternatives.

## Navigation

- [Contact refresh findings](contact-refresh-findings.md): mass-only Cargo changes reproduce signed support errors; boundary queries and two contact-refresh controls distinguish the cause.
- [Extended findings](extended-findings.md): actual pin loss despite nominal PIN, repeated erosion, per-chunk terrain cost, area-limited splitting and the sliding control.
- [Initial measured findings](measured-findings.md): retained single-edit timing, exact covers, native phases, fragmentation and capacity evidence before the deeper quality controls.
- [Backend requirements and opportunities](requirements-and-opportunities.md): mandatory outcomes and qualified successor hypotheses.
- [Future workloads and successor missions](future-structural-workloads.md): structures, fragments, vehicles, ships, deformable systems and persistent worlds, with measured limits separated from forecasts.
- [Owner package](owner-package/rr002-structural-owner-20261130-1656.zip): frozen source and bounded Linux/Windows research runner; separately verified Godot/addon required.
- [Extended evidence inventory](evidence/extended-01/archive-inventory.json): hashes for every retained trace and source capsule; [compact independent reduction](evidence/extended-analysis.json.gz).
- [Physics experiment protocol](physics-protocol.md): controlled geometry, mechanical checks, timing boundaries and variant limitations.
- [Execution reset and evidence retention](outage-and-evidence.md): distinguishes surviving transcript observations from reproducible fresh raw measurements.
- [Portable source manifest](../../../../tools/rapier_renaissance_002/structural/frozen/manifest.json): byte identities of the frozen public source and accepted runtime provenance.
- [Research runner](../../../../tools/rapier_renaissance_002/structural/run_physics.py): compiler-free Godot/PhysicsServer apparatus for Linux and Windows.

## Exact scope and identities

Accepted main is `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. It contains the existing terrain/ordinary-body implementation but no ObjectShard M4 implementation. Supplementary ObjectShard source is the public, unmerged PR #797 head `eac25f8f8994ec4d2f52a35862a5ca18b6f1f275`. The local unpublished descendant initially inspected was not silently substituted for that public identity.

The runtime control is Godot `4.7.stable.official.5b4e0cb0f`, Godot Rapier addon `v0.35.2`, with the qualified cooperative deferred-BVH join repair. The recorded crate is `rapier2d 0.35.1`; the addon version and crate version are different identities. Accepted Linux SHA-256 is `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`; accepted Windows SHA-256 is `b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7`. Frozen per-platform provenance accompanies the instrument; no runtime is rebuilt or relabelled.

The isolated physics instrument executes the supplementary bridge against that accepted runtime. It does not instantiate the native material owner, main Workbench scheduler, cellular coupling, ObjectShard motion recovery transaction or presentation. Its results answer bridge/backend questions; they are not full M4 qualification or owner Windows measurements.

## Representation and authority

Native ObjectShard cells own material payloads, roles and semantic clocks. A geometry publication carries a revision, digest, exact nonoverlapping rectangle cover, mass, centre of mass and inertia. Godot owns the corresponding live RIDs and their mechanical pose; an explicit acknowledgement barrier joins the two authorities. A stale generation, mismatched payload, unavailable capacity or incomplete physics installation must not become an accepted material transfer. [Registry source](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/native/src/object_shard.cpp), [coordinator source](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/native/src/object_shard_coordinator.cpp), [physics bridge](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/godot/scripts/object_shard_physics_bridge.gd).

Collision geometry includes structural cells. Lodged Sand cargo contributes unit mass without becoming a structural collider; Fire/Smoke products retain material ownership but have zero mechanical mass. Each structural or cargo unit contributes square-cell intrinsic inertia `1/6` in cell units, plus its squared offset from the centre of mass. This is an explicit mechanical material model, not a backend density calculation. A change between admitted structural materials may leave geometry/mass unchanged by design. Future material-dependent density would therefore change the native model and persistence contract, not merely a solver setting. [Mass construction and role handling](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/native/src/object_shard.cpp).

The canonical cover merges exact horizontal structural runs only when their spans match on adjacent rows. It preserves holes and thin material, is deterministic for a given mask, and does not approximate the union. A geometry rebuild also performs connectivity discovery, mass/COM/inertia scans and digest work. Calling all measured rebuild time "rectangle decomposition" would misidentify the computation. [Geometry implementation](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/native/src/object_shard.cpp).

## Bounded capacities are separate contracts

| Context | Relevant bounds | Consequence |
| --- | --- | --- |
| Storage library hard ceilings | 64 shards; 65,536 cells per shard; 4,096 shapes per shard; 4,096 edit cells | A library maximum is not an attached M4 runtime allowance. |
| Ordinary standalone defaults | 3 shards; 4,096 area per shard; 12,288 total retained area; 256 shapes | Laboratory defaults differ from the live attached path. |
| Public attached M4 source | 16 shards; 16,384 bounding-box area per shard; total area bounded by `min(65,536, world area)`; 512 shapes | Bounding-box budget and shape budget can independently refuse a body or split. |
| ObjectShard physics bridge | 512 shapes per body; runtime body capacity explicitly configured | The bridge's default three-body constant is not proof that attached M4 admits only three bodies. |
| Accepted Workbench authoring | 32,768 input rectangles/stamps | Preserve this separate authoring contract; it is not the per-shard collider cap. |

Sources: [storage limits](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/native/include/cybersand/object_shard.hpp), [attached configuration](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/godot/native_extension/cyber_native_cell_world.cpp), [bridge limits](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/godot/scripts/object_shard_physics_bridge.gd). Capacity limits must not be increased merely to make a research fixture pass.

## Geometry mutation is already partly incremental

Accepted-main terrain is chunked at 64 cells and already matches exact rectangle multisets, retains unchanged shape handles, removes changed shapes in reverse server-index order and appends new shapes. It tracks canonical packet order separately from actual server order. Dirty-chunk preparation is also present. "Add terrain shape reuse" is therefore not a new opportunity. [Accepted terrain bridge](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/rapier_physics_bridge.gd).

The supplementary ObjectShard bridge retains shapes when the rectangle packet is unchanged, including a mass-only cargo update. When rectangles change, it reserves the replacement shapes, clears all old attachments, installs the new cover, explicitly installs mass properties, preserves the old pose and remaining rigid velocity field, frees old shapes and wakes the body. Native batch erosion already preflights the exact post-edit cover before debiting any material, then performs one rebuild. Comparing 32 acknowledged single-cell edits with one 32-cell batch characterizes existing transaction granularity; it does not discover a missing batching implementation. [Bridge mutation](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/godot/scripts/object_shard_physics_bridge.gd), [batch erosion](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/native/src/object_shard.cpp).

The research compares unchanged publication, current full replacement, exact shape reuse, reverse-index full removal, and detached-body rebuilding. The last three are isolated hypotheses. Preserving a shape RID does not prove that contact manifolds survive: body-level mass/COM, pose writes and waking still affect the backend. The extended cases now demonstrate both a retained-contact COM error and actual pin loss on detachment. Neither faster method is qualified by its initial one-edit timing. [Contact findings](contact-refresh-findings.md), [constraint findings](extended-findings.md).

## Fragmentation and structural quality

A split stages one complete disconnected island before moving authority. The largest island remains in the parent; the next largest becomes a child, with deterministic row-major ties. A bounded nearest-island flood assigns products and cargo to one exact owner. The child gets compact bounds plus a one-cell halo where available; the parent retains its old bounding box and local origin. Thus repeated erosion can leave a small occupancy in a large retained domain. That is a real memory/workload dimension distinct from body count. [Fragment staging and commit](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/native/src/object_shard.cpp).

The child world origin is the rotated offset of its new local bounds. Its centre-of-mass velocity follows the parent's rigid field:

`v_child = v_parent + omega × R(c_child - c_parent)`.

The parent receives the analogous COM correction when material leaves. Keeping the old COM velocity after asymmetric removal would alter velocities at all surviving points. Conservation checks must include removed material or compare only the surviving domain; demanding unchanged total momentum after authored deletion would be the wrong oracle. Existing coordinator tests already verify staged ownership, exact clocks, rigid-field inheritance and total linear momentum across a pure split. Angular momentum and kinetic-energy closure are useful additional research observables. [Existing split test](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/native/tests/test_object_shard_coordinator.cpp).

When a split is refused for capacity, the source deliberately retains the whole compound body and continues simulation. Its disconnected pieces remain mechanically locked together until a slot becomes available. This is an explicit bounded lifecycle compromise, independent of the solver's ability to simulate more bodies. Existing tests retain exact material and recover after an empty blocker is physically retired and its draining carrier reclaimed on a subsequent semantic interval. [Capacity deferral](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/native/src/object_shard_coordinator.cpp), [capacity recovery test](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/native/tests/test_object_shard_coordinator.cpp).

Reabsorption is explicit authoring conversion, not automatic disposal of small, sleeping or off-screen fragments. It requires low linear/angular motion, a near-quarter-turn orientation, checked destinations and compatible event state. Its source thresholds are `speed <= .25`, `abs(omega) <= .01`, and quarter-turn error at most `.001` radians. These are existing conversion guards, not newly invented physical-quality acceptance thresholds. Long-lived worlds, vehicles and mechanical buildings will need a deliberate persistence/lifecycle policy beyond solver throughput.

## Questions addressed and still open

1. How much changing-geometry cost belongs to allocation, collider removal, collider addition, mass/readback and the first subsequent solver steps?
2. Does shape reuse help the whole transition at naturally produced high complexity, or only a synthetic partitioned solid?
3. Which decomposition choices reduce total work over an erosion history while preserving contact and force quality?
4. How do retained bounding boxes and capacity-deferred fragments change long-running storage and physical behavior?
5. Can mass, COM, angular momentum and energy witnesses distinguish representation faults from solver correction?
6. Do exact geometry alternatives change hydromechanical quadrature even when the collision union and raster occupancy are identical?

The linked records distinguish source-proven mechanisms, repeatable measurements, mathematical consequences and unresolved hypotheses. The retained controls substantially answer questions 1–6 within their isolated scope; mixed live application behavior, owner Windows results, direct contact-cache branch instrumentation and production architecture remain unresolved. No performance acceptance threshold is inferred from the hosted CPU.

## Retained measurements after recovery

The [measured findings](measured-findings.md) interpret the retained runtime, native geometry, admission and lifecycle observations. The [requirements and opportunities](requirements-and-opportunities.md) distinguish mandatory invariants from research hypotheses. Raw evidence and exact apparatus capsules are in [recovered-01](evidence/recovered-01/). The retained address/undefined checks cover both geometry and lifecycle apparatus; leak detection is explicitly disabled.

## Representation and extension records

- [Owner observation procedure](owner-observation.md) pairs trace replay with support, constraint, erosion and friction diagnostics, and defines the limits of isolated visual evaluation.

- [Geometry alternatives](geometry-alternatives.md) compares exact cover counts, edit history, admission and coordinate-system consequences.
- [Extended protocol](extended-protocol.md) registers pinned mutation, sustained erosion, sliding, storage-area admission and accepted-main terrain probes.
- [Hydromechanical cross-review](cross-review-hydromechanics.md) now includes an independent reduction of the subsequent dynamic witness.
