---
title: Structural cross-review of hydromechanical geometry findings
status: Current
document-kind: reference
scope: Independent review of equivalent geometry controls and force-integration architecture hypotheses
canonical-for: [rr002-structural-hydromechanical-review]
last-reviewed: 2026-11-30
related-documents: [README.md, ../hydromechanics/source-models.md]
---

# Cross-review: geometry equivalence and hydromechanical force

## Reviewed identities and conclusion

The structural investigator independently read the Pixelboats adapter at public donor `59913b22bfd2bd653718c95fc203d3cb18967d03`, Git blob `63a1de6eb26490a3d0005c0a03c6c1f99fb99c8f`; the pure wrench accumulator; the recovered native adapter output; and `integration_model.py` with its written limitations. The recovered adapter JSONL reviewed on 2026-11-30 has SHA-256 `4edf6378936b12bbf1b2eb8117b08571520d39745876b76b262c34ae4152ddf1`. [Adapter source](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/native_extension/workbench_hydromechanics.inc), [native evidence](../hydromechanics/evidence/adapter-recovered-02/adapter-results.jsonl), [model and interpretation](../hydromechanics/source-models.md).

**The equivalent-cover result is well controlled and its source mechanism is identified.** The same collision union and native Boolean occupancy do not guarantee the same force sample set. The source generates a separate midpoint grid inside each collision rectangle. Exact collision geometry, force quadrature and mass representation are therefore related but distinct invariants.

## What the cover controls establish

At the axis-aligned body centre `(128,96.5)`, all four covers describe the same continuous `24 × 12` rectangle, use common COM, mass3.5 and inertia210, and have native Boolean mask digest `a7651ebdaf5e139624a6de4d875d5de2d9b312ba0e31c174b845db190c9289a4`. Repeated readback is pure, overlap resolution is disabled, Water quantity is unchanged and final load scaling remains1. The source's exactly representable flat geometry is the strongest control; rotated cases can additionally contain small copied-float geometry differences.

| Cover | Volume nodes | Observed reconstructed wet area |
| --- | ---: | ---: |
| One rectangle | 72 | 144 |
| Horizontal heights1+11 | 84 | 157.6666667 |
| Horizontal heights3+9 | 84 | 159.84 |
| Vertical widths1+23 | 78 | 144 |

The 312 raster cell centres at this boundary phase reflect inclusive/tie raster conventions; continuous area remains288. Equal raster hashes rule out a changed sampled occupancy union. They do not establish equal force nodes, because the force path explicitly bypasses a single global body grid. The vertical split also shows that a larger node count alone is not a guarantee of a closer answer.

For integer rectangle dimensions, the source's node count is

`ceil(w/2) ceil(h/2) = [wh + (w mod2)h + (h mod2)w + (w mod2)(h mod2)] /4`.

Thus parity and partition edges can change both cost and sample placement while total occupied area stays fixed. This is a mathematical property of the implemented quadrature, not a measured solver defect.

The admitted ordinary Workbench parser rejects overlapping local rectangles, and the donor's six authored hull rectangles have disjoint interiors. There is no demonstrated volume double-counting defect from overlapping admitted hull geometry. Any future compound representation must preserve that union/overlap contract or explicitly deduplicate volume. ObjectShard's canonical structural cover also has disjoint interiors, but it is not currently the same ordinary Workbench opt-in hydromechanical owner path. A future geometry-edit regression is a requirement to test, not an observed live Pixelboats event.

## Why the exact-integration research is useful

The model correctly separates midpoint quadrature error relative to the reconstructed field from reconstruction error relative to a sharp continuous waterline. Its polygon formulas integrate area, first moments and the cross moment required for the torque of a linear vertical wetness ramp. Integration is additive across disjoint polygons, so exact covers give the same result within floating precision. The checks include an independent rectangle-moment identity, flat immersion area and reflection symmetry.

The present exact alternative is deliberately limited to an open, unoccluded flat full-cell Water field. General source reconstruction blends two horizontal gauges on adjacent rows and clamps each horizontal interpolation. That produces multiple pieces with vertical and horizontal boundaries, not one universal linear ramp. Extending integration to this case needs explicit clipping at those changes and the corresponding higher moments. The dossier states this limit and does not claim an already implemented replacement.

The proposed architectural separation is sound as a research direction: derive force integration from authoritative solid geometry and the same copied fluid observation, while allowing collision packing to serve contact/query cost. It must remain derived data under the same transaction barrier; it must not create another material or mass authority.

Strong counterarguments are additional cache/invalidation work, more representations to qualify, bounded integration complexity, handling of small or fractional authored geometry, and the possibility that reconstruction error dominates any quadrature improvement. A canonical sampling grid may be cheaper to qualify than exact polygon integration, but would need its own coverage weights, rotation, cavity and convergence controls. Denser sampling alone may reduce error for the reconstructed field while worsening accidental agreement with a different physical target; the model's error decomposition exposes that possibility.

## Gauge obstruction and cavities

The clean right-wall control at x141 leaves all immediate Water neighbours intact, while x142 preserves wall quantity and restores full inferred lift. This distinguishes a gauge reconstruction effect from changed displaced body volume. The left x115 wall touches the body, so a bilateral-wall case must not be described as symmetric noncontact. The mirrored noncontact left wall is x114. The hydro dossier now makes those distinctions.

A dry cavity inside a four-strip frame does not establish trapped-air displacement. The current model explicitly integrates occupied solid hull volume and has no sealed-air/compartment state. Structural holes, closed collision outlines, fluid occupancy and hydraulic connectivity require separate authoring and persistence rules before boats with flooding or gas compartments can be represented coherently.

## Successor experiment requested

Retain one fixed fluid observation and one authoritative occupied union. Compare current per-rectangle midpoint sampling, a canonical union sampling rule and exact integration where analytically available. Measure force and torque across translation phase, rotation, mass/COM offsets and equivalent cover changes; record node count and actual native time separately. Then re-enable evolving Water and mechanical motion to see whether fixed-pose improvements survive coupling delay, displacement and contact. This ordering tests representation quality before attributing behavior to Rapier or choosing a production force interface.
