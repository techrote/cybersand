# Mixed-load integration witness

**Research / Draft-HOLD.** This additive fixture closes the motion-oracle gap
identified in the population sweep. It leaves the original `pathological.gd`
cases, thresholds and recorded outcomes unchanged. It makes no production
architecture decision.

The requested dynamic population includes one isolated, awake freefall witness.
The other bodies form a gravity-loaded contacting pile. Their collider counts
cycle through 1, 4, 16 and 32; each compound tiles the same 8-by-8 footprint.
Three static boundaries contain the pile. The witness has a separate collision
layer and a distant trajectory in the same `World2D`.

| Registered case | Expected behavior |
| --- | --- |
| `mixed_load_live_witness` | All 180 requested turns integrate; analytic witness checks pass under the contacting compound load. |
| `mixed_load_skipped_after_warmup_control` | Exactly 30 integrations occur, followed by 150 completed turns with stale physical state. Both independent analytic failure codes must appear. |
| `mixed_load_single_collider_reference` | Same geometry, bodies and witness with one collider per load body; a separate attribution reference. |
| `mixed_load_single_collider_skipped_after_warmup_control` | The one-collider reference stops after 30 integrations under the same strict physical and contact requirements. |

The default duration is 180 turns, minimum duration 120, and minimum requested
population five. The first 30 integrations establish that the loaded population
actually produces reported contacts, including a separate nonzero-contact
requirement exactly at the cutoff. Checks recur every 15 completed turns and
at the final turn. The witness must remain present, dynamic, awake and isolated;
the actual loaded-body shape counts and roster must remain correct.

The fixed physical references are registered before execution:

```text
elapsed = completed_requested_turns * dt
expected_position = origin + initial_velocity * elapsed + (0, 0.5 * 156 * elapsed^2)
expected_velocity = initial_velocity + (0, 156 * elapsed)
position_error <= 156 * elapsed * dt + 0.01
velocity_error <= 0.02
```

The position band accommodates integration ordering by less than a full step,
using the same analytic convention as the original freefall witness. Expected
motion uses requested completed turns intentionally: using the control's 30
actual integrations would conceal the simulated shortfall. The shared runner
separately records the actual semantic integration sequence and total. Completed
turns, callback counts and cached contact points cannot replace that total.

The hostile control declares `fault="skip_step_after_warmup"` and
`fault_after_step=30`. Its strict signature contains exactly
`mixed_load_witness_position` and `mixed_load_witness_velocity`. Missing contact
coverage, geometry changes, sleeping, missing observations or unrelated failures
invalidate the control. No allowed-extra signature is registered.

Run through the normal laboratory runner after module registration:

```bash
python3 tools/ci/run_rapier_adversarial.py \
  --godot /absolute/path/to/pinned/Godot \
  --target-root /absolute/path/to/candidate-checkout \
  --adapter direct --bodies 16 \
  --cases mixed_load_live_witness,mixed_load_skipped_after_warmup_control \
  --output /absolute/path/to/new-results/mixed-load
```

Use `--adapter owned` with the candidate architecture to test its stepping path.
The [operations guide](../../../docs/operations/rapier-adversarial-lab.md) defines
the pinned runtime, receipt custody and performance policy. A detected control
retains its physical FAIL and has disposition `CONTROL_DETECTED`.

This specimen detects a world that stops advancing under mixed load. It does not
prove scheduling fairness for every independent island, nor does it make reported
contact counts equivalent to solver contacts. The earlier symbolic audit remains
separate fixture-unit evidence; it is never substituted for these engine runs.

## First matched engine result

The first 16-body Linux direct pair used pinned Godot
`4.7.stable.official.5b4e0cb0f` and the registered Rapier runtime. It created 19
bodies including boundaries and 184 shapes. All source files used by the run
remained unchanged during execution. The project was run in the existing checkout
to avoid another full project copy; this sample is not an isolated performance
comparison or a candidate-owned-session qualification.

| Measurement | Live witness | Stop-after-warmup control |
| --- | ---: | ---: |
| Completed turns | 180 | 180 |
| Actual invoked integrations | 180 | 30 |
| Reported pile points at the cutoff | 702 | 702 |
| Physical checks | PASS | Both required analytic codes fail; no unrelated failure |
| Maximum witness position error | 0.9721094 | 682.9965820 |
| Maximum witness velocity error | 0.0029907 | 389.9999084 |
| Overall shared-reader disposition | FAIL from performance envelope | CONTROL_DETECTED |

The first 30 state digests match across the pair. The control's state digest then
remains frozen for every remaining turn, and its cached reported contacts stay
positive. Both analytic checks fail first at turn 45 and at every subsequent
checkpoint. Thus neither finite state, early correct motion nor continued
positive contact observations can substitute for later integration.

