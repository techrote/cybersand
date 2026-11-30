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

## Independent review of the subsequent dynamic witness

The follow-on [dynamic dossier](../hydromechanics/dynamics-and-quality.md) and its
exact retained `adapter-probe.gd` and `adapter-common.gd` were independently read.
The reviewed compressed trajectory archive has SHA-256
`2549324d8caadf50375a09af0e19620cb0331369b4b9d73eb4d1840337dac1dc`.
The structural reduction [review_hydro_dynamics.py](../../../../tools/rapier_renaissance_002/structural/review_hydro_dynamics.py)
does not call the hydromechanical author's analysis code. It reconstructs exact
occupied cell unions, analytic mass moments, discrete impulse response, sharp-plane
polygon clipping and the restricted native midpoint equilibrium independently.

All four axis-aligned covers have area 288, centroid `(0,0)` and analytic inertia
210 at common mass 3.5. The reduction reproduces the final-window native cover
spread of 0.7570246379 cells and the oracle spread of 0.00001118978 cells.
Independent native-model roots are 97.1458333, 96.8939394, 97.6509259 and
97.1458333. The respective local wet-area derivatives are 48, 44, 43.2 and 48;
the associated small-heave periods match the dossier's independent predictions.
These calculations support the identified representation-dependent restoring
force, rather than relying solely on a visual comparison of trajectories.

The actual source interventions are appropriately narrow: body gravity scale is
zero; the common gravity impulse is 9.1 per step; damping and sleep are disabled;
the frozen branch does not tick the World; Current-law Water has zero wake-face
changes; and the oracle replaces only buoyancy after asserting capacity scale 1.
Native surface resistance remains in the applied impulse and torque. The
independent polygon calculation agrees with the recorded oracle replacement
force within about 9.5×10⁻⁷ impulse units, consistent with the recorded Vector2
precision. The frozen floating trajectories' impulse-to-velocity residual is
about 2.2×10⁻⁷ cells/s. The pitched witness independently infers inertia
209.999993 from torque and angular acceleration. These residuals describe the
retained traces; they are not newly declared physical acceptance tolerances.

One strengthening control was requested: the original dynamic probe sets mass
and inertia but does not retain actual `body_get_param` readbacks of mass,
inertia, COM, gravity scale and damping. Its metadata records intended values.
The half-grid covers have an exact common analytic COM, and the measured force
response supports the intended mass and inertia, but explicit readback is still
preferable to assuming automatic COM construction. Small float rounding in
automatic COM cannot plausibly account for the observed three-quarter-cell
heave difference; the fixed-pose native witness already establishes the force
bias independently of Rapier mass properties. Subsequent readback evidence should
be appended with its own source identity instead of rewriting the earlier trace.

The early Wave-law attempt is correctly retained as a confounded control because
coupling preparation can write wake feedback even without a World tick. The two
live Wave trajectories are also correctly described as unsettled mixed-coupling
observations. Their numerical variation cannot establish comparative damping or
equilibrium quality for a production boat.

## Consequence for a canonical occupied-union interface

A separate **derived** force geometry is a high-priority hypothesis, with a
precise distinction between two kinds of union. ObjectShard has authoritative
local unit-cell solid occupancy; the continuous union of those unit squares is
well defined. Ordinary Workbench bodies can contain authored fractional
rectangles. Their canonical geometry would be the continuous admitted rectangle
union, not automatically the set of raster cell centres marked by transient
occupancy. The equal-hash controls prove one raster equivalence; they do not
license substituting raster area for continuous displacement.

Force samples could be generated from that canonical union and an explicitly
versioned fluid observation, while collision decomposition remains free to serve
contact, query and mutation costs. The relevant invariant is the same world
force and torque for the same authoritative solid, pose, velocity, fluid field
and parameters. A separate cache must retain geometry revision, body generation,
COM/mass identity and sample age under the existing transaction barrier. It
must not retain force geometry from a pre-fracture body after ownership changes.

The fixed-pose and dynamic witnesses support investigating this separation.
They do not yet choose exact polygon integration over a canonical weighted grid
or another bounded approximation. A canonical grid could remove cover-dependent
nodes while retaining translation/rotation aliasing. Exact integration could
remove quadrature error for a stated reconstructed field while costing more to
build, update or evaluate. Surface resistance also needs its own invariance
controls: the dynamic oracle retains the donor's resistance, and a static
equilibrium has no velocity-dependent drag. Near-equal floating heights therefore
do not prove cover-invariant handling, damping or full hydromechanical wrench.

**Blocked gauges remain a separate mechanism.** Exact integration of a field
that incorrectly infers half-wet volume still integrates that incorrect field
accurately. A canonical union alone does not infer whether Water connects around
a finite wall, sits in a sealed compartment, or is absent. Occluded observations
must be distinguished from confirmed dry samples before a replacement sampling
rule can preserve connected-fluid and flooding semantics. Extending a gauge
through arbitrary solid material would also be an unjustified shortcut.

