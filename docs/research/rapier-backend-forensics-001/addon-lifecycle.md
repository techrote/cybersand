---
title: Rapier backend forensics — addon compound lifetime controls
status: Current
document-kind: research
scope: Source-bound Linux Godot addon comparison and preserved lifetime-patch prototype; Research/Draft-HOLD, not production migration or upstream contribution approval
canonical-for: [rapier-backend-forensics-addon-lifecycle]
last-reviewed: 2026-12-01
related-documents: [README.md, version-api.md, kernel-parallelism.md]
---

# Addon compound lifetime controls

**The official Godot Rapier 0.36.1 Linux binary still reproduces the compound
removal hazard that blocks an unconditional upgrade.** Fresh tests compared it
with CyberSand's exact selected repaired 0.35.2 Linux library on pinned Godot
4.7. All 180 processes completed with valid receipts and no captured harness
errors. The selected runtime met all 90 specified topology/contact checks;
the official newer runtime met 24 and failed 66. These are repeated observations
over 15 small fixtures, not 66 independent defects.
[Structured results](../../../research/rapier-backend-forensics-001/addon-removal/results.json)

The new comparison extends the predecessor's existing evidence with disabled
anchors, three-child compounds, repeated removal and clear-all controls. It is
an isolated RID-level fixture: no CyberSand scene, cellular World, bridge or
production settings are loaded. The source-patch candidate below remains
unqualified because the paired source build ran out of disk space.

## Exact input and result custody

| Input | Identity |
| --- | --- |
| Accepted-main source | `2e8d81dd9510657e537e52a6e9e493e9576bf89c` |
| Selected addon/core | Godot Rapier 0.35.2 / Rapier 0.35.1, with selected cooperative BVH repair |
| Selected Linux library SHA-256 | `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a` |
| Official candidate | Godot Rapier 0.36.1 Linux x86_64 editor library from its release archive |
| Official library SHA-256 | `9ac402459932a4c69ecccdbba5e65c7691ddb36edd42acc5a2f130aed65c8d75` |
| Official archive SHA-256 | `2fbe3bf3a4a528c9b9b845a9511a1e51415030f06e335f93d1ae93ce5ae5d870` |
| Inspected candidate source | Addon commit `7bd25b62de20078419f059e6a157df5ded350902` |
| Godot | `4.7.stable.official.5b4e0cb0f`, Linux x86_64 |
| Godot binary SHA-256 | `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75` |

The selected binary was fetched from the exact accepted-main LFS object and
matched its recorded hash and size. The official archive matched GitHub's
release-asset SHA-256 before the Linux member was extracted. A binary comparison
does not establish that our source-patch candidate was built.
[Acquisition, predecessor and source-build record](../../../research/rapier-backend-forensics-001/addon-removal/source-origin.json)

Each variant ran three fresh processes for each requested thread label `1` and
`4`. **The labels are environment requests.** Official 0.36.1's recorded named
Rapier worker inventory matches the requests. The selected 0.35.2 addon does
not implement this environment control; its two labels are additional process
repeats, not proof of one- versus four-worker execution. Godot host workers are
also distinct from solver participation. The full decoded process records,
including source/binary identity in the companion summary and raw-output
hashes, are retained in
[observations.jsonl](../../../research/rapier-backend-forensics-001/addon-removal/observations.jsonl).

## Observed mutation controls

Entries below are query hit counts at the original child centers after a flush,
one positive step and five more positive steps. Each row represents six fresh
processes per runtime. All recorded physics/query fields agreed across those
six processes for the same runtime and fixture. This bounded repeatability is
not a coupled application replay guarantee.

| Fixture | Expected and selected 0.35.2 | Official 0.36.1 | Interpretation |
| --- | --- | --- | --- |
| Two children, remove anchor 0 | `[0,1]` | `[1,2]` | Removed footprint survives; retained footprint is duplicated |
| Two children, remove nonanchor 1 | `[1,0]` | `[1,0]` | Useful passing control |
| Three children, remove anchor 0 | `[0,1,1]` | `[0,2,2]` | Duplicate retained collision representation remains even when removed-center query disappears |
| Three children, remove middle 1 | `[1,0,1]` | `[1,0,1]` | Useful passing control |
| Shared shape resource, remove anchor | `[0,1,1]` | `[0,2,2]` | Not dependent on unique shape RIDs |
| Disabled child 0, remove enabled anchor 1 | `[0,0,1]` | `[0,1,2]` | Anchor is the first enabled compound member, not invariably array index zero |
| Single shape to zero | `[0]` | `[0]` | Noncompound removal control passes |
| Clear four shapes | `[0,0,0,0]` | `[1,2,3,3]` | Empty adapter shape list does not prove empty physics geometry |
| Repeatedly remove index zero | `[0,0,0,0]` | `[1,2,3,3]` | Positive steps between removals do not cure the lifecycle defect |

