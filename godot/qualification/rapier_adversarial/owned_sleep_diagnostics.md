# Public sleep and wake delivery

This additive pair exercises the pinned owner's declared `sleep` and `velocity`
commands. It starts with awake bodies and an explicit 30-step moving warmup.
The separate initial-sleep replacement fixture and its retained failure remain
unchanged. A successful result here cannot erase that initialization failure.

The specimen creates separated, two-unit-mass bodies with 4-by-4 colliders,
zero gravity and disabled collisions. After construction, every physical
stimulus enters `submit_commands`. The fixture does not call the direct
laboratory velocity, impulse or sleeping setters.

## Registered phases

| Zero-based ticks | Submitted command at phase start | Required physical witness |
| --- | --- | --- |
| 0–29 | `velocity`, linear `(12, 0)`, angular `0` | Every body stays awake and follows the prescribed velocity and one-step displacement. |
| 30–59 | `sleep`, `sleeping:true` | Every body is actually asleep and remains at its tick-30 starting position. |
| 60 onward | `velocity`, linear `(-18, 6)`, angular `0` | Every body wakes and follows both prescribed velocity components and one-step displacement. |

The default and minimum duration are both 90 steps. Longer runs extend only the
last phase. Position error is bounded by **0.002 pixels**, velocity error by
**0.001 pixels/second**. Sleep requires the server's actual sleeping flag and a
stationary pose; no assumption is made that the backend erases its stored
velocity when a body sleeps. All constants were fixed before execution.

Admission must acknowledge the entire population and leave both physical state
and the current publication unchanged until the owned step. Each step checks
the consumed-command count and applied sequence. Complete phase observations
and exactly three intended phase-start batches are required.

## Publication and hostile control

Every step validates schema, generation, step, applied sequence, fixed delta,
stride, population and unique logical IDs. Each ten-value publication row must
agree with independently read physics-server state within **0.0001**, including
mass, position, angle, linear/angular velocity, and sleeping state. Declared
width and height remain four. A separate sleeping-field oracle checks the
required phase, so a publication that faithfully repeats the wrong physical
state cannot satisfy the requested sleep/wake behavior.

`owned_sleep_omitted_wake_control` omits only the tick-60 wake submission. It
does not fabricate an admission and does not repair the body through a direct
write. All ordinary wake expectations remain in force. Its exact required
failure codes are:

- `sleep_command_consumed`
- `sleep_wake_awake`
- `sleep_wake_velocity`
- `sleep_wake_motion`
- `sleep_publication_phase`

Any additional failure invalidates the control. The positive is
`owned_sleep_commands`. The [candidate boundary map](candidate_boundary_coverage.json)
records only completed receipts and their exact source identities; it is the
source for measured outcomes of this pair.

## Scope

This pair measures public `sleep:true` delivery and wake through a subsequent
public velocity command. It does not measure `sleep:false`, natural settling,
sleeping under contact load, a concurrent command producer, nonzero angular
commands, or mutation of mass and collider dimensions. Initial awake warmup is
part of this distinct workload; it is not a proposed production workaround.

## Recorded qualification

The first physical pair used four bodies and 90 steps per case against candidate
`2266f547aa4e299e34c94ff17c723428b4b3c691` and pinned Godot
`4.7.stable.official.5b4e0cb0f`. The positive passed. The control failed exactly
the five registered codes above and was classified `CONTROL_DETECTED`.

Each case supplied 120 body observations per phase and 360 independent
publication-row comparisons. The positive admitted all three batches; the
control admitted only warmup and sleep. Its 120 wake observations failed awake,
velocity, displacement and required publication phase, while all 360
publication-versus-server comparisons passed. The publication correctly
described the still-sleeping bodies; that agreement could not hide the missing
physical wake.

The evidence run is `lifecycle-followup/public-sleep-v1`. An initial reader
snapshot was relocated into a flat directory and could not resolve its
root-relative oracle file. Those original evaluations are retained with
`oracle_contract_unregistered`. The same raw receipts, reader, policy and
oracle bytes were re-evaluated in the correct package layout with no evidence
errors; no physics rerun occurred. The map identifies the corrected evaluation
files and both sets of hashes explicitly.