The frozen-reservoir controls preserve Water quantity while deliberately
disabling World advancement and overlap resolution. That is valuable for causal
isolation, but does not qualify displaced-volume exchange, ejection, wake
momentum or full fluid/body conservation. The live Wave controls and future
moving-boundary experiments are necessary before the same architecture could
be judged for boats, damaged hulls, pumps or deformable floating structures.

## Follow-up readback, surface and ordering review

The requested actual-property control is now available in hydro checkpoint
`cdcb2de30a6e9dad69725bb8ff1d8b02485651f7`. Independent structural reduction
confirms all four covers read back mass 3.5, inertia 210, local and direct COM
(0,0), zero effective gravity and damping, and disabled sleeping. These are new
two-step observations of the same setup, not properties retroactively inserted
into the earlier thirty-second records. [Independent review receipt](evidence/recovered-02/hydro-boundary-independent-review.json),
[review program](../../../../tools/rapier_renaissance_002/structural/review_hydro_boundary.py).

The additional moving-surface control closes another useful gap. With the same
24×12 continuous union, native Boolean occupancy hash, pose, velocity, mass and
inertia, resistance angular impulse is 0.703210 for one rectangle and 0.272305
for the horizontal 1+11 cover. The volume-only oracle therefore cannot be treated
as a complete cover-invariant wrench. Surface sample locations, weights and
wetness reconstruction need their own qualification. The four stationary-Current
controls have no wake writes and no active numerical wrench clamp. [Hydro surface
interpretation and raw evidence](../hydromechanics/surface-and-wake-controls.md).

Reversing eight columns of the same 128×64 solid is a different causal control:
the continuous rectangle multiset, candidate positions, mass, motion and native
mask remain identical, but traversal changes. Both Wave orders exhaust the
64-face budget and retain the same summed flux. Independent review finds 128
different retained face/flux triples between the two results and a 6.566% change
in horizontal resistance. The smaller unsaturated order pair has identical
retained flux and resistance. This is evidence about bounded feedback allocation,
not merely floating-point summation or a changed solid. Reversing body velocity
produces only a 0.0259% resistance difference, so the forward reduction must not
be generalized as a symmetric improvement.

This matters directly to future collider retention. The structural exact-delta
instrument intentionally maintains separate canonical publication order and
actual server shape order. A force interface should consume an explicitly defined
material/geometry representation, not accidentally inherit whichever collider
indices survive a removal. Canonical ordering alone makes results reproducible;
it does not make a truncated spatial budget physically balanced. A successor
must evaluate geometry-derived boundary sampling and allocation under the same
bounded-work contracts. The donor's fixed authored Pixelboats hull is different,
so none of these paired controls establishes a current live hull-edit defect.

## Vehicle loading review and the distinct COM contracts

The subsequent [vehicle/ship analysis](../hydromechanics/vehicles-and-ships.md)
correctly distinguishes a feel preset from added material. Independent structural
review verifies all eight donor source hashes, reconstructs the six-rectangle
hull's area, centroid and inertia directly, then recomputes each hypothetical
point-cargo mass and moment without importing the hydro reference implementation.
The same total mass 5.6 can have inertia 595.8343 for a central point load,
953.3348 for uniform mass scaling or 1334.6688 for the curated Loaded preset.
The latter applies both the 1.6 mass factor and the 1.4 additional inertia factor.
[Independent review](evidence/recovered-02/hydro-vehicle-independent-review.json),
[review source](../../../../tools/rapier_renaissance_002/structural/review_hydro_vehicle.py).

Independent half-plane polygon clipping at all fourteen published equilibrium
roots gives maximum displaced-area error `5.68e-14` and first-moment residual
`4.13e-12`; the largest inertia discrepancy is `1.14e-13`. This validates the
stated sharp-plane mathematical roots and mass bookkeeping. It does not validate
the native midpoint model, dynamic stability, the root stiffness calculation,
Cargo admission or a real finite-volume load. Point cargo deliberately adds no
intrinsic inertia and no displaced volume.

The source distinction is consequential. The supplementary Workbench compound
parser requires proxy centres relative to the sampled COM, its area centroid at
that COM for multiple proxies, and immutable mass/inertia/geometry within a
retained session. The bridge reads actual backend COM, but that readback does not
remove the admission rules. Off-centre loading would require a revised coordinate
and session transaction, not merely writing a new backend COM. This differs from
M4's active local Cargo state and mass-only publication path used in the structural
counterexample. No generic live Pixelboats mass-update defect is inferred from
the separate M4 result. The reviewer executed source and mathematical checks
only, during the principal's long application run; no additional runtime or
native compilation competed with that measurement.
