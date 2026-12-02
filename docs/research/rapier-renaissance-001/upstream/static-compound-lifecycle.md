---
title: Static compound ownership and removal in Godot Rapier 0.36.1
status: Current
document-kind: research
scope: Draft/HOLD source investigation and prospective repair; no production change or upstream publication
canonical-for:
  - rapier-renaissance-001-upstream-static-compound-lifecycle
last-reviewed: 2026-11-30
related-documents:
  - ../experiments/query-anchor-removal.md
  - ../../../operations/rapier-2d-migration-runbook.md
---

# Static compound ownership and removal

**Draft/HOLD:** addon 0.36.1 discards the only recorded handle for a static compound
when removing its anchor shape. The retained runtime reduction independently
observes the predicted ghost collider and duplicate query hit. This is an addon
ownership failure at the wrapper boundary; the experiment does not establish a
Rapier core removal defect. The inspected addon is exactly
[`7bd25b62de20078419f059e6a157df5ded350902`](https://github.com/appsinacup/godot-rapier-physics/tree/7bd25b62de20078419f059e6a157df5ded350902),
tag `v0.36.1`.

## Evidence and confidence

| Claim | Evidence class | Boundary |
|---|---|---|
| The sole compound collider handle is stored on the first eligible shape record. | Current source | Exact addon tag; not an inference from API documentation. |
| Compound removal discards that record before the destruction pass. | Current source | `remove_shape_idx` compound branch. |
| Removing index 0 from a two-rectangle static body leaves query hits at the removed location and two hits at the retained location. | Observed runtime | Official 0.36.1 Linux editor artifact, three fresh processes; Godot 4.7; see the independent experiment. |
| Removing nonanchor index 1 works in matching controls; freeing the body clears the ghost. | Observed runtime | Same bounded experiment. |
| Losing the anchor handle explains the observed asymmetry. | Source-backed causal explanation | The path predicts both the retained collider and body-free cleanup; an instrumented repaired binary has not yet closed the causal loop. |
| Destroying the removed record before erasing it is a narrow repair candidate. | Proposed research patch | Not built, executed, or qualified by this source note. |

The [runtime report](../experiments/query-anchor-removal.md) owns exact binary,
engine, host, process, command and receipt identities. Its baseline is CyberSand's
accepted **patched** 0.35.2 artifact, not the unmodified upstream 0.35.2 artifact.
Do not merge source provenance and binary provenance into one unsupported claim.

## Ownership path

The addon groups eligible shapes of static solid bodies into one compound whenever
more than one eligible shape exists. Disabled, one-way, concave, heightmap and
world-boundary shapes are excluded; excluded enabled shapes retain standalone
colliders. This changes the representation behind otherwise unchanged Godot shape
RIDs. The decision and membership predicate are visible in
[`rapier_collision_object_base.rs:200–259`](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/bodies/rapier_collision_object_base.rs#L200-L259).

The failure follows four operations:

1. `recreate_as_compound` destroys existing per-shape colliders, creates a compound,
   and writes its handle only to the anchor record. Other compound members retain
   invalid handles. [Source: lines 106–137](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/bodies/rapier_collision_object_impl.rs#L106-L137).
2. `remove_shape_idx` copies the removed record for resource-owner bookkeeping,
   erases it from `state.shapes`, then calls `recreate_shapes`. It does not destroy
   that record's collider first. [Source: lines 244–272](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/bodies/rapier_collision_object_impl.rs#L244-L272).
3. A two-to-one transition fails the compound membership predicate. Rebuilding
   therefore calls `destroy_shapes` and clears compound metadata before creating
   the remaining single collider. [Source: lines 24–87](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/bodies/rapier_collision_object_impl.rs#L24-L87).
4. `destroy_shapes` walks only the remaining shape records and skips invalid
   handles. It cannot reach the old compound handle after the anchor record has
   been erased. The old compound remains attached to the rigid body while the new
   single collider is added. [Source: lines 388–412](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/bodies/rapier_collision_object_base.rs#L388-L412).

Removing the nonanchor preserves the handle on the remaining anchor, so the same
destruction pass can remove the old compound. This predicts the experimental
index-0/index-1 asymmetry without invoking query-cache invalidation, shared shape
resources, contact warmstarting or the deferred BVH worker task.

## Consequences for CyberSand's retention contract

CyberSand's terrain bridge matches exact rectangle values and retains matching
Godot shape RIDs while removing and adding only the rectangle delta. That remains
a statement about the **Godot-facing resource lifetime**. Under the modern static
compound implementation, a membership change can destroy the whole compound and
recreate it, including the representation of retained rectangles. It does not
preserve a separate Rapier collider per retained rectangle. When membership is
unchanged, the addon instead replaces the compound geometry in place and attempts
to preserve the compound handle and its contact pairs. These are distinct cases.
See the [bridge at accepted main, lines 550–612](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/rapier_physics_bridge.gd#L550-L612)
and [addon membership handling](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/bodies/rapier_collision_object_impl.rs#L24-L57).

The ghost-collider operation intersects that real terrain mutation path: a chunk
can remove the first retained shape while other shapes remain. No performance
benefit from seam suppression or aggregated broad-phase proxies can qualify a
candidate that leaves removed geometry query-visible. Repeated delta additions
also deserve measurement because each addition can rebuild a growing compound;
source inspection alone does not establish a tick-time cost or a frame budget.

## Narrow repair candidate

The [research-only patch](../../../../tools/rapier_renaissance/upstream/patches/addon-0.36.1-preserve-removed-collider-lifetime.patch)
calls the existing `destroy_shape` helper on the copied removed record before
erasing it. That helper ignores invalid handles, preserves delayed-removal
bookkeeping, and removes a valid collider. It therefore covers both an anchor
record and an excluded standalone record without destroying a nonanchor's invalid
handle. [Helper source: lines 414–438](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/bodies/rapier_collision_object_base.rs#L414-L438).

This patch is a concrete causal test, not a selected migration fix. A repaired
candidate must run the exact failing and passing controls, then exercise three-to-
two and two-to-one transitions, disabled and one-way membership, shared resources,
shape replacement, entire-body removal, dynamic contact response, editor and
export libraries, and intended platforms. The source note has not performed those
checks or changed a production binary.

## Adjacent source-derived predictions

These remain hypotheses until separately measured:

- An excluded standalone shape removed while its body is compound also loses its
  recorded handle in the same branch, so its collider may survive removal.
- `shape_changed` and `set_shape` call `recreate_shapes` for every compound object.
  If an excluded standalone shape changes geometry while compound membership is
  unchanged, the early compound-update return may skip rebuilding that standalone
  collider. This is a separate update-path question, not a consequence of the
  removal patch. [Source: lines 199–216 and 301–335](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/bodies/rapier_collision_object_impl.rs#L199-L335).
- Resource sharing and index remapping can amplify stale-state symptoms. They were
  deliberately absent from the minimal confirmed removal experiment and should
  be introduced as additional controls rather than explanations required by it.

## Review and publication disposition

The runtime investigator and source investigator worked independently and compared
the predicted and observed asymmetry. Root owns the third independent review and
the research corpus integration. All artifacts remain Draft/HOLD. No upstream
issue, pull request or message has been published, and no production migration is
authorized by this record.
