---
title: RR002 mechanical quality and owner evaluation framework
status: Current
document-kind: reference
scope: Research measures, analytical controls and owner procedures; no new production quality thresholds or physical acceptance
canonical-for: [rr002-mechanical-quality]
last-reviewed: 2026-11-30
related-documents: [README.md, methodology.md, backend-requirements.md, application-protocol.md, structural/README.md, hydromechanics/README.md, computational/README.md]
---

# Mechanical quality and owner evaluation

Mechanical quality is an observable part of the application contract. A body can remain finite, a joint can exist and every requested step can complete while the result still feels weightless, sticky, unstable or difficult to predict. This framework pairs exact transaction checks with physical measurements and repeatable owner tasks. A numerical pass alone does not establish physical acceptance.

The accepted application retains native material authority, main-thread mechanical ownership and separately consumed presentation. Those boundaries determine which measurements can diagnose a problem. The [source model](../../architecture/rigid-body-and-cellular-coupling.md), [application protocol](application-protocol.md) and [computational dossier](computational/README.md) identify the observation points. The [requirements](backend-requirements.md) separate mandatory contracts from quality expectations.

## Three kinds of judgement

**Exact contract checks** concern identity and completed work: a stale generation must not spend current authority, a refused edit must not become a partially accepted body, and an acknowledged manual Step must have its specified native/mechanical effect. Source or the authored fixture supplies the oracle.

**Physical comparison** concerns a stated model: free motion without force/damping, buoyancy for a known submerged area under an Archimedean model, or a conservative assembly's energy budget. Specify force law, units, integrator, boundaries and external inputs first.

**Owner evaluation** concerns usefulness and feel: apparent weight, piloting, manipulation, collapse and predictability. Compare identified variants under the same task with motion and timing traces. No numerical threshold below silently replaces that judgement.

## Measurement definitions

Use authoritative centre-of-mass pose and velocity where the quantity requires them. A scene-node origin, collider offset and interpolated display pose can differ. Declared Godot inertia zero requests automatic computation; it is not measured physical inertia zero. The current [Workbench bridge](../../../godot/scripts/workbench_physics_bridge.gd) reads effective state and validates sampled mass, inertia and COM before applying feedback.

| Measure | Definition and useful output | Interpretation guard |
| --- | --- | --- |
| Resting jitter | RMS position about a constant/trend over an identified rest window; also peak-to-peak excursion | Report raw drift and detrended jitter. Detrending must not hide sliding. |
| Position drift | End-to-start displacement and fitted velocity | Separate gravity, rolling, currents, controls and moving support. |
| Angular jitter/drift | Unwrapped-angle RMS, range and slope | Crossing ±π is not a physical spin. |
| Settling duration | Earliest time a specified motion envelope persists for a specified dwell | Publish envelope and dwell. Eight observed steps do not prove settling. |
| Penetration | Signed contact separation or controlled distance against a known boundary | Bounding-box overlap is not penetration for irregular bodies. Native occupancy is a separate quantity. |
| Missed contact/tunnelling | Barrier crossing without intended interaction, retaining swept path and endpoint poses | Specify shape, speed, timestep and CCD. Endpoint overlap can miss the event. |
| Constraint error | Separation of actual world anchors; angular-limit error where applicable | Verify the joint and its local anchors were installed. An invalid RID tests apparatus admission. |
| Energy | Kinetic/potential energy and separately accounted actuator/contact/coupling work | Damping, pressure, edits and assists make many scenes open systems. |
| Momentum | Linear/angular totals over an explicitly accounted set | Track removed material and retired fragments. Surviving bodies alone can manufacture a loss. |
| Buoyancy equilibrium | Mean immersion/COM, oscillation and remaining trend | Small final-window RMS does not prove the equilibrium itself is correct. |
| Damping | Decay envelope or logarithmic decrement after a controlled release | Driven, clipped, contact-limited motion need not be a linear oscillator. |
| Force consistency | Wrench difference at the same pose, velocity, material state, dt and physical union | Independently control cover, raster phase, surface reconstruction and quadrature. |
| Mutation disturbance | COM/velocity jump, installation cost, later contact/energy trajectory and settling | Include deferred work. Restoring sleep can conceal unsupported geometry. |
| Feedback age | Body-sample ordinal difference and wall sample/completion-to-use time | Ordinal age zero can coexist with wall latency. |
| Input latency | Timestamped input edge to authoritative response, then separately displayed response | Callback rate is neither input latency nor display scanout. |
| Sleeping | Reported sleep, actual motion, wrapper active membership and transfer work | These are distinct; computational controls found an admission-specific discrepancy. |

