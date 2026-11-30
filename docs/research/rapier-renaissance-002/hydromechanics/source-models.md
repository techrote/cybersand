---
title: Hydromechanical models, causal findings and integration alternatives
status: Current
document-kind: reference
scope: Source-pinned application model analysis and explicitly scoped diagnostic experiments for RAPIER-RENAISSANCE-002
canonical-for: [rapier-renaissance-002-hydromechanical-models]
last-reviewed: 2026-11-30
related-documents: [README.md, ../../../architecture/rigid-body-and-cellular-coupling.md, ../../../architecture/wave-flow-v1.md]
---

# Hydromechanical models and causal findings

## Three distinct meanings of Water pressure

| Mechanism | What it computes | What must not be inferred |
| --- | --- | --- |
| Accepted-main generic boundary/contact response | Material-density and optional Water-mass-scaled impulses at exposed body-mask neighbours, with separate moving-cell and ballistic observations | A depth-integrated hydrostatic pressure law or Archimedean buoyancy |
| Wave Flow's native derived head and retained face flux | Bounded local Water transfer and wave-like transport in the authoritative native material state | An SI pressure field or complete two-dimensional fluid velocity field available to bodies |
| Pixelboats donor's opt-in displaced-volume/wet-surface model | Reconstructed wet volume, buoyancy at sampled volume points, relative-flow surface resistance and entry resistance | Trapped-air displacement, compartment flooding, exact combined momentum conservation or a full pressure solve |

The first mechanism is visible in accepted-main [`accumulate_boundary_pressure`](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/native_extension/cyber_native_cell_world.cpp). Its neighbour loop does not integrate pressure with depth. The second is the explicit [Wave Flow source contract](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/include/cybersand/wave_flow.hpp). The third is implemented by the donor's [pure wrench accumulator](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/native/include/cybersand/hydromechanics.hpp) and [read-only native adapter](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/native_extension/workbench_hydromechanics.inc).

This distinction prevents an engine migration from being credited with a force model change that actually occurs above the engine. It also prevents a Water rendering or transport improvement from being assumed to improve rigid-body hydromechanics automatically.

For an opt-in donor body, the adapter skips the old adjacent-Water boundary heuristic before adding the hydromechanical wrench. It still assembles other native contact/arrival/passive contributions and booked spray-droplet impulses into the total body response. Thus “Wave supplies no vertical velocity to the surface-drag sampler” does not mean the complete application can never transfer vertical Water momentum. The relevant missing state is specific to the hydromechanical relative-flow model. [Boundary gate](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/native_extension/cyber_native_cell_world.cpp) · [Combined response](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/native_extension/workbench_granular_coupling.inc)

## Authority, geometry and transaction order

Native World owns cellular materials, fractional Water quantities, retained Wave flux and ballistic parcels. Godot/Rapier own live rigid-body pose and velocity. The main-thread owner copies body samples; the exclusive native owner installs transient geometry and computes copied observations. The body mask is separate from material storage. Overlap handling may move stored material, but painting a rigid body into the authoritative cell layer is not the representation.

The accepted-main adapter prepares swept occupancy, optionally reconciles material overlap, installs endpoint occupancy, then collects boundary and Workbench observations. These stages and the previous-sample state are visible in [`prepare_body_coupling`](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/native_extension/cyber_native_cell_world.cpp). The recovered static probe uses an explicit `resolve_overlap=false` control so a changing fluid state cannot explain the gauge and cover effects. Two supplementary `resolve_overlap=true` fixtures remain in the raw archive.

Ordinary accepted-main Workbench execution fences the next mechanical turn on completion of the prepared native body sample. Its completed transaction consumes one packet, advances controls, steps Rapier once, and publishes the next sample. Reduced wall-clock throughput therefore need not reduce support per mechanical step. This source interpretation was cross-reviewed with the computational investigator; it is distinct from the asynchronous general desktop route and explicit experimental coupling-clock modes. [Main transaction](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/main.gd) · [Worker transaction](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/simulation_worker.gd)

