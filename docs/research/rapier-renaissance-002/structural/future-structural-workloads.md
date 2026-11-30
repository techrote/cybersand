---
title: Future structural workloads and successor research missions
status: Current
document-kind: reference
scope: Draft/HOLD application-specific forecasts, measured architectural limits and proposed research; no predicted capacity claims
canonical-for: [rr002-future-structural-workloads]
last-reviewed: 2026-11-30
related-documents: [README.md, requirements-and-opportunities.md, geometry-alternatives.md, contact-refresh-findings.md, extended-findings.md, cross-review-hydromechanics.md]
---

# Forecast from the application representation

Future demands combine changing geometry, changing mass, retained contacts,
constraints and material authority. Body count misses several limits exposed
here: four sparse boxes exhaust attached area capacity; one complex terrain
chunk overruns a cooperative deadline; unchanged colliders acquire a support
error after a mass-centre change; and detaching a body destroys its backend pin.
These are measured mechanisms. The workloads below are forecasts, not measured
capacities. [Retained findings](extended-findings.md),
[mass-only control](contact-refresh-findings.md).

## Forecasting dimensions

A prospective fixture should distinguish its authoritative material domain,
exact geometric union, chosen collision cover and mechanical ownership/constraint
graph. Their sizes need not grow together. A thin winding object may have little
mass, a large bounding box and many rectangles. Small fragments can have simple
geometry but many bodies, contacts and authority transitions. A flooded ship
can retain its hull colliders while Cargo, COM and fluid forces change.

