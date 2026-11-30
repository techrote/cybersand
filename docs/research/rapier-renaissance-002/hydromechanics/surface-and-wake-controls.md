---
title: Hydromechanical surface, capacity, wake-order and body-property controls
status: Current
document-kind: reference
canonical-for: [rr002-hydro-surface-wake-controls]
scope: Actual supplementary-native observations and a small accepted-Rapier property control; no production qualification
last-reviewed: 2026-11-30
related-documents: [README.md, source-models.md, dynamics-and-quality.md, continuation-experiment-protocol.md]
---

# Surface resistance and bounded wake sampling have separate quality contracts

The supplementary adapter's mechanical behaviour depends on more than buoyancy quadrature. Actual native controls show cover-dependent surface resistance, an inability to distinguish the tested dry and wet cavity surfaces, timestep-dependent saturated force bounds, and a wake feedback pattern that depends on proxy traversal when its per-owner budget is exhausted. These are application-side observations; no backend migration is evaluated.

The [machine-readable reduction](evidence/boundary-controls-summary.json) binds exact raw and apparatus identities. All runs use source-matched diagnostic donor native SHA-256 `1f970638adc33fcb8cd15d4d288d908d20ef6bb1f1f9b45f2c16b903c3d521dc`, with all 120 declared inputs matching donor `59913b22bfd2bd653718c95fc203d3cb18967d03`. Godot is the previously recorded 4.7 Linux binary. Only the final four body-property controls load accepted Rapier; all surface/wake witnesses use no Rapier and no native World tick.

## Surface resistance also depends on the exact cover

Four exact covers of the same 24×12 solid are sampled at COM `(128,96.5)`, angle 0.3 radians, velocity `(20,5)`, angular velocity 0.5, mass 3.5 and inertia 210. Current Water provides zero external fluid velocity and no wake write. Native Boolean occupancy hashes agree, with 288 occupied cell centres. All capacity and resistance scales are one.

| Cover | Wet area | Reconstructed wetted perimeter | Resistance impulse x | Resistance impulse y | Resistance angular impulse |
|---|---:|---:|---:|---:|---:|
| Single | 157.44294 | 36.34401 | −1.157698 | −0.418502 | +0.703210 |
| Horizontal 1+11 | 156.99035 | 37.20713 | −1.243346 | −0.445024 | +0.272305 |
| Horizontal 3+9 | 157.43553 | 37.12550 | −1.225392 | −0.439411 | +0.395463 |
| Vertical 1+23 | 157.32883 | 36.34401 | −1.157684 | −0.418548 | +0.702528 |

The same occupied solid can therefore acquire different resistance torque as well as buoyancy. The source places surface samples independently on each proxy, filters shared seams, and evaluates reconstructed wetness/flow at an offset point. Changing a cover changes the sample locations and weights. The [buoyancy-only oracle](dynamics-and-quality.md) intentionally retains this surface model; its success in a simple heave fixture is not evidence that every resistance or pitch property becomes cover invariant. [Surface raw records](evidence/surface-controls-01/adapter-results.jsonl) · [Sampler source](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/native_extension/workbench_hydromechanics.inc)

## Dry internal surfaces are reconstructed as wet in the frame witness

The four-strip frame has solid area 128, outer perimeter 72 and inner perimeter 56. Its 160-cell cavity is either entirely Water or explicitly Empty. The exterior Water census and frame geometry are unchanged. In both cases the adapter reports wetted perimeter **128** and resistance impulse **(−2.2773333, 0)** for horizontal speed 20. The complete hydromechanical dictionaries agree.

This result extends the earlier displaced-solid-volume observation. Buoyancy from 128 solid cells is consistent with the donor's chosen solid-volume representation; it does not promise displacement by enclosed air. Surface resistance, however, also uses the exterior-gauge reconstruction, so this instrument cannot distinguish the tested dry interior boundary from a wet one. It is a concrete representation limit for future cavities and flooding, not proof that the donor currently supports a sealed air compartment incorrectly. The probe does not evolve the cavity or claim a physically complete pressure balance.

## Resistance, entry response and timestep controls

All 19 surface fixtures have nonpositive resistance-only kinetic-energy change in the stationary uniform Current frame. That verifies the observed impulses against their declared frame; it is not combined body/fluid energy conservation. The extreme high-speed case also activates the overall wrench capacity, so it must not be compared as an uncapped drag measurement.