The Workbench response bridge admits at most one sample/step of age and scales an accepted impulse by `1/(1 + 0.25 age)`. It also rebases torque from sampled COM to current COM after positional correction. The generic bridge separately admits up to eight result-age ticks; these are different contracts. Actual sample-age distributions require live observation. A mathematical delayed-coupling model cannot establish that ordinary Workbench drops support. [Workbench bridge](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/workbench_physics_bridge.gd) · [Generic bridge](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/rapier_physics_bridge.gd)

## Pure model, units and bounds

All following quantities use cell coordinates, seconds and authored body mass. They are not calibrated SI ocean quantities. With downward-positive y, each volume sample contributes

\[
J_{B,y}=-\rho\,g\,\Delta t\,A_i w_i,\qquad
L_B=\sum_i(x_i-x_{COM})J_{B,y,i}.
\]

The implemented density parameter is bounded to 0.002–0.08 and drag/entry coefficients to 0–4. For the research rectangle, density 0.02, area 288, gravity 156 and timestep 1/60 produce upward impulse 14.976 at full immersion. At mass 3.5, ideal unbounded buoyant equilibrium requires displaced area `mass/density = 175` square cells, before other forces or capacity controls. That analytical expectation is separately compared with actual accepted-Rapier trajectories in the [dynamic dossier](dynamics-and-quality.md).

For a wet surface element, relative velocity includes body translation, angular point velocity and the sampled Water velocity. Positive entering normal speed receives a linear-plus-quadratic resistance; tangential slip receives signed quadratic skin resistance. A downward-facing surface adds entry resistance. There is no upright servo or added-mass pressure solution in this accumulator. The exact implementation is in [hydromechanics.hpp](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/native/include/cybersand/hydromechanics.hpp).

The integrated resistance is scaled using work and quadratic kinetic-energy terms in the sampled mean-flow frame. For one uniform external flow, negative work and the source scale can prevent the resistance impulse from overshooting the minimum-energy point along its impulse direction. This does not prove conservation of the coupled fluid/body system, nor passivity relative to every point of a spatially varying flow. A separate extreme-load capacity scales the combined wrench using a mass-times-32 impulse budget and an inertia-derived radius. Both scales are returned and should be retained in qualification output; lower forces caused by saturation are not an improvement in physical quality.

Wave-derived Water velocity uses an average of adjacent retained horizontal fluxes, divided by cell mass and sample timestep, multiplied by substep count, and clamped. It supplies no native vertical Wave velocity. Inertial Water uses its available two-component retained velocity. Current Water supplies no flow velocity through this path. Those differences affect drag interpretation even with identical visible Water shapes. [Adapter source](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/native_extension/workbench_hydromechanics.inc)

## Verified exterior-gauge sensitivity

**Question.** Can a geometrically separate obstacle change the body's inferred displaced Water without changing the body or its immediate wet boundary?

**Method.** The actual donor native adapter was loaded in an isolated Godot project. No Rapier class was loaded or stepped. The body occupies the continuous rectangle x ∈ [116,140], y ∈ [114,126] in a static pool whose Water begins at y = 96. Mass, inertia, pose, timestep, Water law and observation protocol are fixed. The wall is one cell wide and twenty cells tall, spanning y = 110–129. Moving it from x = 141 to x = 142 preserves its material quantity and all immediate Water neighbours. The probe records World Water quantity, actual native Boolean body mask, repeated-readback purity and explicit perimeter census.

| Controlled fixture | Reconstructed wet area | Upward buoyancy impulse | Angular impulse | Right immediate Water cells |
| --- | ---: | ---: | ---: | ---: |
| Open pool | 288 | 14.976 | approximately 0 | 12/12 |
| Right wall x = 141 | 144 | 7.488 | +27.456 | 12/12 |
| Same wall x = 142 | 288 | 14.976 | approximately 0 | 12/12 |
| Left touching wall x = 115 | 144 | 7.488 | −27.456 | 12/12 |
| Left wall x = 114, one-cell gap | 288 | 14.976 | approximately 0 | 12/12 |

