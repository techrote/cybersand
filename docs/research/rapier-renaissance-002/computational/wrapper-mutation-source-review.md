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

**Evidence classes: exact source analysis, theoretical operation counting and
independent reduction of retained structural countercontrols.**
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

The later contact/joint review also verifies its upstream source against the
**actual provenance-pinned crate**, rather than assuming a tag is sufficient.
The 464,854-byte `rapier2d-0.35.1.crate` has accepted SHA-256
`74bfd393193e08a812ba0c83c7c844dff29979fd30f96de2854cdea507350065`.
All six reviewed collider, body, joint-removal, user-change, integration-parameter
and pair-update files are byte-identical to the cited v0.35.1 tag files, and none
is touched by CyberSand's separately hashed cooperative-join patch.
`pair_update.rs` has Git blob `b1f626c32235e9661828c8c80ec3f24254eafbef`.
The crate's VCS metadata declares commit
`3e12c2679cb1940a876bde93af9cec0cf2f57944` with `dirty=true`; this review therefore
uses the exact package checksum and member bytes, not a pristine-commit claim.
[Reproducible source-identity receipt](evidence/rapier-reviewed-source-identity.json)
and [reader](../../../../tools/rapier_renaissance_002/computational/review_rapier_source_identity.py)
perform source reads only, with no backend rebuild or runtime execution.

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

The fresh retained structural rerun reports installation plus the first eight
bridge steps rather than only installation. Independent reduction of all 132
resting, free-spin and naturally perforated trials verifies source capsules,
trace hashes, exact cell unions/moments and the transition sums. In the resting
64-shape case, median full replacement is 2.650 ms versus 3.116 ms for delta;
the broader window removes the install-only apparent advantage. At 512 shapes,
the corresponding medians are 84.474 and 16.292 ms. Reverse-index removal retains
the large removal/addition costs. These are isolated structural measurements,
not whole-application speedups. [Independent reduction](evidence/structural-independent-review.json).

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

## Detachment preserves the Godot RID but destroys backend joint participation

The structural lane's later pinned-mutation control exposes a consequential
counterexample: after detached rebuilding, the Godot joint still reports PIN,
but the hung body falls approximately 48 cells to the floor. Original full
replacement and exact delta retain their anchor in that fixture. The explicit
caller-rebind control restores the anchor. Consult the structural extended
archive for measured traces; the following is an independent exact-source path.

At accepted addon `172c66f5a88bf1164c2b8cf2d775ed889edefd75`:

| Operation | Source consequence |
|---|---|
| `RapierBody::set_space`, lines 2351–2365 | Calls base space reassignment, recreates shapes, then restores body settings; no joint reconstruction |
| `RapierCollisionObjectBase::set_space`, lines 281–310 | Destroys the old backend body before detaching; reattachment creates a new backend handle |
| `destroy_body` → `PhysicsEngine::body_destroy` | Calls `PhysicsWorld::remove_rigid_body` |
| `PhysicsWorld::remove_rigid_body`, lines 500–520 | Passes impulse and multibody joint sets into Rapier's body removal |
| `joint_get_type`, server lines 2529–2535 | Reads the retained Godot-side joint object |
| `RapierRevoluteJoint::get_type`, lines 560–563 | Returns PIN without checking a live backend joint handle |

[Addon body reassignment](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_body.rs),
[backend removal](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/rapier_wrapper/physics_world.rs),
and [Rapier 0.35.1 body removal](https://github.com/dimforge/rapier/blob/v0.35.1/src/dynamics/rigid_body_set.rs)
show the full chain: removing a rigid body unconditionally removes its attached
impulse and multibody joints, independently of the collider-removal flag.

Thus a nominal joint type is an admission indicator, not proof of continuing
physical constraint after backend-body replacement. A future detach transaction
would need authoritative joint ownership, anchor identities and complete setting
reconstruction. `joint_make_pin` creates a new revolute joint; its general
`copy_settings_from` copies max force, collision disabling, joint type and IDs,
not all pin motor/limit/softness parameters. An explicit simple-pin rebind control
does not qualify authored machines with motors or arbitrary joint types.
[Joint creation and settings](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/servers/rapier_physics_server_impl.rs).

## Retained colliders and a changed COM: source and causal controls

Repeated erosion supplied a different counterexample: the exact-delta research
body can rest above its true geometric floor, with the gap tracking cumulative
COM change. Ray intersections agree with current body/local-shape geometry.
Reissuing unchanged local shape transforms removes the gap but adds substantial
work. Subsequent accepted-runtime controls support a specific contact-recycling
mechanism. The structural lane owns the original runs; this investigator
independently reduced 81 retained pin, Cargo and erosion trials, verified all
capsule/trace hashes, reconstructed contact boundaries/anchors and recomputed
cell-plus-Cargo mass properties. The review is not a new runtime execution,
profile-based time attribution or production repair.

The accepted wrapper's `body_set_mass_properties` (`rapier_wrapper/body.rs`,
lines 487–530) zeros collider density and supplies explicit additional mass,
inertia and local COM. Already-zero density does not itself mark a new collider
mass-property change. Rapier's body setter marks local mass properties changed.
The wrapper does not explicitly rebuild contact anchors at this point.

