---
title: Hydromechanical review of RR002 computational findings
status: Current
document-kind: reference
canonical-for: [rr002-hydro-review-computational]
scope: Independent source and retained-evidence review; no production qualification
last-reviewed: 2026-11-30
related-documents: [README.md, source-models.md, native-active-environments.md]
---

# Hydromechanical cross-review of computational research

The computational dossier correctly distinguishes registered bodies, sleeping flags, wrapper active batches, native semantic ticks and completed mechanical steps. Those distinctions are necessary for interpreting hydromechanical stability: a low callback rate is not sufficient evidence of a low feedback rate per simulated second, and a sleeping body is not sufficient evidence of cheap application-side coupling.

## Reviewed records

The review inspected the computational worktree at local checkpoint `b3878e5e0`, accepted-main transaction/bridge sources at `2e8d81dd9510657e537e52a6e9e493e9576bf89c`, and three retained raw archives. Independent reductions and input SHA-256 identities are in [cross-review-computational.json](evidence/cross-review-computational.json); the [review script](../../../../tools/rapier_renaissance_002/hydromechanics/review_computational.py) reproduces them.

* The 36 readback runs produce six scenario/count groups whose retained final transforms, velocities, sleeping counts and body/shape counts agree across the two readback methods. Direct-state retrieval did not improve the measured readback phase. The archive omits per-body final angular velocity, so the dossier correctly avoids complete-state equivalence claims.
* The 18 sleeping-admission runs distinguish initial forced sleep from after-first-step or natural sleep. The latter yield an empty wrapper active batch while all-body reads persist. Shared wrapper flags are not independent confirmation of underlying island activity.
* The 12 corrected constraint runs have actual installed pins, including a real static anchor. Measured maximum anchor errors repeat across process repetitions. The no-joint control's zero constraint error is vacuous, not superior quality.

## Clock semantics and support

Accepted `main.gd` requires the completed Workbench sample to match the pending sample before the ordinary transaction proceeds. It applies one response, advances actuators at the fixed delta, performs one manual Rapier step and publishes the next body sample. `workbench_physics_bridge.gd` records the current sample serial and owning step; its age calculation compares with that serial, not a wall-clock timestamp. [Main source](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/main.gd) · [Bridge source](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/workbench_physics_bridge.gd)

Consequently, ordinary wall-clock slowdown can preserve one support observation per mechanical step. A continuous-time model that merely reduces force-update frequency while maintaining the original mechanical clock would describe a different experiment. Actual sample ages, corrections and refusals must still be recorded; pause/manual-step, independent-clock and generic asynchronous paths have different fences. The computational dossier makes those distinctions rather than attributing every response delay to an upstream solver.

Native Water evolution itself is tick-based. The supplementary hydromechanical adapter converts retained Wave flux into a velocity proxy using body `dt` and native substep count. An intentionally decoupled clock must define what physical interval that proxy represents. The current ordinary 1:1 transaction is not evidence that all future multirate arrangements are valid.

## Sleeping and fluid support are coupled policies

Accepted Workbench `_apply` explicitly sets `BODY_STATE_SLEEPING=false` whenever it applies a nonzero correction, impulse or torque. A stationary floating body can require a nonzero upward support impulse every semantic step. Therefore sleeping performance from an unforced dry-body fixture cannot directly predict the cost of a floating fleet. This is a source-level consequence, not a measured fleet-capacity result.

A successor sleeping policy would need a force-equilibrium/observation contract: when may unchanged support be retained, what Water or geometry changes wake the body, and how are native contact observations kept fresh? The native retained-mask experiment already shows why equal visible cells do not prove identical later continuation. Treating either sleeping or mask retention as a purely backend-local optimisation would skip these ownership and physical-state questions.

## Energy protocol review

The proposed computational energy observer uses authoritative COM velocities, angular velocities, actual mass/inertia and `U=-m*g dot COM`. That sign is correct with downward-positive screen y. An 8 by 8 square has moment `m*128/12`; the chain's horizontal-to-vertical potential-drop scale is geometric rather than an invented acceptance threshold. Equal physical duration across timestep variants is essential, and separate observer timing makes its instrumentation overhead visible.