At equal vertical speed magnitude 20 and full immersion, setting entry coefficient `slam=0` gives symmetric resistance impulses of −2.352 downward-motion resistance and +2.352 upward-motion resistance. With `slam=1`, downward-motion resistance becomes −3.952 while upward resistance stays +2.352. The source applies this extra coefficient to entering downward-facing wet surfaces even when the body is already fully submerged. Thus the authoring term “entry resistance” also tunes directional submerged resistance under this approximation; it is not gated solely on crossing the free surface. This is an intentional formula property to expose in tuning, not an inferred solver fault. [Pure accumulator](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/native/include/cybersand/hydromechanics.hpp)

Ordinary uncapped controls at 30, 60 and 120 Hz scale impulse linearly with `dt`. A deliberately extreme low-mass control (`m=0.01`, density 0.08, fully submerged area 288) instead saturates at `32m≈0.32` upward impulse **per sample** at every frequency:

| Frequency | Upward impulse | Equivalent upward force | Capacity scale |
|---|---:|---:|---:|
| 30 Hz | 0.32 | 9.6 | 0.00267094 |
| 60 Hz | 0.32 | 19.2 | 0.00534188 |
| 120 Hz | 0.32 | 38.4 | 0.01068376 |

This stress control is admitted by the native research interface but does not represent the default authored boat. Its purpose is to show why timestep comparisons must retain cap diagnostics: a per-sample numerical impulse limit is not a timestep-independent force limit. Lower force under a different cadence is not automatically better stability.

## Bounded wake feedback depends on proxy order

The strongest order pair describes the same 128×64 solid using eight 16×64 columns. Reversing their array order changes no occupied cell, pose, velocity, mass, inertia or candidate surface locations. The body is fully submerged at `(128,168)`, moves at horizontal speed 20 and has mass 20. Before the observed transaction, authoritative Water is removed only from the already occupied solid footprint, identically in every paired fixture. The normal overlap/wake path is then enabled. Every record verifies zero displacement, unresolved overlap and correction, unchanged Water quantity, inactive numerical wrench capacity, and pure repeated response readback.

| Condition | Changed faces | Candidate attempts | Native capacity-hit counter | Resistance impulse x |
|---|---:|---:|---:|---:|
| Current, ascending columns | 0 | 0 | 0 | −7.1680002 |
| Current, descending columns | 0 | 0 | 0 | −7.1680002 |
| Wave, ascending columns | 64 | 128 | 25 | −7.1680002 |
| Wave, descending columns | 64 | 128 | 25 | −6.6973472 |

Both Wave cases write the same summed retained flux, 2,275,424 native units, but to different faces. The ascending case's changed x coordinates span 61…95; the descending case spans 161…193. They exhaust the existing 64-face per-owner budget before all exterior candidates are considered. The global 1,024-attempt budget is not reached. Reversing the order changes horizontal resistance by approximately **6.566%** in this witness, before any World or Rapier step.

The source first writes bounded wake relaxation during coupling preparation, then the read-only body-result function samples the resulting field. Its velocity observations use exterior row gauges. The right-side feedback reaches those gauges differently from the left-side feedback. With reverse velocity −20, the same order pair gives +7.1680002 versus +7.1661468 resistance impulse, demonstrating that the forward difference is not a universal symmetric drag reduction. [Wake traversal](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/native_extension/water_driver_coupling.inc) · [Post-preparation force observation](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/native_extension/workbench_granular_coupling.inc)

A smaller 32×16 solid, also split into eight columns, supplies the important unsaturated control. Both orders visit 160 candidates, change the same 48 faces, record zero capacity hits and produce exactly equal retained flux and resistance impulse `(-1.6755942,0)`. Total torque differs only at approximately 10⁻¹⁵ from summation order. This separates meaningful budget/traversal sensitivity from ordinary floating-point summation. The same-body order pairs are the causal comparisons; comparing large and small bodies is not a throughput benchmark.

The first wake attempt used `resolve_overlaps=false` and inadvertently excluded the intended wake-feedback path, even with Wave law selected. Its six zero-wake records remain as a negative/gated-path control in [wake-order-01](evidence/wake-order-01/archive-manifest.json). The corrected six-case witness is in [wake-order-02](evidence/wake-order-02/archive-manifest.json); the twelve-case set adds the small-body and reverse-motion controls in [wake-order-03](evidence/wake-order-03/archive-manifest.json). The first attempt did not substantiate the wake-order hypothesis.

This does not establish a current live Pixelboats geometry-edit defect: the donor's authored hull has a fixed six-proxy order and different dimensions. It does establish that a future geometry representation, large hull or bounded-feedback policy must qualify order and budget behaviour. Sorting proxies to favour one demonstration would not solve the physical representation question. Candidate alternatives include geometry-derived boundary sampling, balanced budget allocation, and explicitly separated observation/feedback transactions; each needs cost, conservation, determinism and moving-Water evaluation.

