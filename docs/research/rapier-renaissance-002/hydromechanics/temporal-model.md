---
title: Coupling sample age, support scaling and a declared delayed-heave model
status: Current
document-kind: reference
canonical-for: [rr002-hydromechanical-temporal-model]
scope: Executed reduced mathematical model and prospective isolated dynamics; no ordinary Workbench instability claim
last-reviewed: 2026-11-30
related-documents: [source-models.md, dynamics-and-quality.md, cross-review-computational.md, quality-and-owner-procedures.md]
---

# Sample age is a physical parameter only when state advances

A callback can wait in wall time while both the native and mechanical transaction remain fenced. That is different from advancing the body using a response computed from an earlier mechanical state. Ordinary accepted Workbench uses a sample/completion fence; the principal's retained settled application record has age-zero responses. This analysis does not reinterpret slower wall-clock throughput as a one-step physical force delay. [Scheduling cross-review](cross-review-computational.md) · [Accepted response record](accepted-water-resting-load.md)

The supplementary donor bridge permits a bounded age and multiplies the entire accepted linear and angular impulse by `1/(1+0.25*age)`. At age one this is 0.8. The mathematical consequences of a sustained scale and a sustained state delay are distinct, and neither is inferred to occur continuously in ordinary Workbench. [Exact bridge source](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/scripts/workbench_physics_bridge.gd)

## Sustained impulse scaling changes equilibrium

For the isolated 24×12, mass 3.5 floating rectangle with effective density 0.02, unsaturated vertical balance is `alpha*rho*A = m` when all fluid impulses are multiplied by a fixed gain `alpha` while gravity is unchanged. At gain 1 the required wet area is 175; at gain 0.8 it is 218.75. That is a deeper equilibrium, even if the sampled force contains no temporal delay.

| Declared force model | Gain 1 equilibrium COM y | Gain 0.8 equilibrium COM y | Waterline |
|---|---:|---:|---:|
| Source midpoint quadrature | 97.1458333 | 99.0572917 | 96 |
| Exact sharp-plane integration | 97.2916667 | 99.1145833 | 96 |

These are executed theoretical balances, not new native trajectories. A varying sequence of ages need not behave like one constant average gain because both field sampling and body motion are nonlinear. The native hydromechanical observation in a receipt also remains distinct from the bridge's scaled applied impulse; instrumentation must retain both if an age-dependent scale participates.

## A deliberately specified linear map

The [portable model](../../../../tools/rapier_renaissance_002/hydromechanics/temporal_coupling_model.py) considers a small vertical displacement `x` from each force model's own equilibrium. It specifies a kick/drift integration map with a force-sample delay `d` of zero or one mechanical step:

\[
v_{n+1}=v_n-\frac{h}{m}(k x_{n-d}+c v_{n-d}),\qquad
x_{n+1}=x_n+h v_{n+1}.
\]

This map is not asserted identical to every Rapier solver/substep setting. Source-derived local area slopes are 48 for the tested single-rectangle midpoint field and 24 for the sharp-plane oracle. At gain 1 these give stiffness 149.76 and 74.88, respectively. These local slopes also explain the measured heave-period distinction in the [earlier actual dynamic controls](dynamics-and-quality.md).

Actual partial-immersion resistance is directional and nonlinear. The wet bottom supplies a linear downward-motion resistance coefficient `4*rho*width = 1.92`; the dry top does not supply the same upward-motion term, while side skin terms are quadratic. The main reduced model explicitly substitutes a symmetric cycle-average coefficient 0.96. A second declared symmetric coefficient 1.92 provides a sensitivity control. Neither is called an exact linearization of the complete native motion. [Resistance source](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/native/include/cybersand/hydromechanics.hpp)

Writing `a=kh²/m` and `b=ch/m`, the current-sample characteristic polynomial is

\[
\lambda^2-(2-a-b)\lambda+(1-b)=0.
\]

With one old force sample it is

