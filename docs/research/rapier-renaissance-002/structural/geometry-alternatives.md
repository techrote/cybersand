---
title: Pixel collider representation and structural coordinate tradeoffs
status: Current
document-kind: reference
scope: Draft/HOLD exact geometry reference experiments and architecture hypotheses; no production representation replacement
canonical-for: [rr002-structural-geometry-alternatives]
last-reviewed: 2026-11-30
related-documents: [README.md, measured-findings.md, native-protocol.md, cross-review-hydromechanics.md, requirements-and-opportunities.md]
---

# Pixel geometry alternatives and their consequences

## What the exact reference model measures

The [geometry reference program](../../../../tools/rapier_renaissance_002/structural/geometry_representations.py)
applies five representations to thirteen fixed masks: equal horizontal runs,
equal vertical runs, a deterministic anchored-area greedy cover, independent
16-cell chunk covers and stable local subtraction from the existing rectangles.
Every initial and final cover is checked against an independent exact occupied
cell union, mass, centre of mass and unit-cell inertia oracle. It also records
true exterior perimeter, internal partition-edge length and rectangle lifecycle
counts across a fixed 32-cell erosion history. The connected 512-shape plate's
single-corner case uses one edit rather than 32.

These are executed exact geometry models, **not** alternative native production
packers or measured solver benchmarks. The greedy procedure is a heuristic,
not a minimum-cover proof. Internal partition-edge length is a geometric
descriptor, not a count of contacts that Rapier actually creates. A shape-event
count omits native preparation, mass-property updates, body-wide refresh,
contact history and deferred physics.

The original retained v2 output used one admission label for endpoint admission
in repacking arms and for peak admission in the local-subtraction arm. That
ambiguity matters at the 512 boundary. The corrected v3 output separates
`initial_admitted`, `final_admitted` and `all_intermediates_admitted`; it also
computes lifecycle counts for the local-subtraction arm. The old evidence is
retained. Counts along a sequence that crosses the cap describe a mathematical
history the admitted implementation would refuse; they are not executed native
workloads or valid performance denominators.

## Fewer initial rectangles can require more changes

For the 64×64 perforated-plate fixture, all methods preserve exactly the same
3,840 initial occupied cells and the same final 3,808 cells. Selected measured
operation counts from the independent reference model are:

| Cover rule | Initial rectangles | Final rectangles | Peak along edits | Minimum remove/add events across edits |
| --- | ---: | ---: | ---: | ---: |
| Equal horizontal runs | 81 | 86 | 90 | 105 |
| Equal vertical runs | 81 | 86 | 90 | 107 |
| Anchored-area greedy | 74 | 79 | 83 | 117 |
| Independent 16-cell chunks | 144 | 148 | 152 | 92 |

The greedy cover lowers the initial rectangle count by seven but increases
this edit history's minimum shape events. Small chunks retain more local
geometry through the edits but nearly double the starting shape count.
Neither outcome determines total runtime without actual installation/contact
measurements. The accepted wrapper's per-body refresh mechanism makes an
individual retained-shape change depend on the number of shapes still attached,
so event count and shape count must be interpreted together.

The orientation control is equally useful. One comb uses 17 horizontal-run
rectangles and 32 vertical-run rectangles; its transpose reverses those counts.
The corresponding 16-cell chunk versions use 68 and 80 rectangles. The geometry
has not become mechanically more complex merely because the representation's
preferred scan axis changed. Shape count alone cannot stand in for exterior
detail, material amount or contact density.

## Packing choice can change admission

The connected 64×32 plate begins at 512 horizontal-run rectangles. In the
selected 32-cell edit history, the full final state needs only 506 rectangles,
but an intermediate state needs 513. The executed native Registry admits the
whole batch and refuses the fifth sequential edit after four commits.

For the same exact masks, vertical runs begin at 511 and peak at 512; the greedy
cover begins at 482 and peaks at 483. A 16-cell chunk cover begins at 560 and is
already outside the attached M4 shape cap. These model observations do not
authorize changing the packer or cap. They show why a future packer must be
qualified for admission behavior as well as average rectangle count. A packer
with a new tie-break can change when a mutation is accepted, and therefore
change the simulated material and later mechanics if the refusal policy differs.

The current rectangle cap is a bounded-work and transaction contract. A promising
alternative should preserve it, retain refusal atomicity and make any deliberate
change to admission semantics explicit. Runtime tests need identical **accepted**
work on both sides; comparing a full batch with a prematurely refused sequential
series would produce a false performance conclusion.

## Candidate representation assessment

