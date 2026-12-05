# Command pressure and publication qualification

`command_diagnostics.gd` exercises the selected synthesis owner's existing
command and observation boundary. It does not implement that boundary or
change production scheduling. Every specimen uses real, separated, two-unit
mass bodies with 4-by-4 box colliders, no gravity, and disabled collisions.
Physics-server state is the independent witness.

## Fixed workload and ordering

The registered required command capacity is **4,096**. Required batch sizes are
always **1, 10, 32, 64, 128, 256, 512, 1,000 and 4,096**. A candidate cannot
reduce the tested workload by advertising a smaller `MAX_COMMANDS`. A capacity
below 4,096 fails `command_capacity_declared`; the fixed batch list remains in
the workload. A declared capacity above 32,768 exceeds the apparatus's bounded
overflow-probe limit and is also rejected as an apparatus limitation.

The candidate's declared capacity determines the size of its separate
capacity-plus-one refusal probe. A full queue must refuse a second batch with
`queue_full`, without consuming sequence authority or changing the next
registered batch's result.

Adjacent velocity and impulse commands target the same logical body:
`body_index = floor(command_index / 2) % body_count`. This remains true with an
even body population. Each velocity assignment is followed by an impulse of
two units, adding one unit/second to that body's velocity. The fixture computes
the ordered expected result before submission. Grouping all velocities before
all impulses can therefore change the final velocity and be rejected.

Admission itself must leave the physical projection unchanged. The fixture
then mutates every submitted input dictionary before stepping; the owner must
have admitted independent values. After the actual step, each body's velocity
must match the ordered result within **0.001 pixels/second**, and its new
position must match the one-step trajectory within **0.02 pixels**. Consumption
count and applied sequence must also match.

Default duration is 120 steps; the minimum is 90. The minimum traverses the
entire fixed nine-size sequence ten times. Per-size submission count, aggregate
duration and maximum duration are recorded, and whole fixture/step/observer
costs remain in the shared receipt. These are qualified command workloads, not
full-game throughput measurements.

## Publication agreement

A detached observation with fresh counters can still contain stale physical
data. Every post-step publication must therefore satisfy all of these checks:

- Schema version 1, integer generation/step/applied sequence, `retired:false`,
  integer stride 10, packed 64-bit integer body IDs, packed 64-bit floating-point
  states, and a finite floating-point fixed delta.
- Current generation, completed laboratory step, applied command sequence and
  fixed delta within **1e-9 seconds** of the laboratory delta.
- Exactly one row per requested body, exactly ten values per row, and unique
  logical IDs covering the admitted population. Publication row order is not
  prescribed; rows are matched by logical ID.
- Every physical value finite and within **0.0001** of independent server state
  or the declared collider bounds.

| Offsets | Independently checked values |
| --- | --- |
| 0–1 | Position x/y |
| 2 | Angle |
| 3–4 | Linear velocity x/y |
| 5 | Angular velocity |
| 6 | Current mass |
| 7–8 | Declared width/height, both 4 |
| 9 | Current sleeping state encoded as 0 or 1 |

The initial observation is held across later publications and must remain
unchanged. A separately returned observation is modified by the consumer; the
next observation must remain equal to the untouched current publication.
Neither check substitutes for physical-value agreement.

## Paired hostile controls

| Case | Required result |
| --- | --- |
| `owned_command_bursts` | All capacity, admission, delivery, ordered motion and publication checks pass. |
| `owned_command_partial_refusal_control` | After one refused oversized batch, deliberately change one real body's velocity by 17 units/second. `command_refusal_atomicity` must fail. Restore the value only after that dedicated witness so later delivery checks remain independent. |
| `owned_command_omitted_batch_control` | Acknowledge the first batch without delivering it. `command_burst_consumption`, `command_burst_velocity` and `command_burst_motion` must fail. Counters and acknowledgements cannot satisfy the physical witness. |

An unrelated failure makes a hostile control invalid, not successfully detected.
The original `initial-32` and `verified-1` source snapshots and receipts remain
unchanged; the corrected workload uses separate evidence.

## Validation and scope

A correction check used the pinned Godot 4.7 runtime and synthesis source
`2266f547aa4e299e34c94ff17c723428b4b3c691`, two bodies and 90 actual steps per
case. The positive case passed. Both hostile controls failed exactly their
registered codes, with complete receipts and no parser or evidence-reader
errors. Every batch size occurred ten times, including ten 4,096-command
batches. Each case performed 90 publication-schema/shape/identity checks and
180 per-body identity and physical-value checks. Raw records and exact source
identities are under the separate `command-corrected-even2` evidence run.

This burst specimen varies commands, positions, velocities and sequence values.
Its mass, collider dimensions and awake state remain fixed, although those
publication fields are checked against the live bodies. It does not establish
publication correctness after arbitrary mass, shape or sleep transitions.
The prototype currently caches mass and body-size arrays during bridge
initialization; this specimen does not exercise their invalidation. The
[lifecycle diagnostics](lifecycle_diagnostics.md) separately preserve the
observed initial-sleep/material-parameter failure and distinguish observer
retention from memory growth sensitive to SceneTree cleanup opportunities.

Body and collider counts in the shared laboratory describe registered fixture
resources. The selected bridge can allocate internal static bodies outside that
registry, so balanced fixture counts alone do not prove that every backend RID
has been reclaimed. The candidate remains subject to the broader corpus and
Research/Draft-HOLD disposition.