\[
\lambda^3-2\lambda^2+(1+a+b)\lambda-b=0.
\]

For the small positive parameters used here, the delayed map's complex pair crosses the unit circle at `a=b-b²`, or `h=c/(k+c²/m)`. The apparatus independently computes roots, checks their polynomial residuals and checks this boundary for every delayed case. It also executes a ten-second perturbation trajectory for each declared map.

## Observed results of the reduced model

Twenty model cases and fifty checks pass. The values below use gain 1 and the declared symmetric cycle-average damping 0.96. A spectral radius below 1 denotes decay of this linear discrete map; above 1 denotes growing modes of this map.

| Force field | Mechanical cadence | Current-sample spectral radius | One-step-old sample spectral radius |
|---|---:|---:|---:|
| Midpoint local stiffness | 60 Hz | 0.9977117 | 1.0036942 |
| Midpoint local stiffness | 120 Hz | 0.9988565 | 1.0003470 |
| Sharp-plane local stiffness | 60 Hz | 0.9977117 | 1.0007023 |
| Sharp-plane local stiffness | 120 Hz | 0.9988565 | 0.9996007 |

The delayed critical intervals are about 6.399 ms for midpoint stiffness and 12.776 ms for sharp-plane stiffness under this damping assumption. With the larger symmetric coefficient 1.92, the sharp-plane 60 Hz delayed case instead decays (radius 0.9984117), while the midpoint 60 Hz delayed case still grows (radius 1.0014382). This sensitivity is the point of the control: stability depends jointly on sampled force stiffness, resistance, delay and the actual integrator. It cannot be diagnosed from a generic “asynchronous” label or from damping alone.

The fixed gain 0.8 cases retain the changed equilibria and scale both stiffness and damping. In this narrow family the smaller gain does not remove the delayed midpoint model's growing mode at 60 or 120 Hz. It is not a proof that the bridge's age policy is ineffective in general; the bridge may refuse a sample, the application may fence state advance, and actual force histories are neither fixed-gain nor this symmetric linear model. [Complete results and identities](evidence/temporal-model-01/temporal-summary.json) · [Checks](evidence/temporal-model-01/temporal-checks.json)

## Next discriminating physical experiment

A useful isolated follow-up retains the actual accepted Rapier and source-matched donor native adapter, a frozen Current reservoir, one contact-free body, no sleeping or generic damping, explicit gravity and complete force decomposition. Compare immediate fluid response with a deliberately queued one-step-old response at 60 and 120 Hz, preserving the same physical dt and initial perturbation. An exact flat-plane buoyancy arm can separate field stiffness from native resistance. Record applied sample IDs and verify actual backend mass/inertia/COM and impulse-to-velocity response.

The [prepared eight-case probe](../../../../tools/rapier_renaissance_002/hydromechanics/hydro_temporal_probe.gd) records this protocol before execution: native and sharp-plane 60 Hz immediate/delayed arms, native gain 0.8 immediate/delayed arms, and native/sharp-plane 120 Hz delayed arms. Each runs ten simulated seconds with an initial displacement 0.01 cell about its own declared equilibrium, larger than the mathematical model's 0.001 to reduce float-position quantisation. The full nonlinear native resistance is retained. A horizontal-oracle arm refuses an appreciable rotation rather than silently applying its simplified formula to a tilted body. Results, failures and any modifications will be recorded separately.

That experiment would test the declared force-history intervention. It would still not establish that ordinary Workbench experiences it. The application-level successor remains a matched sample-age trace under accepted fences and explicit alternative clock modes, followed by owner-visible handling evaluation.

## Reproduction

```sh
python3 tools/rapier_renaissance_002/hydromechanics/temporal_coupling_model.py \
  --output /absolute/path/to/new-temporal-model
```

The standard-library calculation retains source digests, map coefficients, roots and every perturbation state. It makes no hardware-throughput claim and proposes no production scheduling change.