## Independent source-equation replay identifies the complete measured mechanism

A separate standard-library [Python replay](../../../../tools/rapier_renaissance_002/hydromechanics/wake_replay.py) reproduces **every recorded face-flux value, wake diagnostic and resistance/mean-flow result** in all twelve corrected witnesses. Its 150 checks pass against the retained native raw bytes. This is an executed mathematical model cross-checked against native measurements, not another native measurement or a throughput benchmark. [Model metadata](evidence/wake-replay-01/wake-replay-metadata.json) · [Results](evidence/wake-replay-01/wake-replay-results.json) · [Checks](evidence/wake-replay-01/wake-replay-checks.json)

The large body spans x = 64…192, so the reconstructed row gauges are at integer cells **63 and 193**. Left-facing wake nodes write face x = 61; the velocity sampled at gauge 63 averages faces 62 and 63, missing those writes. Right-facing nodes write face 193; gauge 193 averages faces 192 and 193 and therefore sees the right-side feedback. For full Water cells, the source conversion is

\[
u(x,y)=\frac{q(x-1,y)+q(x,y)}{2\cdot4096\cdot255}\frac{N_{substeps}}{\Delta t}.
\]

In these prepared adapter fixtures, `N_substeps=1`, the native default selected by the recorded construction options. The separate C++ active-Water corpus explicitly uses two substeps; those configurations must not be conflated. Subsequent row interpolation and surface integration turn the right-side writes into mean sampled flow **0.15686275 cells/s**, while the left-budgeted large witness reports zero. This exactly explains the different resistance components. It also explains why equal total applied flux does not imply equal body forcing. [Gauge source](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/native_extension/workbench_hydromechanics.inc) · [Default substeps](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/native/include/cybersand/wave_flow.hpp)

Two explicitly theoretical interventions separate competing explanations:

| Source-model intervention | Result for large ascending/descending columns | What remains unresolved |
|---|---|---|
| Observe the unchanged field before feedback | Both resistance impulses are −7.1680002 | The two fluid-feedback fields still differ; transaction semantics, physical lag and reciprocal exchange need qualification |
| Evaluate every current candidate in this finite model | Both have 192 changed faces and resistance −6.6973472 | Existing bounded-work contracts are relaxed only in the model; no production budget increase is proposed |

Even the all-candidate counterfactual does not make every representation equivalent. One large proxy produces 128 changed faces, whereas eight columns produce 192, because the source clamps each wake edge to 32 candidate nodes. Equal resistance in this particular field therefore does not prove equal subsequent fluid evolution. The counterfactual narrows the causal explanation; it does not select a successor algorithm or erase the cost of additional work.

The replay is deliberately restricted to the measured axis-aligned, fully submerged rectangular unions, initially stationary Water of mass 255, and zero angular velocity. It is not a general duplicate native solver. Rotated, partially wet, moving and reacting environments remain successor controls.

## Actual accepted-Rapier body-property readback

The structural review requested actual properties rather than only intended setup metadata. A separate four-case, two-step diagnostic records identical mass **3.5**, inertia **210**, local/direct COM **(0,0)**, gravity scale and effective gravity **zero**, linear/angular damping **zero**, `can_sleep=false` and `is_sleeping=false` for all four equivalent covers. Direct inverse mass and inertia agree as well. The 33 apparatus checks pass. [Readback archive](evidence/dynamics-readback-01/archive-manifest.json)

These new records strengthen the common-property control in the earlier long trajectories. They do not retroactively add observations to those original raw files. The same exact accepted Rapier binary is used; the supplementary native source/runtime distinction remains unchanged.

## Reproduction and successor value

Run the ordinary [adapter runner](../../../../tools/rapier_renaissance_002/hydromechanics/run_adapter.py) with `--probe` selecting `hydro_surface_probe.gd` or `hydro_wake_order_probe.gd`, keeping its exact diagnostic native hash. For body properties, also provide the accepted Rapier binary, select `hydro_dynamics_probe.gd` and pass `--probe-arg=--readback-only`. Every run creates a fresh bounded project and retains exact executed source snapshots. [Independent reduction](../../../../tools/rapier_renaissance_002/hydromechanics/analyze_boundary_controls.py)

The next qualification should evaluate volume integration, surface integration, observation and feedback budgets separately, then together under active Water. A buoyancy improvement that leaves resistance or wake ordering uncontrolled is not yet a complete mechanical-quality improvement.
