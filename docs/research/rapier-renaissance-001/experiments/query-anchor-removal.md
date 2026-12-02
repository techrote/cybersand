---
title: Static compound anchor removal — isolated runtime finding
status: Current
document-kind: research
scope: Draft/HOLD research evidence only; no production backend change or upstream publication
last-reviewed: 2026-11-30
---

# Static compound anchor removal

**Draft/HOLD finding:** the official Godot Rapier 0.36.1 Linux editor library leaves
a query-visible collider after removing shape index 0 from a static body with two
distinct rectangle resources. The Godot body reports one remaining shape. Queries
still hit the removed shape's location and return two hits at the retained shape's
location. This persisted through six manual physics steps in each of three fresh
processes. The accepted CyberSand patched 0.35.2 library did not show that behavior
in three matching processes.

This is a migration blocker for this exact operation until fixed and requalified.
It is not evidence that every modern shape operation fails, that all versions of
Rapier core are affected, or that the CyberSand production runtime has changed.

## Minimal operation and controls

Create one inactive physics space and one static RID body. Attach two separate
rectangle shape RIDs, each with half extents `(5, 5)`, at local centers `(0, 0)` and
`(40, 0)`. Step once with `dt = 1/60`. Remove body shape index 0, flush callbacks,
step once, then step five more times. Query each original center using a radius-1
circle. The fixture invokes no CyberSand scene, cells, workers or gameplay code.
It does not call `space_update_queries`, mutate a shared shape, move a child, or
resize any shape.

| Runtime and operation | Three fresh processes: query results after six steps | Expected topology |
|---|---|---|
| Accepted patched addon 0.35.2, remove index 0 | Removed center: no hit. Retained center: one index-0 hit. | Correct |
| Official addon 0.36.1 editor, remove index 0 | Removed center: one index-0 hit. Retained center: two index-0 hits. | Ghost/duplicate |
| Accepted patched addon 0.35.2, remove index 1 | Original first center: one index-0 hit. Removed center: no hit. | Correct |
| Official addon 0.36.1 editor, remove index 1 | Original first center: one index-0 hit. Removed center: no hit. | Correct |

Freeing the entire body and stepping removed both query hits in every arm. Each
snapshot records the actual body RID, returned query RID, shape index, shape RID,
shape count, transforms, and rectangle extents. All twelve processes completed
without timeout or stderr. Process exit zero means the measurement ran; it is
not a product pass for the modern anchor-removal arm.

## Actual collision witness

The second fixture places the two static rectangles at `(0, 100)` and `(40, 100)`,
removes index 0, then drops two radius-2 dynamic balls from y=60 under gravity 980.
Both balls use cast-shape CCD. After 180 steps at 1/60 second, the modern library
supports the ball over the removed rectangle: y=93.00684, zero velocity, asleep,
in all three fresh processes. The accepted library's corresponding ball falls
through to y=4476.115 with downward velocity 2939.990 in all three processes.
The retained rectangle supports its ball in both versions.

This establishes actual collision response beyond the earlier scene-query
observation, within this fixture. The
[accepted-library receipt](../../../audits/2026-11-30-rapier-renaissance-001/experiments/ghost-collision/accepted-0352-patched.json)
and [modern-library receipt](../../../audits/2026-11-30-rapier-renaissance-001/experiments/ghost-collision/stock-0361-editor.json)
retain state and impulse checkpoints. Root separately reproduced the minimal
query finding with unchanged apparatus hashes; that is another investigator and
fresh processes on the same hardware, not a second hardware qualification.

## Runtime and evidence identity

All initial runs used exact Godot `4.7.stable.official.5b4e0cb0f`, binary SHA-256
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`, on this hosted
Linux x86_64 environment, reporting AMD EPYC 7763 and nine logical processors.
This is not Windows 11 / Ryzen 5600X / TITAN RTX owner qualification.

The accepted addon library is SHA-256
`566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`, the selected
0.35.2 / Rapier 0.35.1 cooperative BVH join backport. Its automatic pool is the
retained baseline. The modern library is the separate editor payload from the
official 0.36.1 release, SHA-256
`9ac402459932a4c69ecccdbba5e65c7691ddb36edd42acc5a2f130aed65c8d75`, requested with
`GODOT_RAPIER_NUM_THREADS=1`. No claim that the old arm honored this modern-only
worker override is made.

The [machine-readable summary](../../../audits/2026-11-30-rapier-renaissance-001/experiments/query-anchor-removal/summary.json)
links four complete receipts, each retaining all three attempts, exact source and
apparatus hashes, library and engine hashes, parameters, host identity, wall times,
watchdog and snapshots. The
[anchor-removal input](../../../../tools/rapier_renaissance/experiments/plans/query_anchor_removal.json)
and [nonanchor control](../../../../tools/rapier_renaissance/experiments/plans/query_nonanchor_removal.json)
run through the isolated
[Python runner](../../../../tools/rapier_renaissance/experiments/run_godot_lab.py).

## Source explanation under review

At addon commit
[`7bd25b62de20078419f059e6a157df5ded350902`](https://github.com/appsinacup/godot-rapier-physics/tree/7bd25b62de20078419f059e6a157df5ded350902),
the static compound stores its collider handle on its anchor shape. The removal
path removes the indexed shape from the stored list before rebuilding the
compound; destruction then walks the remaining list. Removing the anchor can
therefore discard the only stored handle before destruction. The index-0/index-1
runtime asymmetry supports this explanation. The independent source researcher
is retaining exact file/line evidence, and root owns independent reproduction.

A prospective repair must preserve the old handle until its collider is removed,
then rebuild or transition to the single-shape representation. This report does
not modify that source, select a binary, or qualify such a repair. Follow-up
controls should cover three-to-two, one-to-zero, disabled anchors, shape resource
replacement and static contact response, plus both editor and export artifacts.
