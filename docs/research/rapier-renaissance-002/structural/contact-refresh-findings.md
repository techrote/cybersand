---
title: Retained contacts, changing mass centres and mechanical quality
status: Current
document-kind: reference
scope: Draft/HOLD accepted-runtime counterexamples, independently checked controls and contact-recycling interpretation
canonical-for: [rr002-structural-contact-refresh-findings]
last-reviewed: 2026-11-30
related-documents: [README.md, measured-findings.md, extended-protocol.md, requirements-and-opportunities.md, ../computational/wrapper-mutation-source-review.md]
---

# Retained contacts need a mass-property update contract

**Measured result:** changing the centre of mass can leave a resting compound
supported at an incorrect geometric height in the accepted runtime. The effect
first appeared during repeated erosion with the experimental exact rectangle
delta. A narrower control reproduced it through the **unmodified public
ObjectShard bridge's mass-only path**, retaining every collider. Opposite mass
movements produce opposite support errors. Boundary queries agree with the
reported geometry. Two distinct contact-refresh controls remove the error.

This is an isolated backend-and-bridge counterexample. The public ObjectShard
source is supplementary, unmerged M4 at
`eac25f8f8994ec4d2f52a35862a5ca18b6f1f275`; accepted main
`2e8d81dd9510657e537e52a6e9e493e9576bf89c` does not contain that integration.
The experiments do not instantiate live World transport, the full coordinator
or its motion/recovery barrier. They do not establish how a complete live M4
transaction would expose, reject or recover the discrepancy. No accepted runtime
or production source was changed. [Protocol](extended-protocol.md),
[public bridge](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/godot/scripts/object_shard_physics_bridge.gd).

## Exact runtime and independent review

Every mechanical case uses Godot `4.7.stable.official.5b4e0cb0f` and accepted
Linux addon SHA-256
`566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`.
The provenance identifies addon v0.35.2 at
`172c66f5a88bf1164c2b8cf2d775ed889edefd75`, rapier2d 0.35.1 and the cooperative
deferred-BVH receive repair. That repair is separate from this contact-refresh
investigation. Hosted EPYC measurements are not owner Windows/Ryzen results.
[Frozen runtime record](../../../../tools/rapier_renaissance_002/structural/frozen/godot/addons/godot-rapier2d/runtime-provenance.linux.json).

The [archive inventory](evidence/extended-01/archive-inventory.json) binds every
raw trace and source capsule. The [structural reducer](evidence/extended-analysis.json.gz)
checks 118 physics trials, their unions and unit-cell moments, actual mass-property
readbacks, queries and transition timing sums. Maximum mass-property relative
reconciliation error is `5.44e-8`, a binary32 observation rather than an owner
quality threshold. The computational investigator independently verified all
81 formal pin, rebind, Cargo, reverse-Cargo, transform-refresh and filter-hook
trials plus the native Cargo oracle. [Independent review](../computational/evidence/structural-contacts-independent-review.json).

## Repeated erosion exposes cumulative support error

A connected 64×32 perforated plate has the exact native-source 512-rectangle
cover and supports two simple bodies. After 600 fixed steps it loses 32 top-edge
cells, one every 12 steps. Every intermediate cover still has 512 rectangles.
All arms receive the same geometry and surviving-mass properties. A further
1,800 steps provide a 30-second tail; no native World or cellular tick runs.

Original full replacement settles onto the floor. Exact delta retains 511 shape
RIDs per edit and sleeps with its bottom **0.319595 cells above the floor**, in
all three fresh processes. The gap grows with cumulative COM-y change. Source
mass/shape receipts pass. Each edit's post-eight-step point queries find an
unchanged occupied cell and reject the deleted cell.
[Initial loaded sequence](evidence/extended-01/erosion-loaded-32-01.json.gz).

Interior queries are insufficient to establish contact coherence. Follow-up
rays cross two unchanged outer boundaries after the final step. Their backend
hit positions match the transformed body/local geometry, with zero world-boundary
error in the gap case. The actual collision surface is above the floor: this is
not just visual transform lag or a collider left at an old world position.
[Boundary controls](evidence/extended-01/erosion-boundary-refresh-01.json.gz).

Reissuing every unchanged local shape transform after mass/COM publication
removes the gap. Its extra API work is included in timing. In that paired batch,
the median of three per-process median transitions is 116.893 ms, compared with
83.411 ms for original full replacement. This is informative causal evidence,
not an established performance improvement.

## Constant mass and unchanged colliders: the Cargo control

The `cargo_shift` family retains the exact 512 structural rectangles. Thirty-two
unit-mass Sand Cargo cells occupy structural holes, contribute to rigid mass
and inertia, and have no structural collision shapes. Their prescribed states
have these independently calculated properties:

| Property | Upper Cargo | Lower Cargo |
|---|---:|---:|
| Structural cells / Cargo cells | 1,568 / 32 | 1,568 / 32 |
| Total rigid mass | 1,600 | 1,600 |
| Local COM x | 32.385 | 32.385 |
| Local COM y | 15.5625 | 16.1575 |
| Inertia about COM | 704,775.256666667 | 705,993.816666666 |
| Structural mask digest | 5861654704497898595 | 5861654704497898595 |

The actual frozen Registry independently constructs these admitted **active**
states and agrees with the physics oracle, including square-cell intrinsic
inertia 1/6. The shape-publication digest changes correctly: native source binds
Cargo mass distribution into that digest even with an unchanged structural mask
and rectangle array. [Native oracle](evidence/extended-01/native-cargo-moments-02.json).