| Candidate | Strongest application argument | Consequential limitation | Required comparison |
| --- | --- | --- | --- |
| Current exact rectangles | Native cell ownership maps directly to simple disjoint pieces; exact mass remains separately authoritative; established bounded preflight. | Irregular or perforated masks can require many pieces; full replacement magnifies body-wide backend work. | Naturally generated high-complexity masks, mutation contacts, capacity and geometry readback. |
| Alternative exact rectangles | Can reduce a particular mask's shape count while retaining exact occupied union. | Scan orientation, greedy tie-breaks and edit history affect churn and admission. | Same masks and accepted edits, actual contacts, native phase cost and wrapper transitions. |
| Incremental local rectangles | Small erosion can retain most identities and avoid reprocessing remote regions. | Local subtraction can accumulate extra pieces; later compaction creates a discontinuous update. | Long edit histories, peak count and periodic-compaction disturbance with explicit triggers. |
| Convex polygon decomposition | Can represent long sloping authored components with fewer pieces. | Pixel staircases and many cavities can retain substantial detail; topology, numerical boundary conventions and dynamic support must be qualified through the wrapper. | Exact raster/continuous boundary agreement, contact normals, cavities, mutation cost and mass/COM. |
| Contours or polylines | Compact description of exterior boundaries, especially for terrain. | A boundary representation needs explicit interior, winding, hole, thickness and moving-body semantics. Thin or one-sided interactions may differ from filled solids. | Actual accepted-addon shape support, closed versus open boundaries, internal cavities and fast contact. |
| Chunk-local bodies or hierarchy | Limits the set touched by local terrain edits; accepted terrain already uses chunk bodies and exact reuse. | Splitting a rigid object into independent bodies changes mechanics unless an additional rigid relation is maintained. Extra hierarchy and crossing queries have costs. | Preserve one object's rigid motion and ownership while measuring tree maintenance, contact duplication and boundaries. |
| Hybrid static, large-body and small-fragment representations | Different workloads have different mutation, contact and sleeping demands. | Conversion can change mass, energy, material authority, persistence and authoring semantics. Lifecycle policy becomes part of physics quality. | Conversion conservation, native ownership, capacity exhaustion, retirement and load/restore cases. |

These are application arguments and unresolved implementation questions. They
are not a claim that every shape category is supported equivalently by the
accepted addon. RENAISSANCE-001 can clarify backend/wrapper support; this corpus
supplies the actual occupancy, mutation and quality witnesses to evaluate it.

A bounding rectangle or convex hull is not an exact replacement for the connected
64×32 perforated plate: its 2,048-cell bounding area fills 480 intentionally empty
cells around 1,568 solid cells. Using that filled region for contact or fluid
displacement would be a material approximation. Any such approximation needs
an explicit authoring/quality policy and an error budget; it cannot be counted
as a free shape-count reduction.

## Collision geometry and fluid integration need separate invariance checks

The hydromechanical cross-review demonstrates a related failure of a single
shape-count objective. Exact alternative collision covers can change the native
volume quadrature nodes even when native raster occupancy and mass properties
are identical. Equivalent collision geometry therefore needs a force/torque
invariance witness as well as collision and mutation tests.

A separate derived integration mesh or canonical union sampling rule could
remove that accidental dependence, but adds cache invalidation and bounded-work
requirements. Its authority remains the same native material/solid state and
copied fluid observation. It must not become an independently mutable source of
body volume. The current Pixelboats hull has a fixed cover; this is a measured
sampling issue and a future editing requirement, not an observed live hull-edit
regression in ObjectShard.

## Sparse storage compaction is a coordinate-system hypothesis

Native measurements hold 4,096 occupied cells fixed while enlarging their local
storage box. The 128×128 form retains approximately four times the per-shard
capacity of the 64×64 form, despite identical mass and collider count. Fragment
tests show that the surviving parent deliberately retains its original box.
This preserves local coordinates and stable physics attachment semantics, while
retaining scan work and admission charge for empty space.

Recropping that box is not simply a memory optimization. If it also changes the
body's local frame, every collider transform, COM, attachment anchor, local query,
native index, schedule address and persisted reference must be rebased. A faster
native rebuild could then trigger broad physics-geometry replacement.

An alternative research model would keep the mechanical frame fixed while
tracking a native storage offset:
`world_point = body_transform * (storage_offset + local_cell_centre)`.
Mass COM and collider coordinates would be converted back to the same mechanical
frame before publication. That could retain physical anchors and unaffected
collider identities while shrinking native storage, but would add another
versioned coordinate mapping to every native transaction and persistent record.
It is a hypothesis requiring an explicit bijection and ownership proof, not a
replacement implemented by this mission.

## Motion barriers constrain representation changes too

The public ObjectShard source has two distinct execution paths. Its standalone
motion transaction can subdivide a tick, with a base of four segments and a
maximum of sixteen. Each real solver segment is followed by a native acceptance
receipt. In the attached M4 path, Main owns stepping; ObjectShard captures the
completed Main step and must not independently step the shared space. Both
paths enforce actual translation, angular and conservative corner-motion bounds.
[Pinned bridge source](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/godot/scripts/object_shard_physics_bridge.gd).

The bounds are application coupling contracts, not a measured limit of Rapier's
rigid-body solver. A larger sparse body's rotation radius and an authored joint
network can increase motion/recovery work even when collision count remains
small. The corrective-path certificate operates on rectangles with bounded
pair-query work and scalar-double enclosures of reported transforms. A future
polygon or deformable representation must preserve or replace that certificate
deliberately; changing only the backend collider type would leave other
application representations inconsistent.

The isolated mutation experiments use one ordinary private-space step per
sample and synthetic geometry publications. They do not measure the complete
native motion-receipt transaction or attached Main recovery path. This boundary
is why their millisecond results cannot be multiplied directly into whole-
application frame-rate forecasts.
