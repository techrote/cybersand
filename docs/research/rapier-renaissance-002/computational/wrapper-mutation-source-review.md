---
title: Accepted wrapper mutation work and structural cross-review
status: Current
document-kind: reference
canonical-for: [rr002-wrapper-mutation-source-review]
scope: Source-derived operation counts and interpretation of isolated structural mutation research
related-documents: [README.md, ../structural/physics-protocol.md]
last-reviewed: 2026-11-30
---

# Wrapper mutation source review

**Evidence class: exact source analysis and theoretical operation counting.**
The counts below are not profiler samples, hardware instructions or a measured
percentage of mutation time. They identify discriminating tests for the unusually
steep compound-replacement cost observed by the structural investigator.

## Identity and call path

The accepted addon is v0.35.2 at
`172c66f5a88bf1164c2b8cf2d775ed889edefd75`, with the separately recorded cooperative
join repair applied to Rapier 0.35.1. That repair does not alter these wrapper
methods. Inspection of a newer addon checkout must use this exact source identity.
The structural control additionally identifies its supplementary ObjectShard
bridge revision; it is not presumed to have landed on accepted main.

| Exact addon source | Behavior relevant to replacement |
|---|---|
| [`body_clear_shapes`, server implementation 1024–1036](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/servers/rapier_physics_server_impl.rs#L1024-L1036) | Repeats removal of index zero until no shapes remain |
| [`remove_shape_idx`, collision-object implementation 127–162](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_collision_object_impl.rs#L127-L162) | Destroys collider, updates ownership, removes vector entry, calls shapes_changed, then rewrites survivor indexes |
| [`update_shapes_indexes`, base 184–197](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_collision_object_base.rs#L184-L197) | Iterates all remaining shapes and writes collider user data with current index |
| [`shapes_changed`, body 2537–2547](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_body.rs#L2537-L2547) | Mass-property work, wake, then collider-filter refresh |
| [`update_colliders_filters`, body 395–402](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_body.rs#L395-L402) | Copies attached collider handles and calls the per-collider filter method for every handle |
| [`update_collider_filters`, body 429–460](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_body.rs#L429-L460) | Scans the entire shape vector with any(enabled one-way shape), then sets filter/contact-hook flags |
| [`add_shape`, collision-object implementation 53–92](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_collision_object_impl.rs#L53-L92) | Creates and appends one collider/shape, registers ownership, then invokes shapes_changed |

Mass changes have a separate branch. Automatic COM/inertia schedules an update;
explicit values apply current mass properties. Neither removes filter refresh.
Collider destruction also unregisters any Salva boundary and removes the Rapier
collider. This review assigns no time share to those other mechanisms.

## Derived operation counts

Assume a valid body with k enabled ordinary shapes and k attached colliders,
with no one-way shape. Each per-collider `any` search reaches the end. The named
filter-refresh path therefore visits **k² shape predicates per shape change**.
Clearing n shapes invokes it at n−1 down to zero; rebuilding m invokes it at one
through m. The source-level count is:

\[
V(n,m)=\sum_{k=0}^{n-1}k^2+\sum_{k=1}^{m}k^2
=\frac{(n-1)n(2n-1)+m(m+1)(2m+1)}{6}.
\]

For a unit-cell partition changing 512 shapes to 511, this named path contains
**89,216,512 predicate visits**. Clearing 512 additionally causes
**130,816 survivor-index writes**, the sum of zero through 511. Rebuilding also
has extra filter calls during individual collider creation; these are not included
in that named-path count. Source counts are not machine instruction counts:
optimization, inlining and loop transformations can change realized work.

This is cubic aggregate source work. A one-way shape early in the vector can
short-circuit the search, so the count is not universal. Enabled non-one-way
rectangles satisfy the full-search assumption. Host scheduling, allocator behavior,
cache effects and deferred collision work can still affect wall time.

## What the structural controls can establish

The structural lane holds a 32×16 block's occupancy, moments and outer boundary
fixed while changing its rectangle partition. Its local erasure leaves the support
boundary unchanged. A complete install comparison includes shape reservation,
removal, addition, mass/readback, old-RID retirement, and following mechanical
steps. A cheaper installation can defer work into the next step.

The exact-diff arm preserves exact matching RIDs, keeps a separate actual server
order and verifies the whole installed multiset. Retained RIDs establish identity;
they do not prove preserved manifolds because mass/transform/wake actions remain.
The experimental ordering also differs from the production ordered packet. Any
adoption needs callback/shape-index, split, recovery, rollback and lifetime review.

Reverse-index removal is a useful negative control: it avoids front-vector shifts
but still invokes per-removal filter refresh and survivor-index rewrites. A failure
to improve would weaken vector shifting as the dominant explanation, without
separately proving which remaining path dominates.

Detaching a body before rebuilding could avoid attached-world bookkeeping, but
changes body/collider handles and contact history and may affect joints. It is an
architectural experiment, not a harmless equivalent call sequence. The sentinel
terrain also matters because an empty-space transition has a separate reset path.

## Evidence and next discriminating tests

Before the executor interruption, structural reported installation plus the first
eight bridge steps rather than only installation. Its 64-shape advantage disappeared
in that wider window; its 512-shape advantage remained. Stage instrumentation
attributed most of full replacement to remove/add phases, and reversing removal
did not remove the large cost. Those are observations from that investigator's
run; consult its retained or rerun evidence rather than treating this source note
as an independent timing archive.

The strongest next controls are complete identical-geometry rebuild versus true
erasure; repeated regional edits; dense mutual contacts; and a separately identified
diagnostic wrapper that counts or batches the named refresh. Preserve the accepted
binary. Verify complete geometry, mass/COM/inertia, velocity-field continuity,
query freshness, callback indices and subsequent contact behavior. A batch that
silently suppresses required updates is not an improvement.

The current rectangle cap remains valuable. A faster bounded fixture does not
justify increasing it. Backend qualification must measure geometry replacement
and lifecycle separately from steady solver throughput: an engine can solve a
resting compound cheaply yet expose an unsuitable changing-geometry interface.

## Static terrain scope: per chunk, not automatically per world

The named `shapes_changed` → `update_colliders_filters` →
`update_collider_filters` path has no static-body mode early return. A nearby
static-mode return belongs to `update_colliders_contact_events`, which is a
different method. Automatic mass-property and wake handling can have mode-specific
behavior without preventing the following filter refresh. Consequently the same
source-derived scan also applies to valid attached static-body colliders.

However, accepted CyberSand already partitions ordinary terrain among separate
64-by-64 chunk bodies. The bridge's
[`_ensure_hard_surface_chunk_bodies` and exact rectangle diff](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/rapier_physics_bridge.gd#L542-L614)
retain matching shape RIDs and maintain actual server ordering per chunk.
[`_workbench_terrain_installed`](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/main.gd#L6009-L6035)
requires a valid chunk packet; the normal synchronization path queues it. A flat
rectangle packet also takes a chunk-splitting path. Only the raw-cell fallback
without either valid rectangle packet reaches the separate full-body rebuild.

Thus a local delta can still trigger source work proportional to the square of
the **changed chunk body's** shape count, but this does not imply a scan over all
terrain shapes in the world. For d changes within a similarly sized n-shape chunk,
`O(d*n²)` describes this named filter path before any batching or compiler effects;
other wrapper work remains. No terrain timing is inferred from the dynamic block
experiment. The terrain update budget is checked only after an indivisible chunk
update, so the nominal microsecond allowance cannot preempt a costly single
chunk. A useful actual-application fixture varies local geometric complexity
while retaining world extent, edit size and required geometry acknowledgement.

These observations were independently sent to the structural investigator to
correct an initial single-static-body interpretation. Static chunk partitioning
is also distinct from multiple physics spaces: all those chunk bodies share the
same world and do not create one worker pool per chunk.
