---
title: RAPIER-RENAISSANCE-002 exact row-field integration experiment
status: Current
document-kind: reference
canonical-for: [rr002-row-field-integration-research]
scope: Executed mathematical alternative; no production adapter changes or throughput qualification
last-reviewed: 2026-11-30
related-documents: [README.md, source-models.md, dynamics-and-quality.md]
---

# Exact integration of the existing reconstructed field

A second mathematical experiment generalises the flat-water oracle to the donor's row-gauge field, including horizontal clamping and different observations at neighbouring rows. It removes rectangle-cover dependence to numerical precision in the tested cases. It deliberately preserves reconstruction errors. In the blocked-gauge example, exact integration still halves support and increases the spurious torque from 27.456 to 27.648.

This distinction matters to architecture selection. Better quadrature cannot recover physical information that the sampling scheme did not observe. Conversely, improved gauges can still produce representation-dependent forces if the same field is integrated using different per-collider grids.

## Executed model and evidence

The [standard-library Python apparatus](../../../../tools/rapier_renaissance_002/hydromechanics/row_field_integration.py) reproduces the gauge positions, row-silhouette scan, nearest-row extension and clamped interpolation in supplementary Pixelboats source `59913b22bfd2bd653718c95fc203d3cb18967d03`, blob `63a1de6eb26490a3d0005c0a03c6c1f99fb99c8f`. It receives deterministic cell observations; it does not run the native World, a fluid solver, Godot or Rapier.

The run retains [75 observations](evidence/row-field-01/row-field-results.jsonl), [102 checks](evidence/row-field-01/row-field-checks.json) and [exact identity](evidence/row-field-01/row-field-metadata.json). The checks cover independent analytic rectangle moments, agreement with the earlier exact flat-ramp integral, and equivalent-cover additivity. All pass. Profiles comprise flat Water, a stepped surface and fractional cell quantities; the last two are synthetic observation fields, not evolved fluid states.

Across the tested four covers, three angles, two immersion phases and three profiles, maximum cover-dependent differences under exact integration are approximately `5.68e-14` area units and `2.27e-13` first-moment units. The field itself is shared by an owner, derived from the common exterior silhouette. Volume quadrature is independent of that cover in exact arithmetic.

## Method and derivation

At each integer row, the donor observes wet fractions at two exterior gauge positions and interpolates them with horizontal clamping. Between successive row centres it linearly blends the two row functions. Split a body's polygon at those row centres and at both rows' left/right clamp positions. Within each resulting piece,

`w(x,y) = a + b*x + c*y + d*x*y`.

The wet area is the integral of `w`; vertical buoyancy torque about the common COM requires the integral of `x*w`. Thus only the polygon monomials `1`, `x`, `y`, `x*y`, `x²` and `x²*y` are needed. Coordinates are measured relative to the COM to avoid unnecessary cancellation from large world offsets.

For an edge from `A=(ax,ay)` to `B=(bx,by)`, integrate over the signed triangle with vertices `(0,0),A,B`. Expanding `x=ax*u+bx*v`, `y=ay*u+by*v`, the contribution for powers p,q is

```text
cross(A,B) / (p+q+2)! *
sum(i=0..p, j=0..q) [
  choose(p,i) choose(q,j) ax^i bx^(p-i) ay^j by^(q-j)
  (i+j)! (p+q-i-j)!
]
```

Summing signed edge triangles gives the polygon integral, including when the origin lies outside the polygon. The implementation clips each nonoverlapping rectangle and sums its contributions; it does not double-count shared zero-area boundaries or invent volume inside cavities. A different collision cover can therefore change computational work without changing the represented integral.

The model handles the donor's 192-row capacity and maintains its existing gauge observations. It is an integration alternative, not an alternative fluid-state authority. Surface resistance, moving-flow integration, buoyancy capacity limits and ownership transactions are outside this model.

## Negative result: blocked gauges remain wrong

For the fully submerged 24 by 12 rectangle, the unobstructed reconstructed field gives area 288 and zero torque with either integration method. With the right gauge zero and the left gauge full, local wetness is `(13-x)/26`, in COM-relative x. Its integral gives area 144. Its exact first moment is `-531.6923077`, giving upward impulse 7.488 and angular impulse +27.648 at the specified density, gravity and timestep.

The existing two-cell midpoint rule gives first moment -528 and torque +27.456. Its area integral is exact for this linear field, but the torque integrand `x*w` is quadratic. More accurate integration slightly increases the unphysical torque caused by the observation model. The [three retained submerged controls](evidence/row-field-01/row-field-results.jsonl) make that limitation explicit. The mirrored mathematical gauge control has opposite torque; this is symmetry of the model, not a claim that the discrete left/right wall coordinates have equal physical clearance.

## Cost, robustness and ownership implications

The tested configurations require up to 46 clipped polygon pieces, versus up to 84 original midpoint volume nodes. These counts are not comparable timing units: clipping and polynomial moments do more work per piece, and Python cost does not predict a C++ implementation. No native performance improvement is claimed.

A bounded native successor could precompute formula coefficients, reuse small fixed-capacity polygon buffers and combine geometry-independent row information across shapes. Before selecting it, measure native cost, worst-case row/clamp intersections, precision near integer silhouette transitions, explicit capacity refusal, and invariance under real copied geometry. Float32 pose/shape conversion can perturb continuous geometry even when raster masks match; that is a separate interface issue from exact mathematical integration.

The strongest architecture argument is to derive force geometry and sampling from one authoritative object geometry while allowing the collision backend to choose a different decomposition. This must not create a competing persistent body shape. Geometry version, COM, inertia and ownership generation still have to change atomically at the accepted transaction boundary. A force observer must reject a stale geometry version just as a collider consumer does.

The strongest counterargument is cost and complexity for limited current benefit. A fixed eight-proxy boat hull may not change its cover during play, and the current model is an explicitly bounded approximation. General exact integration introduces more code, numerical edge cases and qualification work. The measured static and dynamic cover witnesses justify further investigation; they do not authorise replacing the donor algorithm in production.

## Reproduction

```sh
python3 tools/rapier_renaissance_002/hydromechanics/row_field_integration.py \
  --output /absolute/path/to/new-row-field-record
```

This portable mathematical apparatus needs only Python 3's standard library. Its results remain a research comparison against a source-pinned reconstructed field, not a native benchmark or owner-hardware evaluation.
