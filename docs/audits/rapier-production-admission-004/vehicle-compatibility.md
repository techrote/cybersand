# Vehicle mechanical compatibility

**3 December 2026 — representative command delivery PASS on Linux; complete
vehicle migrations HOLD.** Scout #869's previously unexecuted three-family
GDScript witness now runs against `ec375537` with matching native/Rapier runtime
inputs and pinned Godot 4.7. The [receipt](consumer-witnesses.json) retains exact
measured values and the original 0.003 acceptance tolerance. No threshold changed.

| Representative input | Independently expected result | Actual selected backend result |
| --- | --- | --- |
| Boat-like central force and independent pitch torque, body 101 | velocity `(0.66666669, -0.08333334)`; angular velocity `0.226666667` | same linear values; angular `0.226666689` |
| Tank-like application-point impulse, body 101 | velocity `(1.5, -4)`; angular `-0.965321350` | same linear values; angular `-0.965321362` |
| Opposite tank support impulse, body 202 | velocity `(-0.75, 2)`; angular `0.106112671` | same linear values; angular `0.106112674` |
| Flyer-like distributed point forces and residual control torque | velocity `(-0.008333335, -0.033333339)`; angular `-0.076839447` | same linear values; angular `-0.076839454` |

The 55 checks also require no motion at queue admission, one actual step, exact
completed publication identity, detached actual velocities, no command replay on
the empty second step, stale generation/revision refusal, whole-batch unsupported
mass refusal, pending-batch refusal and complete repeated retirement. The
independent 94-assertion JavaScript model also passes. That model is not engine
evidence, and the three real-engine cases use synthetic intents rather than donor
vehicle controllers or native material transactions.

## Remaining family boundaries

**PixelBoats:** existing force/torque/point-force semantics are suitable for the
wrench boundary. Flooding and ballast require actual mass, COM and inertia
transitions, while Pump/Unweight remains a weight change where designed. Anchors,
tethers, cargo, native Water receipts and reconstruction need their complete
consumer witnesses. This test does not simplify or qualify hydrodynamics.

**PixelTanks:** the exact world-axis body-origin convention and reciprocal point
impulse are demonstrated. Qualified raycast suspension and virtual traction must
remain selected. The real donor can apply drive/equipment effects before native
occupancy/cargo observation, which is a different frontier from a queued next-step
command. A migration needs an explicit owner boundary or proved value preview;
these synthetic impulses do not close that ordering requirement. Native excavation,
cargo, support motion queries, groove joints and finite actuators remain outside
the selected helper.

**PixelFlyers:** distributed application-point inputs preserve their separate
moments, with only residual control torque added. Native structural damage,
geometry/mass revision, fragment cohort admission, inherited child motion, cargo
release and continuous weather time remain separate. A net wrench test does not
permit replacing the actual distributed aerodynamic sampling law.

The existing real-donor downstream runner retains a useful future re-execution
route for ObjectShard, PixelTanks and PixelFlyers. Its selected methods omit the
native aircraft population and full material/payload APIs. Preserve its exact
donor assertions, the 18,000-step hover and the stated scope; do not classify the
three full vehicle programmes from those mechanical-only rows.