Rapier 0.35.1's
[`pair_update.rs`](https://github.com/dimforge/rapier/blob/v0.35.1/src/geometry/narrow_phase/pair_update.rs)
provides a specific competing mechanism. Lines 533–575 express solver anchors
in the current body COM frame and freeze COM-relative lever arms during a full
contact update. The recycling path at lines 108–167 can retain these values when
relative collider pose/rotation changes little; it permits the collider
`LOCAL_MASS_PROPERTIES` flag among recycling-safe changes. Its relative-pose
test does not compare the body COM that defined the stored anchors.

The unchanged-transform control is therefore stronger than a redundant pose
write. The wrapper's `collider_set_transform` calls `set_shape` and
`set_position_wrt_parent`; Rapier unconditionally marks SHAPE and PARENT there,
which prevent recycling. The same calls also invoke the expensive per-body
shape/filter refresh, explaining why this control is unsuitable as an assumed
cheap remedy. [Collider setters](https://github.com/dimforge/rapier/blob/v0.35.1/src/geometry/collider.rs).

The accepted wrapper constructs integration parameters with default fields for
contact recycling; source search found no exposed wrapper control for the
Rapier `contact_recycling` flag. A Godot setting with a similar legacy name is
not evidence that it reaches this field. The
[Rapier default](https://github.com/dimforge/rapier/blob/v0.35.1/src/dynamics/integration_parameters.rs)
enables recycling. The accepted-runtime causal control enables a collision-filter
hook by adding an exception to a distant shapeless static sentinel. Every arm
has the same sentinel; only the declared hook arm adds the exception. Source
`update_collider_filters` enables FILTER_CONTACT_PAIRS whenever the body's
exception list is nonempty. Hooked pairs cannot recycle, while the actual floor
and load-body contacts remain allowed. This tests the mechanism without changing
the accepted backend bytes. It is a diagnostic collision policy, not a proposed
production workaround.

| Retained fixture, three processes per arm | Unmodified/full or exact-delta result | Hook or refresh control |
|---|---|---|
| 32 top-edge erasures, 512-shape perforated plate, two load bodies | Delta final floor gap **+0.319595 cells**, with correct final boundary rays | Hook **−0.0001068**; unchanged-transform refresh **−0.0001221**; full replacement **−0.0000305** |
| Unchanged collision packet, Cargo COM moves down by 0.595 cells | **Unmodified public bridge** final gap **+0.594833 cells** | Hook **−0.0000305**; unchanged-transform refresh **−0.0000153** |
| Same Cargo shift reversed | **Unmodified public bridge** final gap **−0.595276 cells**, meaning penetration | Hook **−0.0000305** |

Positive gap denotes separation above the floor; negative denotes penetration.
All measured Cargo arms retain 512 shape RIDs. The label `full_replace_wake`
selects the unmodified source bridge, but that bridge correctly takes its
**mass-only branch** here and does not replace those shapes. Keeping the label
without this distinction would misdescribe the experiment. Final mass and COM
readbacks, unchanged immediate pose, interior queries and boundary rays pass;
the discrepancy develops during later contact resolution. The hook intervention
and the unchanged-transform intervention independently remove it. The largest
independent mass-property reconstruction error is 5.78×10⁻⁸ relative; binary32
transform reconciliation uses a separately declared observation tolerance.

The actual frozen native Registry supplies an additional source-compatibility
oracle. A 1,568-cell structural mask with 32 unit-mass Sand Cargo cells has mass
1,600 before and after relocation, COM `(32.385,15.5625)` then
`(32.385,16.1575)`, and inertia `704775.2566667` then `705993.8166667`.
Its exact 512-rectangle array and mask digest remain equal; the shape-publication
digest changes because it also binds the changed mass distribution. This oracle
first activates the structural shard and constructs admitted Cargo states. It
does **not** simulate live World-to-Cargo transport or a complete coordinator
transaction. The first rejected initial-capture attempt remains in the archive.

This expands the requirement beyond the experimental delta algorithm: the
**unmerged M4 donor's existing mass-only interface** needs correct contact-frame
invalidation when local COM changes. It does not establish that ObjectShard is
already integrated in accepted main. A subsequent backend investigation should
test narrow COM-aware contact invalidation, preserve all joint/geometry ownership,
and check repeated positive/negative shifts, contacts, torque and moving bodies.
Disabling all recycling or refreshing every collider has broader performance
and maintenance consequences than fixing the affected invalidation boundary.

Reproduction of the independent reduction:

```sh
python tools/rapier_renaissance_002/computational/review_structural_contacts.py \
  docs/research/rapier-renaissance-002/structural/evidence/extended-01 \
  --output structural-contacts-independent-review.json
```

[Independent result](evidence/structural-contacts-independent-review.json) records
81 checked runs, 27 groups, six source capsules and the native Cargo record.
The original archive is owned by the [structural dossier](../structural/README.md).