The positive's physical checks pass the unchanged registered bands. Its measured
step p95 is **46.740 ms**, p99 **51.694 ms**, maximum **108.010 ms**, and instrumented
semantic throughput **62.638 integrations/s**. The fixed performance policy
classifies this cloud sample as **FAIL**. That failure is preserved; neither the
load nor any threshold was reduced to produce a green result.

Raw requests, receipts, complete sample streams, events, logs, source copies and
evaluations are retained under
`evidence/machinery-followup/mixed-load-direct16-v1` in the research evidence root.
`pair-validation.json` checks the exact semantic-flag sequences, matching initial
digests, frozen control state and retained positive contacts. All seven paired
evidence checks pass.

| Identity | SHA256 |
| --- | --- |
| Fixture source | `42f354caad49034b4884ba566fead741162b25042afb29ea22c953672f071249` |
| Run `identity.json` | `5b7cec75548d9bb7f5c1db11845dc97ac192a7b6709e71d0470884f164d0ec9a` |
| Live raw receipt | `a7dc828536da4117c825d843f24fc1039710d9152f2ecd94cf1802e9c1dad8af` |
| Control raw receipt | `d6eef30910323a4ec635ba756d44b75ae31e33a0c22f0e8ee4cf79ab705102aa` |

An earlier parser attempt needed an explicit Boolean type for a local variable.
Its source and tool-output failure record remain in `mixed-load-parser-v1`;
that attempt executed no physical case. Windows, bridge and owned results must
be recorded separately before being claimed for this additive specimen.

## Separate collider-count reference

The one-collider reference changes only the decomposition of each loaded body:
one 8-by-8 rectangle replaces the exact tiling of that same footprint. Initial
positions, body masses, gravity, friction, restitution, awake state, boundaries,
witness, checkpoint schedule, duration and physical bounds remain identical.
At 16 requested bodies this changes 184 total shapes to 19 while keeping all 19
bodies, including the three boundaries. Automatic mass properties and solver
contact manifolds are allowed to respond to the changed decomposition; their
equivalence is not presumed.

This reference has its own positive and stop-after-warmup control IDs. It does
not replace the original compound-load stress gate or its recorded performance
failure. To run the reference pair, select:

```text
--cases mixed_load_single_collider_reference,mixed_load_single_collider_skipped_after_warmup_control --bodies 16
```

Physical checks and exact cutoff-time contact requirements are unchanged.
Performance comparisons must retain both source/runtime identities, actual
contact counts and raw timings; a serial cloud sample alone does not establish
an isolated causal speedup.

### First matched reference result

The first 16-body Linux direct reference pair produces **PASS** and clean
**CONTROL_DETECTED**. It retains the exact 180-versus-30 integration sequences,
matching first-30 state digests, positive cutoff contacts and frozen control
state. The witness position and velocity at every checkpoint are exactly equal
to the corresponding compound-case observations, for both the positive and the
control. All ten checks in its `pair-validation.json` pass.

| Positive-case observation | Original compound stress | Separate single-collider reference |
| --- | ---: | ---: |
| Total bodies including boundaries | 19 | 19 |
| Total shapes | 184 | 19 |
| Reported pile points at turn 30 | 702 | 164 |
| Physical checks | PASS | PASS |
| Step p50 | 1.390 ms | 0.284 ms |
| Step p95 | 46.740 ms | 2.713 ms |
| Step p99 | 51.694 ms | 6.009 ms |
| Maximum step | 108.010 ms | 7.881 ms |
| Instrumented semantic integrations/s | 62.638 | 1103.529 |
| Fixed performance envelope | FAIL | PASS |

These observations support collider decomposition and its contact manifolds as
a workload factor worth measuring independently. They do not isolate host
scheduling noise or establish a general speedup ratio. The compound case remains
the unchanged stress gate, and its original performance FAIL remains retained.

Reference evidence is in
`evidence/machinery-followup/mixed-load-single-collider-direct16-v1`. Its saved
catalog confirms the two original compound-case registrations are unchanged.
The `_tiles`, `before_step`, `after_step` and `finish` functions also compare
exactly with the first compound run's retained source. Only case selection and
the loaded bodies' collider decomposition were added.

| Reference identity | SHA256 |
| --- | --- |
| Additive fixture source | `e54ef8a8cc9528fa7a0be1faab966597c247be19a197a244c2e6ba5516b77084` |
| Run `identity.json` | `117d7c9e2151e502717e2ab8a27e2d3fd0ba1e658c370986a6de8e57cdbe799f` |
| Live reference raw receipt | `6103a258a2ab8800c6f9bc79dd9c19a386a3962e7871352f12b2bf68392e51ae` |
| Reference control raw receipt | `32fff39a1e251ff645d072c213eb03800fba63dbafefe7d0b5a2f80c2f65bab1` |