The strongest equal-quantity pair is x = 141 versus x = 142: both contain 14,952,180 Water units. The open pool has 14,957,280, so open-versus-wall is not a same-quantity comparison. The x = 115 mirror wall touches the left boundary; it verifies the sign of the source formula but is not a geometrically mirrored noncontact control. The matching left noncontact wall is x = 114, which produces full lift. This asymmetry follows from the chosen integer gauge coordinates. [Actual raw rows](evidence/adapter-recovered-02/adapter-results.jsonl)

The row reconstruction chooses `floor(left)-1` and `ceil(right)+1`; foreign solid, foreign body or non-Water material at a gauge becomes zero wetness. The local wetness is then linearly blended between those observations. With the right gauge blocked and left gauge wet, the research body's 72 midpoint nodes receive

\[
w(x)=\frac{13-x}{26},\qquad x=\pm1,\pm3,\ldots,\pm11.
\]

Their total weighted area is 144; their first moment is −528 square-cell-times-cell units. Multiplying by −0.02 × 156/60 gives angular impulse +27.456 exactly. The computational investigator independently derived the same values from source and the pre-outage observations. The new native execution reproduces them with durable evidence.

**Interpretation.** This is an application observation approximation with a direct causal mechanism. The fully submerged body has Water connected around the finite noncontact wall and unchanged immediate wet perimeter, so a halving of ideal hydrostatic net lift is not explained by displaced volume. This result does not diagnose a solver, contact, sleeping, or scheduling defect.

**Countercontrols and limits.** The archive includes a baffle above the body, walls above and below it, half-height gauge obstructions, bilateral arrangements, and a closed-corridor control. A dry or disconnected compartment cannot inherit the open-pool expectation. Static Lava and Oil gauge substitutions change the observation like other non-Water materials; no chemical timestep occurs in those controls, so they are not evidence about reacting liquids.

## Verified dependence on rectangle partition

The donor's admitted Workbench owners use nonoverlapping local rectangles, common COM, mass and inertia. Volume integration uses `ceil(width/2) × ceil(height/2)` midpoint nodes independently for each proxy. Shared surface seams are excluded from surface resistance, but volume nodes still change when a rectangle is partitioned.

At body centre y = 96.5 and angle zero, the same exact 24 × 12 union gives:

| Cover | Volume nodes | Reconstructed wet area | Change from single rectangle |
| --- | ---: | ---: | ---: |
| One 24 × 12 rectangle | 72 | 144 | 0 |
| Horizontal heights 1 + 11 | 84 | 157.666667 | +9.4907% |
| Horizontal heights 3 + 9 | 84 | 159.84 | +11% |
| Vertical widths 1 + 23 | 78 | 144 | 0 |

Every cover has mass 3.5, inertia 210 and the same COM. The actual native Boolean mask digest is identical among these covers. It includes 312 cell centres at this exact half-cell boundary phase; that is the raster boundary convention, not a claim that the continuous geometric area has changed from 288. At this flat pose all rectangle boundaries are exactly representable, making it the strongest continuous-geometry control. The rotated comparisons also retain equal raster masks, but copied Vector2 arithmetic can introduce small subcell rounding differences and is separately cross-checked. [Actual records](evidence/adapter-recovered-02/adapter-results.jsonl)

**Implication.** Collision representation and force integration representation should be explicit separate concerns. Any future packing, local erosion, fracture or shape-merging change must compare the physical wrench as well as collision cost. Fewer shapes can alter quadrature and body response even when the occupied geometry is preserved. The current donor hull is fixed and nonfracturing; the result does not claim that it already experiences cover changes in play.

## Exact integration separates two errors

For open, fully filled Water cells below a flat integer waterline, the donor's row interpolation reduces to a one-cell ramp:

\[
w(y)=\operatorname{clamp}(y-y_{water}+1/2,0,1).
\]

That is a smoothed observation field. It differs from the sharp continuous-fluid indicator `y >= waterline`. The [research model](../../../../tools/rapier_renaissance_002/hydromechanics/integration_model.py) computes exact area and first moment for both fields using polygon clipping and polygon moments. It then evaluates the donor-style midpoint quadrature. Thus

