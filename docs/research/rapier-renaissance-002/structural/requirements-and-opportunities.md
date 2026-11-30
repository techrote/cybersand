---
title: Structural backend requirements and architecture opportunities
status: Current
document-kind: reference
scope: Evidence-informed structural requirements and research hypotheses; no selected production redesign
canonical-for: [rr002-structural-requirements]
last-reviewed: 2026-11-30
related-documents: [README.md, physics-protocol.md, native-protocol.md, cross-review-hydromechanics.md]
---

# Structural requirements and successor hypotheses

## Mandatory correctness and compatibility

| ID | Requirement | Suitable witness |
| --- | --- | --- |
| SH-C01 | Native payload, role, generation and semantic-clock ownership survive preparation, cancellation, transfer, retirement and reset exactly. A physics RID is not the material owner. | Actual Registry/coordinator census and clock witnesses before/after each authority transition. |
| SH-C02 | A declared installed geometry revision represents the exact admitted solid union, including holes and thin structures. Capacity refusal must not silently truncate or fill geometry. | Exact independent occupancy raster, native digest and real shape readback at the declared transaction barrier. |
| SH-C03 | Queries and contacts must refer to the declared current geometry after the appropriate publish/flush/step barrier. Removed shapes must not remain authoritative. | Hit/miss queries, shape indices/RIDs, floor support, callback identity and first post-mutation steps. |
| SH-C04 | Native mass, COM and inertia remain explicit under the current unit-cell policy; collider partition must not secretly change them through backend automatic mass calculations. | Per-cell moments versus installed real backend parameters across equivalent covers. |
| SH-C05 | Pure splitting preserves the surviving rigid velocity field. Mass removal is checked against the remaining domain; added/removed matter is explicitly accounted. | Point-velocity continuity and aggregate linear/angular momentum plus energy, with an authored-deletion ledger. |
| SH-C06 | A changed contact graph must refresh before it can cause support loss. Valid sleeping behavior is preserved without blindly restoring a stale pre-edit sleep state. | Settled support, changed geometry, first-step contact features and bounded negative restore-sleep control. |
| SH-C07 | Geometry mutation preserves required space membership, body mode, gravity/damping, collision filters, callbacks and joint behavior, or performs an explicit qualified lifecycle transition. | Body readback plus actual constrained motion; a surviving logical RID or joint type alone is insufficient. |
| SH-C08 | Local lattice origin and world transform semantics remain stable across COM changes and child-bound compaction. | Original-cell world positions, rotated child offsets, texture/material alignment and authored local anchors. |
| SH-C09 | Existing area, shape, body, edit and publication bounds remain explicit; a faster result caused by refusing or omitting work is not an equivalent improvement. | Actual admitted counts, outcomes, intermediate/final covers and complete edit history. |
| SH-C10 | Mass-only COM changes refresh or transform every retained contact anchor consistently, even when collision geometry and total mass are unchanged. | Signed Cargo relocation, unchanged collider/RID union, actual boundary queries, persistent support geometry and reverse-COM control. |
| SH-C11 | Equivalent solid geometry has a declared coupling representation and sampling contract independent of incidental server collider order. | Exact continuous union or native cell union, common mass/pose/flow field, force and torque, plus saturated and unsaturated feedback-budget controls. |

The basis is the frozen [Registry](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/native/src/object_shard.cpp), [coordinator](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/native/src/object_shard_coordinator.cpp) and [bridge](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/godot/scripts/object_shard_physics_bridge.gd), not a new migration preference. A successor may implement the outcomes differently, but must make changed authority or mechanics explicit.

## Mechanical quality, reliability and observability

| ID | Expectation | Evaluation procedure |
| --- | --- | --- |
| SH-Q01 | Resting structures settle without visible penetration bursts, angular kicks or drift after a local non-supporting edit. | Compare unchanged/current/variant traces and a magnified interactive support scene; retain peak and settling history. |
| SH-Q02 | Equivalent exact covers have explainable differences in contacts, friction and angular response. | Same mass/inertia/union, matched initial pose/velocity, flat support then slope/impact; record actual contact features, not collider count alone. |
| SH-Q03 | A topology change does not introduce unexplained energy. | Separate pure split, deletion, material conversion, constraint release and solver correction; each has a different conservation expectation. |
| SH-Q04 | Capacity-deferred disconnected pieces are visible as a lifecycle limitation rather than blamed on solver stiffness. | Inspect split-pending/island count, active body slots, charged local area and subsequent recovery after an explicit retirement. |
| SH-R01 | Repeated geometry, creation, splitting, retirement and reset are bounded and leave no stale generation or unrecoverable transaction. | Long-lived deterministic edit streams, bounded process timeout, retained failure record and reset receipts. |
| SH-R02 | Memory behavior is reported by retained boxes, scratch, native storage and backend objects separately. | Repeated lifecycle cycles with material census and storage high-water/after-reset values; process memory requires separate instrumentation. |
| SH-P01 | Performance reports include admitted work and the complete mutation transition, including deferred solver/query work. | Installation phases plus first subsequent steps, contact density, body activity and total interval latency. |
| SH-P02 | Costs can be attributed to native geometry, Godot calls, wrapper housekeeping and solver/contact work without conflating them. | Frozen native phase variant, real server stage variant and mixed application corpus, with instrumentation overhead controls. |
| SH-P03 | Cooperative publication budgets declare the largest indivisible operation and its observed cost; unfinished geometry must not become authoritative merely to meet a timer. | Per-chunk initial/delta/replacement/clear timings, exact installed shape/query receipts and publication-age telemetry. |
| SH-O01 | Geometry/coupling tuning is reproducible and authorable. | Expose source/runtime/seed, mass policy, shape count, retained box, awake state, mutation reason, split deferral and contact diagnostics in research receipts. |