The first native attempt placed Cargo in initial capture and was correctly
refused by `finish_preparation`, which admits structural material only. The
corrected probe activates the structural shard, then constructs active local
Cargo states through existing write/rebuild operations. The original rejection
and source remain in [native-cargo-moments-01](evidence/extended-01/native-cargo-moments-01.json).
This is not live Cargo transport, clock-preserving movement or a new admission
policy.

The unmodified bridge detects a mass-only publication and retains all 512 RIDs.
Its generic experiment label remains `full_replace_wake`; **no shape replacement
occurs in this family**. It wakes the body, updates mass/COM/inertia and preserves
the immediate pose. Actual stepping then creates a persistent support error:

| Mass change | Unmodified bridge's final floor gap | Diagnostic filter-hook control |
|---|---:|---:|
| COM y moves down 0.595 cells | +0.594833 cells | −0.0000305 cells |
| COM y moves up 0.595 cells | −0.595276 cells | −0.0000305 cells |

Positive gap denotes separation; negative gap denotes penetration. The reverse
control reaches maximum penetration 0.596130 cells before settling. All listed
final values repeat in three fresh processes. Unchanged-publication controls
remain at the floor, and boundary rays agree with current body geometry.
[Forward](evidence/extended-01/cargo-mass-only-01.json) ·
[reverse](evidence/extended-01/cargo-mass-reverse-01.json).

Internal matter movement is prescribed work here, not a closed-system energy
or momentum test. The specific mechanical oracle is that stable unchanged
support geometry with a COM inside its support footprint should not acquire
a persistent gap or penetration merely because its COM frame changed.

## Contact recycling is the leading source-derived mechanism

The computational investigator traced the specific source path and independently
closed its package identity. The accepted provenance's rapier2d 0.35.1 archive
SHA-256 is `74bfd393193e08a812ba0c83c7c844dff29979fd30f96de2854cdea507350065`.
Its `pair_update.rs` SHA-256 is
`4d92ea490e509cfe850801d2799b6e06b0f24fcde51441f42ec148d6507d3de1`, with Git
blob `b1f626c32235e9661828c8c80ec3f24254eafbef`, matching this investigator's
independent v0.35.1 tag retrieval. The package checksum, not merely the tag name,
is the exact upstream identity. [Source review](../computational/wrapper-mutation-source-review.md).

Full contact updates express solver anchors in the body COM frame and retain
COM-relative lever arms. Recycling permits local mass-property changes and
checks relative collider pose/rotation without comparing the COM used to define
the stored anchors. The accepted wrapper supplies additional mass/COM without
explicitly invalidating those anchors. [Rapier update](https://github.com/dimforge/rapier/blob/v0.35.1/src/geometry/narrow_phase/pair_update.rs),
[wrapper mass setter](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/rapier_wrapper/body.rs).

If an anchor was stored relative to local COM `c`, changing to `c + delta_c`
while retaining the old anchor introduces approximately `R delta_c` into the
reconstructed world point. Correcting that apparent contact error can translate
the body by approximately `−R delta_c`. For these nearly horizontal bodies,
the prediction is floor gap near the signed COM-y change. Forward and reverse
offsets follow that prediction; residuals remain visible, without an assertion
of exact numerical identity or a universal error bound.

The transform-refresh control forces a full update because the wrapper reissues
shape/parent state. A narrower diagnostic adds one exception to a distant,
shapeless static sentinel. The wrapper enables `FILTER_CONTACT_PAIRS` for bodies
with an exception, and Rapier excludes hooked pairs from recycling. No tested
floor/load contact is excluded. Every arm in this later revision creates the
same sentinel; the hook is enabled before settling. [Hook selection](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_body.rs).

Both interventions remove the signed Cargo errors and cumulative erosion gap.
The source, sign prediction, boundary observations and interventions strongly
support recycling as the cause. This is a causal interpretation, not a direct
internal recycling counter or profiler sample. A narrow upstream instrument
should count full/recycled updates and verify COM-frame invalidation directly.

## Performance opportunity and limits

In the final paired 32-edit batch, each process is reduced independently before
summarizing three fresh processes. Edits within one process are correlated.

| Arm | Median per-edit install + eight steps | Median sum of 32 measured transitions | Final gap |
|---|---:|---:|---:|
| Original full replacement | 84.462 ms | 2,901.699 ms | −0.0000305 cells |
| Exact delta | 11.383 ms | 383.663 ms | +0.319595 cells |
| Delta with diagnostic hook | 12.253 ms | 405.182 ms | −0.0001068 cells |

Hook-arm maximum observed penetration is 0.001144 cells, versus 0.001053 for the
original. These are measurements, not acceptance thresholds. Its three process
transition sums range 405.072–632.589 ms, retaining hosted timing variation.
Sums exclude the four intervening steps per edit and the settling tail; they
are not total application latency. [Hook batch](evidence/extended-01/erosion-recycling-hook-01.json.gz).

The diagnostic exception is **not a production collision policy**. Its setup
precedes the timing window; disabling recycling can change steady contact cost
in larger worlds. This fixture has three dynamic bodies, no evolving material,
no live motion barrier and no callback/constraint-graph qualification. A
successor should preserve backend body ownership and contact correctness while
testing narrow COM-aware invalidation and bulk shape publication. Passing this
corpus would be necessary evidence, not complete integration qualification.