The present attached M4 permits sixteen owners, 16,384 local cells per owner,
at most 65,536 total local cells and 512 shapes per body. These are application
contracts, not Rapier capacity estimates. Higher library ceilings do not replace
them. A prospective larger-envelope fixture must record the changed bounds and
remain separate from ordinary M4. The Workbench's distinct 32,768 input-rectangle
contract remains intact. [Exact bounds](README.md#bounded-capacities-are-separate-contracts).

| Prospective family | Dominant dimensions | Present assumption challenged | First useful fixture |
|---|---|---|---|
| Large destructible buildings | Local area, compound complexity, resting contacts and localized erosion | Retained parent boxes and whole-body publication can dominate before solver capacity. | Equal material occupancy in differently sized admitted boxes, with the same edits and complete support/admission receipts. |
| Hundreds of small fragments | Body count, creation/retirement, active fraction, contacts and callbacks | Attached M4 admits sixteen owners; silently deleting fragments would change material and mechanics. | An explicitly prospective lifecycle lane beside an unchanged M4 lane recording every refusal and deferred island. |
| Constructed machinery and vehicles | Joint graphs, anchors, motors, changing mass and collision filters | Publication must preserve the actual backend graph, not only Godot handles. | A two-joint component under load, edited and ballasted, with actual endpoint, motor and limit witnesses. |
| Ships and floating structures | Hull union, flooded space, density, COM, torque and sample age | Collider packing affects donor force quadrature; Cargo mass is not displaced hull volume. | Equivalent hull unions with different covers, then damage or ballast changes with synchronized geometry/pose revisions. |
| Interactive vegetation | Slender contacts, bending, activation and damping | Rigid fragmentation has no continuous bending law or stored elastic strain energy. | A declared articulated approximation with measured deflection and energy, separate from a deformable candidate. |
| Mechanical organisms | Actuation, compliant joints, self-contact and control latency | Rigid bodies alone do not supply constitutive laws, controller authority or authoring parameters. | A short controlled chain with explicit actuator work and a repeatable command sequence. |
| Hybrid rigid/deformable structures | Stress transfer, topology, solver coupling and persistence | Pixel connectivity describes membership, not a calibrated stress–strain law. | A two-region beam or suspension with explicit interface forces and energy before general fracture. |
| Persistent mechanical workshops | Stable identity, save/reload, pending transactions and replay | Authored recipes do not checkpoint full live state; RIDs are not durable identity. | Save at declared barriers, reconstruct bodies/joints, and compare material clocks, geometry and subsequent motion. |

## Collision representation should follow the physical task

Exact rectangles provide a deterministic, independently checkable relation to
pixel occupancy. The current row-run cover preserves holes without inventing
material. But total cost includes native packing, wrapper publication, contacts,
queries, coupling and later edits. The alternative-packing model shows that
fewer initial pieces can increase churn or cross a transient cap. The sliding
control also shows that more pieces need not produce a large stopping-distance
defect. Shape count alone is an inadequate objective.
[Packing research](geometry-alternatives.md), [sliding evidence](extended-findings.md).

Static terrain, large bodies, tiny fragments and authored machine parts may
eventually merit different representations because their contact/query/edit
histories differ. The counterargument is the extra authoring, conversion,
persistence and qualification burden. Crossing a representation threshold must
not silently alter the occupied union, mass, velocity field or collision policy.

Contours and polylines may suit static boundaries, but do not automatically
provide interior volume, finite thickness or identical queries. Convex pieces
change decomposition work and contact features. Hierarchical compounds may
reduce searches without reducing narrow-phase or mutation cost. Dividing one
rigid structure into constrained bodies changes its degrees of freedom and
consumes body/joint capacity; it is not a transparent compound-collider shortcut.
These are theoretical tradeoffs requiring exact-union and mechanical witnesses.

## Separate physical solid geometry from collision packing

Independent hydromechanical review establishes different buoyancy and resistance
for identical occupied unions under per-rectangle sampling. It also establishes
a separate blocked-gauge reconstruction problem: integrating that wrong field
exactly still gives wrong support. A canonical force geometry therefore solves
only part of the problem. [Cross-review](cross-review-hydromechanics.md).

A successor could publish an immutable solid union with the same authority,
generation and revision as the collider packet. Collision packing and force
sampling would be derived consumers, not new material owners. ObjectShard can
use its occupied unit squares. A fractional authored hull requires its continuous
union: equal cell-centre raster masks alone do not establish equal displaced
volume. Volume quadrature, surface quadrature, fluid reconstruction and bounded
wake feedback each need their own equivalence test.

Such an interface adds storage and invalidation work and may duplicate geometry.
The next experiment should compare a shared canonical boundary on equal covers,
then local edits and saturated feedback budgets. It must preserve the opt-in hull
contract and distinguish flooded cavities, trapped air, Cargo and displaced volume.
Sorting proxies can make a budget traversal deterministic without making it
physically balanced or independent of representation.

## Preserve body ownership during publication

Source-backed mutation cost favors reducing repeated per-shape housekeeping.
The quality findings favor preserving the backend body and refreshing contacts
when its mass frame changes. Together they motivate a narrow bulk-update
experiment instead of adopting detach/rebuild as a general fast path. Such an
operation would reserve resources, validate the final packet, mutate required
colliders, install final mass properties, refresh affected contacts and publish
one acknowledgement. [Mutation findings](measured-findings.md),
[contact requirements](requirements-and-opportunities.md).

Failure handling belongs inside that contract. A mid-operation resource failure
must not publish a partial solid or debit native material. A delayed operation
must not let queries observe one revision and force sampling another without an
explicit sample-age contract. Modes, transforms, filters, callbacks, joints and
authored local anchors must remain observable. No bulk API is implemented here;
these are application-specific requirements for a companion backend experiment.

## Recovering local area is an authority transaction

Parent compaction is promising because four sparse boxes exhaust 65,536 charged
cells with only 1,024 material cells. However, the current parent origin is
deliberately stable. Moving it changes local cell coordinates, COM, presentation,
anchors, query metadata, digests and references to local material. A compaction
experiment must preserve world material positions and every surviving point's
velocity. [Area evidence](extended-findings.md#bounding-box-area-can-bind-before-owner-count).

For a local origin translation `d`, world positions can be preserved algebraically
by `p_new = p_old + R d` and `x_new = x_old - d`. COM coordinates change by the
same offset; physical world COM should remain unchanged. This is necessary but
insufficient: material clocks, pending writes, split staging and generations must
be remapped or completed before the move. Contact caches still require explicit
testing even when the solid remains fixed, given the observed COM-frame sensitivity.

An alternative might retain stable logical coordinates while storing active
local tiles. It would avoid some origin changes but add sparse iteration,
allocation and scheduling work. Neither strategy is selected. First compare
storage, edits, transfer semantics and mechanical continuity on the existing
four-parent fixture; do not infer large-world benefit from occupancy alone.

## Prioritized successor missions

| Priority and mission | Evidence motivating it | Bounded deliverable | Decision boundary |
|---|---|---|---|
| First: COM-aware contact refresh | Signed Cargo errors, correct boundary queries and two successful refresh controls point to old COM-frame anchors. | Minimal exact-source reproducer, full/recycled-contact counters, narrow candidate and resting/moving contact controls. | Reject fixes that weaken contact, omit work or change mass. Coordinate upstream ownership with RENAISSANCE-001. |
| First: body-preserving shape publication | High-shape cost and actual joint loss on detachment. | Wrapper-only experimental batch with atomic final packet, working joints, callbacks, queries and first-step timing. | Keep accepted runtime as control; faster installation alone does not authorize migration. |
| First: live M4 integration qualification | Isolated native and bridge controls do not execute the full semantic barrier. | Source-pinned application fixture joining edits, acknowledgement, motion recovery, support and constraints. | Determine actual exposure or recovery; a lower-layer counterexample is not automatically a proven full-application defect. |
| Next: bounded complex-terrain publication | One admitted chunk dominates the cooperative budget. | Active-contact edit stream, publication age and an explicitly interruptible or bulk candidate. | A tighter timer is insufficient if partial geometry becomes authoritative. |
| Next: canonical solid and fluid integration | Equal-cover force/torque and order-sensitive saturated feedback. | Revision-bound geometry and separate integration, reconstruction and feedback controls. | Preserve material authority and distinguish today's fixed hull from prospective damaged hulls. |
| Next: retained-area lifecycle | Capacity refusal with spare owner slots and sparse retained boxes. | Stable-coordinate compaction or tiled-storage research with exact clocks, ownership, momentum and reset. | Do not silently raise caps or dispose of material to make admission succeed. |
| Owner hardware: portable structural evaluation | Reproducible Linux instruments; unmeasured Windows/Ryzen behavior and interaction. | Exact-runtime runs plus paired support, pin and sliding observations. | Record Windows source/runtime identity; results remain research, not automatic production approval. |
| Further Pro session: articulated persistent worlds | Motors, full joint graphs, save/reload and long-lived mixed material state remain unqualified. | Small authored mechanism with controls, replay and destructive edits, followed by a declared persistence contract. | Separate solver capability from missing constitutive, authoring and lifecycle semantics. |

Narrow Extra High investigations can extract the minimal COM reproducer, review
the exact bulk-update ownership surface, or design a bounded area-compaction
protocol. A further Pro session suits joined authorities: live M4 edits with
moving Water, constraints, worker scheduling and persistence. No proposal
requires a predetermined Rapier version or wholesale architecture replacement.