No numeric jitter, penetration, settling or frame-time acceptance threshold is invented here. Owner evaluation should first choose a meaningful scale and interaction task: a visibly heavy structure at rest, a thin bridge under load, a small fragment being manipulated, and a rotating machine with a known anchor. Quantitative traces then make that judgement reproducible. The source's fixed `1/60` step is a simulation interval, not evidence that every owner workload must already execute within that wall-clock budget.

## Architecture opportunity register

| Hypothesis | Strongest reason to investigate | Counterargument / qualification cost | Next discriminating experiment |
| --- | --- | --- | --- |
| Bulk body-shape transaction in the wrapper | Repeated attachment/removal housekeeping can dominate a high-shape mutation even when native geometry and shape allocation are small. | Needs exact wrapper/source review, reliable ownership, final mass installation, query/contact freshness and error handling. | Compare one bulk transaction with current individual operations on the same accepted-source workload; preserve every shape and physical parameter. |
| Exact rectangle-delta installation for ObjectShard | Accepted terrain already uses exact reuse; a local edit can leave most shapes unchanged. | Repeated erosion now demonstrates a persistent support gap unless contact refresh is addressed. Matching, order, callback indices and failure cleanup still need qualification. | Body-preserving delta plus COM-aware contact refresh, live M4 coordinator/motion barrier, shared contacts and callback identity. |
| Reverse-index full removal | Avoids repeated front-removal shifts while still recreating every shape. | Other per-change wrapper scans remain; extra boundary calls can add cost. | Retain as a negative/mechanism control; do not infer a general improvement from index ordering alone. |
| Detach, rebuild, reattach | Isolates attached-space housekeeping and can reduce individual mutation cost in a simple body. | The measured pinned body loses its backend joint while its nominal type remains PIN. Explicit default-pin reconstruction repairs that fixture only. | Treat as a lifecycle diagnostic; any successor must replay and verify the entire joint/callback/filter contract, or preserve the backend body instead. |
| COM-aware contact-cache invalidation | Signed unchanged-cover Cargo cases expose a support error near the COM change; two refresh controls remove it. | The source mechanism is strong but has no direct internal branch counter yet. Broadly disabling recycling could impose steady cost. | Exact-source full/recycled-contact counters, minimal reproducer, then narrow invalidation with dense resting and moving contacts. |
| Incremental native moments or digest work | Fixed-origin cell edits allow local mass/moment accounting; phase clocks can reveal whether repeated scans matter. | Connectivity and exact cover still require work; digest semantics and overflow/precision need proof. A smaller native cost may be irrelevant beside wrapper work. | Measure native phase shares first; test a research cache against full integer-cell oracles across cargo, erosion, split and reset. |
| Alternative exact packing or chunk-local geometry | Different masks favor rows, columns, greedy rectangles or stable local subtraction; local changes can preserve more geometry. | Fewer initial pieces can increase edit-history churn. More pieces can hit the existing cap or alter contact/force quadrature. | Exact union/mass oracle plus mutation counts, then real contacts and hydromechanical wrench on the same geometry. |
| Different representations for large structures and tiny fragments | Future worlds may have much greater body/lifecycle pressure than present 16-slot attached M4. | Reabsorption, hibernation, particles, partitioned bodies and joints have different material/momentum/persistence semantics. | Parameterized lifecycle admission/retirement with explicit authored policy; never silently dispose small or off-screen fragments. |
| Force integration independent of collision packing | Hydro experiments show cover-dependent force despite identical occupied union and mass. | Adds derived representations and invalidation work; more accurate quadrature does not fix an incorrect fluid reconstruction. | Fixed fluid field, equal covers, canonical sampling/exact integration, then live motion and evolving Water. |

These are alternatives to evaluate, not a recommendation to adopt all of them. In particular, dividing one rigid object into multiple constrained bodies changes its mechanics and consumes body/constraint capacity. It is not a transparent replacement for a more efficient compound collider interface.

The observed controls supporting these changes are retained in the
[contact dossier](contact-refresh-findings.md),
[constraint/terrain/capacity dossier](extended-findings.md), and
[independent hydro review](cross-review-hydromechanics.md). They take precedence
over an interpretation based solely on the initial installation-time comparison.

## Future workload boundaries

Large destructible buildings challenge bounding-box storage and mutation granularity before body count alone explains their cost. Hundreds of fragments exceed attached M4's present body policy even if the solver could advance them quickly. Vehicles and ship components add joint-anchor and contact-lifecycle requirements during erosion. Flexible vegetation, organisms and deformable structures require a different constitutive/constraint model; rigid fragmentation contains no stored elastic strain energy to release.

Persistent mechanical worlds also need a deliberate save/replay model. Native payloads and clocks, local origins, mechanical poses, velocities, constraints and deferred transactions have to be reconstructed coherently; transient RIDs should not be serialized as durable identity. Existing authored start recipes do not establish a full live-state checkpoint contract.

The current structural unit-mass policy and Pixelboats' authored mass/density model must be reconciled before treating every material shard as a generic floating hull. With a common gravity and cell-area convention, applying density 0.02 buoyancy to mass 1 per occupied cell gives full-submersion buoyancy equivalent to only 0.02 mass per cell. That is a theoretical consequence of combining two present models, not an observed ObjectShard buoyancy defect or a mandate to retune either model. Material density, cargo mass, flooded volume and displaced hull volume should become explicit authoring decisions if those systems are joined.