Retain event tick, body/session/generation, geometry revision, contact/mutation context, actual fixed delta and impulses. A smooth plot without identities can accidentally join different owners.

## Conservation and topology changes

For a 2D body, kinetic energy is `K = ½ m |v_COM|² + ½ I ω²`. With screen y increasing downward and gravity `g > 0`, a compatible potential is `U = −m g y_COM`. Do not combine pixel velocities with an unconverted metre-based inertia.

For several bodies, linear momentum is `Σ m v_COM`; angular momentum about a fixed point `O` is `Σ [I ω + (x_COM − O) × m v_COM]`. A moving reference point requires different accounting.

A rigidly moving parent's split has a useful kinematic reference: each child receives `v_parent + ω × (x_child − x_parent)` at its COM and the parent's angular velocity. That preserves the retained material's velocity field before an intended fracture impulse. Conservation of the complete system also depends on removed material, fragment admission, cohesion, contact correction and external forces. The structural apparatus separates cell-level reference closure from executed coupled application behaviour.

An edit may legitimately remove support, change mass distribution or apply a cut. Record the predicted consequence and unexplained residual rather than asserting universal energy conservation. Retain origin and COM moments and use the parallel-axis theorem when converting them.

## Hydromechanical controls

A continuous incompressible flat-reservoir reference in 2D has `F_B = ρ g A_submerged` per unit depth; its torque follows the displaced-area centroid relative to COM. A uniform body with `ρ_body < ρ` has ideal equilibrium area fraction `ρ_body/ρ` when no other vertical force acts. This reference applies to a selected model, not automatically to cellular Water.

Begin with full-submergence symmetry, then vary density, COM, orientation and waterline phase individually. Compare equivalent covers with equal mass and inertia. Walls, cavities, adjacent bodies and moving boundaries need separate controls.

The [hydromechanics dossier](hydromechanics/README.md) separates accepted-main contact coupling from supplementary Pixelboats buoyancy. Native occupancy, collider union and derived force sampling need separate observations. A known-flat-reservoir area oracle can isolate a cause without supplying a general production free-surface model. An unchanged-mask shortcut also needs continuation checks after later edits; idle timing and total Water conservation are insufficient.

For drag, retain relative velocity and actual impulse/torque at each sample. Passivity uses the work of the applied wrench under a specified discrete convention. Pointwise opposing force does not automatically prove stability with delay, large dt or a changing COM.

## Physical motion and presentation

Ordinary Workbench waits for native completion before its corresponding manual mechanical step. Slow wall throughput can retain the intended fixed dt and fresh ordinal sample. The [execution map](computational/README.md) explains why asynchronous modes differ.

Assess authoritative motion before presentation. Observe the pre-interpolation body transform, retained material/frame identity and displayed pose when available. Stable state with a jumping display points away from a solver-only explanation. Asymmetry in a zero-step prescribed-pose force fixture points before the solver. A joint that was never installed supplies no evidence about solver iterations.

Headless tests leave display scanout, GPU completion and owner interaction unobserved. Process callback CPU and upload preparation can still be measured with explicit scope.

## Owner procedures

Use the [portable owner instructions](../../../tools/rapier_renaissance_002/owner/README.md). Each run creates an isolated project/profile and records identity. Accepted-main fixtures do not silently include unmerged Pixelboats or ObjectShard.

Keep fixed dt, camera, body material and controls equal. Repeat simple actions. Where useful, label alternatives A/B without revealing the expected winner, alternate order and retain the baseline. Record whether video capture was enabled because it changes load.