Freeing the entire body and stepping cleared all queried locations in these
query-transition fixtures. That bounds the observed orphan's lifetime; it is
not an endorsement of replacing ordinary production body mutation with destroy
and recreate. The snapshots also retain Godot's shape list, local transforms,
reported shape indices and subject-RID matches. Correct visible authoring state
can coexist with incorrect actual collider state.
[Per-process evidence](../../../research/rapier-backend-forensics-001/addon-removal/observations.jsonl)

## Actual contact consequence

The contact fixture places two small floor rectangles at `(0,100)` and
`(40,100)`, removes one, then drops a radius-2 dynamic ball over each former
footprint. Gravity is 980; it advances 180 manual 1/60-second steps and retains
contact impulses, states and intermediate checkpoints.

After **anchor removal**, the ball over the removed floor in the official
0.36.1 runtime stops at `y = 93.0068435668945` and sleeps. It records nonzero
contact impulse. In the selected 0.35.2 runtime it falls to
`y = 4476.115234375`, with downward velocity about 2939.99 and no recorded contact
impulse. The retained floor supports its ball in both versions. Removing the
nonanchor floor is a passing contact control in both versions.
[Contact rows and checkpoints](../../../research/rapier-backend-forensics-001/addon-removal/observations.jsonl)

This connects the query anomaly to real collision response. It is not merely
a stale editor display or a duplicate query result. The experiment does not
measure product performance or qualify Windows, Web or owner hardware.

## Source explanation and separate adjacent defect

In the inspected addon's
[`recreate_as_compound`](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/bodies/rapier_collision_object_impl.rs),
one compound collider handle is stored on the first enabled member's record.
`remove_shape_idx` erases that record before `recreate_shapes` destroys colliders
reachable through the remaining records. The previous anchor handle is then
unreachable by this cleanup path. That source sequence explains the retained
geometry and duplicated new compound. It is an addon lifecycle defect; the
experiment does not show that raw Rapier's `ColliderSet::remove` is defective.

The one-way child controls expose a **separate initial placement problem**.
The declared children lie at x=0,40,80, but before mutation the newer runtime
returns counts `[2,1,0,0]` at x=0,40,80,92; the selected runtime returns the
expected `[1,1,1,0]`. The official runtime retains the wrong pattern after
remove/resize/replace in these controls. Because initial placement is already
wrong, these fresh rows cannot independently establish a later resize/replace
bug. Placement must first be repaired before isolating refresh semantics.

The source makes this adjacent issue reviewable: `recreate_as_compound` creates
an excluded child's own collider, stores its new handle, then calls
`update_shape_transform` with the earlier copied record, whose collider handle
is stale. The predecessor's
[static-compound investigation](https://github.com/techrote/cybersand/blob/5e3c44ee47e9a183af25dd4af3a872ed5661bfa2/docs/research/rapier-renaissance-001/upstream/static-compound-lifecycle.md)
preserves additional placement/refresh candidate diffs. This mission does not
claim those candidates qualified from our unmodified official-binary tests.

## Preserved candidate and reproduction

The isolated
[anchor lifetime diff](../../../research/rapier-backend-forensics-001/addon-removal/anchor-lifetime.patch)
is copied from the pinned predecessor, with its Git blob and SHA recorded.
It destroys the removed record's collider before losing the handle. It is nine
added lines in the addon, not a Rapier core fork. A paired build was attempted
but failed with ENOSPC while compiling Rapier and Godot FFI; **neither a patched
addon build nor a patched-addon runtime pass is claimed**.

The [paired build runner](../../../research/rapier-backend-forensics-001/addon-removal/build_and_run.py)
validates 99 source/build inputs with an aggregate fingerprint, copies source
outside the application, preserves stock and candidate libraries, applies the
patch separately and runs the controls. Its relaxed research compilation profile
is explicit. Use a new scratch work directory and sufficient disk/memory:

```sh
python3 research/rapier-backend-forensics-001/addon-removal/build_and_run.py \
  --source /path/to/pinned-addon-source \
  --godot /path/to/Godot_v4.7-stable_linux.x86_64 \
  --work-dir /path/to/new-build-work \
  --output /path/to/results
```

For a binary-only comparison, the
[bounded runtime runner](../../../research/rapier-backend-forensics-001/addon-removal/run.py)
accepts `--godot`, `--library`, `--library-origin`, `--label` and `--output`.
It returns success for completed apparatus with valid receipts; actual topology
results remain independent fields. `--require-removal-correct` is a stronger
scoped product gate and must not convert original negative controls into passes.
The mixed one-way cases deliberately retain their initial-placement requirement,
so a lifetime-only patch is not assumed to clear that gate.

These results reinforce the synthesis owner's retained-backend decision and
provide an explicit future migration gate. They introduce no alternate
CyberSand ownership boundary or production workaround.