Fixed ideal pin reactions do no continuous work, so drift in this unactuated, zero-damping chain is a useful numerical diagnostic. A falling unconstrained control should be compared against continuous freefall using the actual integration convention rather than assuming a particular Euler scheme. The same total-energy criterion cannot be transferred to a body exchanging momentum and work with moving Water without accounting for that exchange.

The initial review identified a sleeping ambiguity: the earlier apparatus permitted chain bodies to sleep, so zero explicit damping alone did not exclude an energy change caused by sleeping. The follow-up below resolves that ambiguity by disabling sleep and retaining a per-step assertion. The original anchor-error records remain separately scoped.

## Independent review of the completed energy follow-up

The [independent energy reduction](evidence/independent-energy-review.json) reads 36 principal and 24 inner-PGS records directly, without importing the computational analysis. It checks all warm-up and measured steps, seven-second physical duration, zero reported sleeping, actual mass/inertia/COM/gravity, the recorded `E=K+U` sum and independent final energy reconstructed from serialized body states. Source identities are bound in that record. The [review apparatus](../../../../tools/rapier_renaissance_002/hydromechanics/review_energy.py) retains the calculation.

| Same seven-second physical experiment | Peak anchor error, cells | Rigid K+U decrease / horizontal-to-vertical potential drop |
|---|---:|---:|
| 32-link chain, 60 Hz, outer iterations 4, inner PGS 1 | 0.976588 | 29.3079% |
| 32-link chain, 30 Hz, outer iterations 8 | 0.681316 | 34.6884% |
| 32-link chain, 60 Hz, outer iterations 4, inner PGS 4 | 0.332049 | 29.6373% |

This independently supports the key quality distinction: a smaller anchor gap does not imply smaller mechanical-energy drift. Increasing the inner PGS count improves this anchor metric while leaving the seven-second energy decrease close to its original value. Changing outer frequency/iterations alters both integration and constraint behaviour. These are observations of rigid kinetic plus gravitational energy; they are not a proof of total-energy conservation for an arbitrary compliant joint model or an owner-approved loss threshold.

The no-joint controls strengthen the interpretation. At 60 Hz with outer count 4, the first recorded freefall energy is −27.0400009; the semi-implicit reference `−M g² Δt²/(2n)` with `M=32`, `g=156`, `n=4` is −27.04. The corresponding 60/8 and 120/4 first-step values are −13.5200043 and −6.7600002, matching their different outer step durations. At the common seven-second endpoint, 60/8 and 120/4 have exactly equal recorded body states in all three repetitions. The 60/4 freefall endpoint is also unchanged by inner PGS 1→4. This is consistent with different roles for outer integration and inner constraint iteration; the mathematical reference is not a universal model of the solver.

Independent double-precision recomputation from serialized states differs slightly from the source observer's Godot `Vector2` squared-length/dot arithmetic. The review explicitly permits a conservative float-roundoff bound relative to the large kinetic and potential terms; it does not demand bitwise equality between those arithmetic conventions. This small arithmetic distinction is not large enough to explain the chain's reported quality tradeoff.

For hydromechanics, equal freefall endpoints do not imply equivalent coupling cadence. The fluid/body adapter and actuator can receive forces once per outer semantic transaction even when the backend takes more internal integration work. A boat, wave-driven joint or paddle therefore needs a separate force-sampling and native-clock control before transferring these frequency/iteration conclusions.

## Implications for resource allocation

The synthetic persistent-pool result is an overhead control, not an active Water speed prediction. The hydro lane's actual Wave workload has substantial column and flux computation, barriers and state-dependent work admission. A policy that improves tiny dispatches may have little effect while those phases dominate. Conversely, redundant dry-boundary invalidation can trigger significant native work even with zero material movement. Whole-application allocation should combine these workloads with real semantic completion and force-quality metrics.

No new production setting or backend decision follows from this review. It supports the computational dossier's causal distinctions and identifies the fluid-specific sleeping and clock contracts that a successor must preserve.