| Task | Repeatable procedure | Pair with |
| --- | --- | --- |
| Weight and resting contact | Rest a barrel, pause/Step, then repeat a short manipulation through displayed controls | COM/velocity, sleep, support geometry, Step receipts |
| Articulated movement | Runner start, stop, reversal and terrain contact using current on-screen bindings | Actual bodies/joints, anchor error, input delay, settling |
| Terrain editing | Pause, erase support, inspect geometry, Play/Step, save and reload | Revisions, no hidden paused steps, motion, owner epoch |
| Water interaction | Entry, partial immersion, release from tilt and departure at unchanged settings | Force-model identity, wet area, COM, oscillation, age |
| Mixed activity | Repeat manipulation while Water/reactive materials are active, then in the inert fixture | Completed work, native activity, latency and motion |
| Pixelboats | On a separately identified build, accelerate, coast, brake, turn, ground and release from tilt | Thrust, drag, immersion, pitch and control timing |
| Structural collapse | On a separately identified ObjectShard build, cut, remove support and exhaust/recover fragment capacity | Union, moments, admission, contacts and fragment motion |
| Long interaction | Continue editing/replacing owners after warm-up; periodically Pause/Step | Memory/thread trends, stale authority, exact steps and responsiveness |

Supplementary tasks require their own source/runtime identity; the accepted-main ZIP does not establish their inclusion.

Record concrete events: “the hull keeps turning after release,” “the resting object moves upward when its corner is erased,” or “controls remain predictable but the simulation slows.” A single unanchored “feels better” score is insufficient.

An evaluation sheet should retain task, fixture, source/runtime, settings, input sequence, expectation, observation, repeatability, trace/video interval and owner disposition: acceptable, undesirable, intentional stylisation or undecided. Preserve owner comments verbatim alongside interpretation. Missing owner evaluation remains missing.

## Failure taxonomy

| Symptom | Plausible layers | Discriminating observation |
| --- | --- | --- |
| Resting jitter/drift | Manifold, friction, seams, waking, cellular impulses | Matched no-coupling control; sleep and wrench traces |
| Energy jump after cut | COM/inertia transfer, replacement, correction, support loss | Cell-moment reference and immediate/later energy ledger |
| Ghost/missed contact | Stale terrain, collider lifetime, masks, discrete sweep | Installed revision and query result around the same edit |
| Wrong floating height | Mass convention, displaced area, sampling/reconstruction | Fixed-pose native response with area oracle and equal covers |
| Symmetric-water roll | Gauge sampling, COM offset, impulse transfer | Mirror fixture and zero-step torque control |
| Oscillatory coupling | Stiffness, dt, delay, clipping, interpolation | Equal-duration dt/cadence arms and state/display separation |
| Excess damping | Defaults, friction, age attenuation, drag, assists | Free-motion/no-contact controls and applied-work ledger |
| Fresh sample but high latency | Scheduling, polling, publication, presentation | Wall sample-to-use and input-to-state clocks |
| Expensive mutation | Shape bookkeeping, filter scans, deferred work, native recalc | Stage timers, subsequent steps and equivalent geometry |
| Fast idle changes later cells | Wake eligibility, pressure continuation, phase history | Common suffix after idle prefixes; full state/continuation comparison |
| Memory/thread increase | Retained pools, caches, asynchronous teardown, leak | Repeated equal epochs, bounded quiescence, post-warm-up trend |
| Slow large pile | More contacts, less sleep, instability, readback | Actual sleep/active/contact counts and matched activation |

These are diagnostic routes; some remain hypotheses. Confirmed measurements and limits belong in the linked evidence dossiers. A symptom label is not a diagnosis.

## Tuning as an authored experiment

A future mechanical workbench should expose a coherent set of parameters with units and scope: effective mass/inertia/COM, gravity, contact material, damping, constraints/motors, fluid coefficients, sampling cadence and activation. Current sources are distributed across project settings, actor definitions, Workbench options, coupling code and backend defaults. The [requirements](backend-requirements.md) call for explicit manifests, not an immediate production redesign.

Presets should distinguish authorable data, runtime defaults, diagnostic overrides and presentation settings. Retain starting state and input sequence while stating whether actual continuation/replay is supported. Keep sensitivity measurements and paired tasks with the preset. Stability achieved by removing intended responsiveness, or responsiveness obtained by changing material authority, is not an unqualified improvement.
