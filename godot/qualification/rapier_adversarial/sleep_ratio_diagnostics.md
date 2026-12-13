# Maintained sleeping-ratio workload

This additive fixture addresses the retained `shape_population` limitation:
its nominal sleep-ratio rows all become fully asleep after warmup. Those
original fixtures, receipts and thresholds remain unchanged.

`sleep_ratio_0`, `sleep_ratio_50`, `sleep_ratio_90` and `sleep_ratio_100`
declare nominal sleeping fractions of zero, one-half, nine-tenths and one.
The exact registered sleeper count is
`floor((bodies * numerator + 5) / 10)`. Ten-body validation realizes every
fraction exactly. Other populations record the resulting integer count and
actual fraction explicitly; every measured step must match that count exactly.

## Fixed phases and physical checks

| Zero-based ticks | Stimulus and required behavior |
| --- | --- |
| 0–29 | All bodies move awake at `(12, 0)` pixels/second. |
| 30–89 | Selected sleepers receive velocity zero followed by `sleep:true`; the remaining bodies continue moving. Every step checks the exact sleeping count, each body's sleeping flag, velocity and displacement. Sleeping poses remain fixed. |
| 90 onward | Every body receives velocity `(-18, 6)`. Every body must be awake and follow both velocity components and the prescribed displacement. |

The minimum and default are 120 steps. The maintained-ratio measurement window
is explicitly ticks 30–89: 60 steps. Shared receipt latency statistics after
warmup also include the later wake phase, so an analysis of ratio-specific
latency must select the declared window from the complete sample stream.
Position tolerance is 0.002 pixels and velocity tolerance 0.001 pixels/second;
all constants were registered before execution.

Bodies have mass two, one four-by-four collider, zero gravity and disabled
collisions. Awake bodies remain in motion instead of naturally settling. Owned
mode uses the candidate's public `velocity` and `sleep` commands after body
construction. Direct mode applies the corresponding server stimuli, including
the velocity command's explicit wake. Neither route changes production code.

Owned publications reuse the frozen command specimen's independent full-row
validator: schema, identity, shape, unique logical IDs, pose, velocity, mass,
bounds and sleeping state. The supplied physical states come from the actual
ratio bodies. Correctly publishing a missed operation cannot replace the
fixture's separate expected-motion checks.

## Hostile control

`sleep_ratio_50_omitted_wake_control` preserves the full maintained half-sleeping
window and omits only the tick-90 wake batch. It must fail exactly
`sleep_ratio_wake_count`, `sleep_ratio_wake_awake`,
`sleep_ratio_wake_velocity` and `sleep_ratio_wake_motion`. It fabricates no
admission and makes no compensating state write. Any additional failure
invalidates the control.

This is an isolated sleeping population and wake-delivery workload. It does not
qualify natural settling, sleeping contacts, mutable mass/shape publication, or
the separately preserved initial-sleep initialization failure.

## Actual-engine qualification

The frozen fixture completed ten runs before 04:12 UTC: all five cases on both
direct and owned adapters, ten bodies and 120 semantic steps per run, using
pinned Godot 4.7 and candidate `2266f547aa4e299e34c94ff17c723428b4b3c691`.
Its owner, bridge and coupling script bytes match the independently inspected
hosted target `98e8bd06eca11b4ef47d6bad99cc9492c37f1d15`.

All eight positive executions passed. Both omitted-wake executions were
`CONTROL_DETECTED` with exactly the four registered wake failures. Every one of
the 60 maintained-window samples had precisely 0, 5, 9 or 10 sleeping bodies as
registered. Each case supplied 300 warmup, 600 measurement and 300 wake body
observations. Direct and owned physical projection traces matched for every
case; the positive and control traces matched throughout the first 90 turns.

Raw evidence is retained under `maintained-ratio-direct-v1` and
`maintained-ratio-owned-v1`. The separate
`maintained-ratio-window-analysis.json` binds its hashes to those receipts and
selects completed steps 31–90 exactly. It reports only those 60 rows' component
latencies and step-service rate, keeping the ordinary mixed-window quantiles
separate. These short ten-body runs qualify delivered treatments; they do not
establish production throughput or a causal performance ranking.