`total error = midpoint error relative to reconstructed field + reconstructed-field error relative to sharp waterline`.

| Node spacing | Maximum area quadrature error | Maximum area total error | Maximum angular-impulse quadrature error | Maximum angular-impulse total error | Maximum nodes |
| --- | ---: | ---: | ---: | ---: | ---: |
| 2 cells | 64 | 64 | 10.5523 | 7.96253 | 384 |
| 1 cell | 1.02944 | 1.02944 | 2.56394 | 0.04796 | 1,536 |
| 0.5 cell | 0.150758 | 0.314384 | 0.636542 | 1.95320 | 6,144 |

These are maximum absolute errors across the explicitly defined 192 cases: widths 8, 24, 64 and 128; height 12; four rotations; four waterline phases; three spacings. Angular values are **uncapped buoyancy integration contributions**, not complete final wrenches for every hypothetical body's inertia. The mathematical model omits resistance and final capacity scaling. [Machine-readable summary](evidence/integration-01/integration-summary.json)

The wide, shallow, slightly pitched case illustrates cancellation. For width 128, angle 0.1 and phase zero, the reconstructed ramp's torque differs from the sharp-fluid value by +2.589741. At spacing 2 the midpoint contribution adds −10.552267; at spacing 0.5 it adds −0.636542. The denser rule is more accurate for the field it was given, while becoming less fortuitously accurate for a different target. Optimising node count or selecting sample density against one demonstration alone can hide this distinction.

Exact ramp integration is additive across all 48 tested cover/pose combinations within floating-point tolerance; analytical area/moment and reflection checks also pass. A 32-row comparison with the recovered native adapter agrees within approximately 5.14 × 10⁻⁵ area units and 5.84 × 10⁻⁵ angular-impulse units; copied float32 geometry is an expected contributing difference, not proved to be the only one. [Cross-check](evidence/integration-01/native-crosscheck.json)

The first alternative applies to a flat unoccluded field. A subsequent [executed row-field model](row-field-alternative.md) integrates the general piecewise-bilinear reconstruction using higher polygon moments and explicit clamped-gauge splits. It removes tested cover dependence but preserves the blocked-gauge bias; in that witness, exact integration increases the spurious torque slightly. Native computational cost, moving-field value and production numerical robustness remain open. It should not be installed merely because the mathematical integral is more accurate.

## Cavities, wakes and future hydraulic machinery

The donor documents a solid displacement hull, not a trapped-air vessel. The tested four-strip frame has 128 occupied cells² around an initially 160-cell cavity. Both wet and explicitly emptied cavities produce the same 128-cell² inferred displacement. This matches the selected representation. A floating ship with sealed air spaces, open flooding, cargo Water and slosh would require explicit compartment ownership, connectivity, mass transfer and persistence rules. An ObjectShard hole is not sufficient evidence of a sealed compartment.

The donor wake transfer samples actual wet native faces and applies bounded horizontal flux relaxation. It has a 64-face budget per owner and a 1,024-sample budget per physical sample. The body's resistance impulse and that relaxation are not an equal-and-opposite pair in common conserved units. Conservation of Water quantity therefore does not establish conservation of total momentum. [Wake source](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/native_extension/water_driver_coupling.inc)

The later [actual-native wake controls](surface-and-wake-controls.md) show that exhausting the per-owner face budget can make equivalent proxy orders write different regions and produce different post-feedback resistance. Surface controls also show that the exterior reconstruction does not distinguish the tested dry versus wet internal cavity boundary. These findings extend the model's known representation limits beyond buoyancy alone.

Hydraulic gates and pumps need another distinction. Displaced-volume lift supplies a vertical resultant appropriate to buoyancy in a gravitational reservoir. A closed gate separating different Water heads needs lateral pressure loading and a represented pressure/connectivity condition. Raising solver iterations in Rapier cannot manufacture that missing application-side load. This is a requirements question; it does not select a pressure solver, override the Water successor programme, or imply that every pixel fluid must become full computational fluid dynamics.
