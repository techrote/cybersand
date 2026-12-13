---
status: Historical evidence
---

# Bounded rotary actuation and native command ordering

Date: 2026-12-03. Disposition: **research donor / HOLD for full consumer admission**.
These are actual Linux engine specimens on frozen production core
`feeb9b9c8a170a2f83434c1f677ba8980280b8ed`; they do not qualify an entire vehicle,
ObjectShard, a new native material transaction, or a production actuator API.
The complete commands, source identities, original terminal reports, diagnostics
and retained unsuccessful attempts are in
[the execution register](actuator-native-ordering-witnesses.json).

## Selected component and measured control

The optional [value planner](../../../../godot/qualification/consumer_contracts/rotary_actuator_plan.gd)
accepts a host-authenticated completed mechanical configuration and frontier,
then emits existing generation-fenced central torque impulses. It owns neither
the solver nor a native World and introduces no second stepping authority.
The supported model is a free pair of rotating bodies, or one body reacting
against an explicitly static endpoint. A captured assembly containing joints is
refused; the fixture verifies that refusal against an actual pin assembly.

For one interval, the planner bounds angular impulse by effort times duration
and bounds the conservative instantaneous work estimate
`abs(J * relative_angular_velocity) + 0.5 * inverse_inertia_sum * J * J`
by power times duration. Those are impulse-time bounds before backend caps or
constraint resolution. They do not establish complete-step energy or momentum
conservation. Static endpoints explicitly supply an external reaction.
Zero effort, zero power and free mode issue no wake-producing command.

The latest fixture at `beabf0281884a4ca41a5347917fb0961d22f0431`
completed **17,030 checks with zero failures**, 1,200 actual controlled steps,
natural exit and zero captured engine diagnostics. It compares actual angular
response with the independent inertia oracle, checks effort and instantaneous
work bounds, preserves zero linear impulse, and exercises stale-frontier,
once-only command and retirement controls.

| Completed step | Requested phase | Actual relative angular velocity | Actual relative angle |
| --- | --- | ---: | ---: |
| 240 | Velocity target +1 | 0.99999538064003 | -2.6007344166 |
| 480 | Velocity target -1 | -0.99995693564415 | 1.1833330393 |
| 720 | Brake | -0.0000108717786 | 0.6320716441 |
| 1,200 | Position target 0.5 | 0.0000028436913 | 0.499999493360519 |

The independently retained existing joint fixtures also passed on this frozen
core: semantic reconstruction **2,356 assertions** and structural transactions
**93 checks**. Their result supports the existing passive constraint and whole
assembly reconstruction contract. It does not qualify this planner as a jointed
servo, force-limited winch, cable, or suspension controller.

## Target speed and selected backend angular cap

`speed_limit` is a controller target/cutoff parameter, not a guaranteed maximum
post-step speed. A high-gain request with inertias 10 and 20, duration 1/60,
velocity target 1, target speed limit 1, damping gain 100,000, torque rating
100,000 and power rating 1,000,000 admits angular impulse
471.404520791032 under the instantaneous effort/work bounds. It produces actual
relative angular velocity **70.6941165924072**, well above target 1.

The first expanded fixture retained **10,302 checks with one failure** because
its unchanged `2e-5` tolerance compared this extreme post-step outcome with the
uncapped value 70.7106781186548. An independent 40-row direct-server differential
localized the discrepancy. It varied raw versus owned delivery, zero versus
authored centre of mass, cold versus warm state, and five impulse magnitudes.
Immediately after the impulse, the inertia-10 body has angular velocity
-47.140453338623, matching impulse divided by inertia. After the solver it has
-47.1238899230957. The inertia-20 body's 23.5702266693115 is unchanged.

The selected [Rapier 0.35.1 worker implementation](https://github.com/dimforge/rapier/blob/v0.35.1/src/dynamics/solver/staged_island_solver/worker.rs)
(blob `df54ff1dfa1447335aef4d2c8f0753a3bb751c3b`) applies
`MAX_ROTATION = FRAC_PI_4` per full step to ordinary bodies. At 60 Hz that is
47.1238898038469 radians/s. The corrected independent oracle predicts relative
angular velocity 70.6941158433985, passing the original tolerance without any
runtime, setting, dependency or tolerance change. The corrected fixture first
passed 10,309 checks and the later position-control expansion passed 17,030.

The extreme pair ends with total angular momentum 0.165634155273438 rather than
its initial zero because the solver caps only the faster body. Thus reciprocal
impulse delivery is established before integration; reciprocal final momentum
is not a general guarantee above the selected cap. This finding is distinct
from the historical transverse CCD and exploratory translational clamp cases.
High-speed rotors and actuator composition with constraints remain outside the
qualified component scope.

## Actual native material ordering

The [native ordering fixture](../../../../godot/qualification/consumer_contracts/test_native_command_ordering.gd)
passed **28 checks**, naturally, with no captured engine diagnostics at
`22a8bdaf8` on frozen core `feeb9b9c8a170a2f83434c1f677ba8980280b8ed`.
It uses an actual prepared native World with Water material 3, quantity 64 and
`state_b` 7, a production-owned body of mass 2, inertia 27 and authored local
centre of mass `(1.25, -0.75)`, and a queued application-point impulse.

| Actual phase | Native / mechanical evidence |
| --- | --- |
| Queue point impulse `(0.4, 0.2)` at `(4, -2)` | Command remains pending; capture refuses the incomplete frontier. |
| Pack and prepare native effects | Native sees pre-command velocity zero; no mechanical step or native tick has completed. |
| Apply the real native packet | Delivered impulse `(0, -0.19)` and torque `-0.3325` produce velocity `(0, -0.095)` and angular velocity `-0.01231481414`. The queued command is still undispatched and the prior completed observation remains authoritative. |
| Advance the production owner | Native effect plus once-only queued command produce measured velocity `(0.200000003, 0.00500000268)` and angular velocity `0.02657407150`, matching the independent sum at completed mechanical step 1. |
| Reapply the consumed native packet | No additional physical effect; native material fingerprint is unchanged by mechanical delivery. |
| Complete a later actual native tick | Native tick advances 0 to 1 with exact Water quantity 64 preserved. |

This establishes the existing native-before-queued-command order. It does not
provide the tank scout's pre-native actuator delivery contract, native cargo
custody, or ObjectShard motion acknowledgements. No host echo is counted as a
native material acknowledgement.

The initial fixture at `1bf39a639` passed an untyped `[false]` through a dynamic
call where an `Array[bool]` was required. The natural attempt timed out after
180 seconds without a terminal receipt; its original Python wrapper failed to
persist captured standard output. A separate same-source `--quit-after 10`
diagnostic retained the exact typed-array error. That forced exit is diagnostic
evidence only, not successful qualification. An explicitly typed array corrected
both calls; no material preparation had been reached in the failed attempt.

## Admission boundary and review

Specialist B independently reviewed the scalar actuation law and confirmed its
reciprocal impulse and conservative instantaneous work bound in the stated free
model. The review required the explicit target-speed distinction and the
backend-cap limitation above. Current supported outcomes are value command
planning, free-pair/static-reaction measured control, existing passive assembly
reconstruction, and observed native effect ordering.

The optional component remains independently selectable and **HOLD** for broad
consumer admission. Dynamic coherent-body custody, actual segmented native
acknowledgements, constrained actuator response, cargo ownership, hard speed
limits and complete downstream vehicle qualification are not established.
The next qualification stage must replay the complete bounded registry on the
new production freeze and on Windows. It must retain all unsuccessful attempts
and distinguish an apparatus pass from acceptance of the missing capabilities.
