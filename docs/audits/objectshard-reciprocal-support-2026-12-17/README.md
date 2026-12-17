# OBJECTSHARD-RECIPROCAL-SUPPORT-001 evidence record (2026-12-17)

Dated evidence for the [guide](../../operations/objectshard-reciprocal-support-001.md).
No merge, workflow dispatch, runtime publication or default change.

## Identity

- Base `887209e23763eaebf07825c9fc4a95027246d81e` (`codex/m5-rubble-press-001`); branch
  `claude/objectshard-reciprocal-support`.
- Prior evidence used: `941c43a6504a9b7398ffa75686e236af6055af94`, which provided the short
  Tower wedge classification. Neither of its switches is carried forward.
- WSL2 Ubuntu 24.04, `g++-13` 13.3.0, toolchain drift allowed (not a release build), one build
  at a time with two jobs. Godot 4.7 Linux `f85bbc6b…`, Rapier2D 0.35.2 Linux `e2be5d38…`,
  headless, one World worker for the Tower probe and four for the Rubble Press.
- Linux extensions, both built from source; neither is committed. Committed runtimes are
  unchanged.
  - base `ae467e83727b13c4ff006faf1fd4d23bf08f81146a81d931f66e68f3380a0702`;
  - branch `5b799bf3fe50d75f0d24ddc5e709cfddc54b9ddac99c373ef5a15bb6053065d4`.

## Reproduction

```sh
# imported Godot project (Linux); CYBERSAND_SUPPORT_OUT=<file> for the JSON witness
godot --headless --path godot --script res://tests/probe_object_shard_support_reaction.gd -- \
  '{"segments":4,"jam":2,"mode":2,"steps":300}'
godot --headless --path godot --script res://tests/probe_object_shard_support_press.gd -- --wake --support-mode=2
```

- `jam`: 0 Off, 1 Arrest, 2 Bounce.
- `mode`: 0 off, 1 shadow, 2 deliver.
- Route: the held-frame route. Fragmentation Tower; cut body 2 and release it compact; cut
  body 6 and release it as moving native rubble.
- The probe records each step's reactions, the held-interval records, the motion diagnostic,
  step cost, arrests and the World hash. It also runs on a base runtime without the sidecar.
- The press probe extends the unchanged `test_object_shard_m5_rubble_press.gd` and only sets
  the mode before the first release.

All runs: [runs.json](runs.json).

## Native controls

| Suite | Result |
| --- | --- |
| `test_object_shard_coordinator` (includes the new `m5_support_reaction_sidecar`) | 564,619 checks, 0 failures |
| `test_object_shard_contact` | 81,540 checks, 0 failures |

`m5_support_reaction_sidecar` covers:

- off;
- a Wall support (`immovable`, unchanged response);
- shadow (unchanged response, recorded impulse);
- a centred deliver: normal momentum conserved to 1e-4, binary32 velocities, support pose
  unchanged, no spin;
- an off-centre support (`support_dw` = −12 rad/s: it tilts);
- Bounce (larger `J`, energy not increased);
- a counter-moving support (larger `J`);
- a separating support (no reaction, incumbent arrest unchanged);
- a persistent arrest (owner rests, support receives).

Measured: one-sided arrest 324, centred `J` 202.5, support Δv 22.5 cells/s, Bounce `J`
273.4, counter-moving `J` 303.75, resting `J` 195.3. Energy fell from 16,200 to 10,125. Both
masses are 9.

## Short Tower wedge, 300 steps

Base equals branch sidecar off equals branch shadow, hash for hash, in all nine cases:

| Jam / segs | Tick | Arrests | Hash | Step p50 µs (base / off) |
| --- | ---: | ---: | --- | --- |
| Off 2 | 83 held | 0 | `ade6679006bc5951` | 5676 / 5618 |
| Off 4 | 85 held | 0 | `338f92fb5da9b474` | 8014 / 8167 |
| Off 8 | 84 held | 0 | `76b3bed79b4477ce` | 13389 / 13441 |
| Arrest 2 | 301 | 5 | `43817f9d56d90a65` | 6374 / 6441 |
| Arrest 4 | 301 | 466 | `93a80219190482de` | 12557 / 12285 |
| Arrest 8 | 301 | 72 | `cfb927571be3af30` | 14938 / 14973 |
| Bounce 2 | 301 | 3 | `6bd6212bcb49a66d` | 7332 / 7442 |
| Bounce 4 | 301 | 811 | `ed6f24e9e2158a3a` | 13004 / 12766 |
| Bounce 8 | 301 | 1629 | `69986542770011ce` | 23202 / 23146 |

Shadow outcomes:

| Run | Outcomes |
| --- | --- |
| Arrest 2 | shadow 2, support_arrested 2, no_support 1 |
| Arrest 4 | immovable 464, shadow 2 |
| Arrest 8 | separating 52, shadow 18, support_arrested 2 |
| Bounce 2 | shadow 1, support_arrested 1, no_support 1 |
| Bounce 4 | shadow 811 |
| Bounce 8 | shadow 1617, support_arrested 12 |

The movable supports are compact slot 0, full body 2 and full body 10, all with off-centre
contacts. At the first wedge (tick 85, 4 segments), the compact arrives at 129 cells/s
against body 2 (approach 24.5), and the computed body 2 Δv is (−24.4, +51.2) cells/s with
13.8 rad/s.

Deliver mode, final branch build:

| Jam / segs | Tick | Arrests | Delivered / reverted | Step p50 / p95 µs | Hash |
| --- | ---: | ---: | --- | --- | --- |
| Off 2/4/8 | 83/85/84 held | 0 | 0 / 0 | as off | identical to base |
| Arrest 2 | 301 | 5 | 0 / 2 | 6355 / 9013 | identical to base |
| Arrest 4 | 301 | 656 | 646 / 0 | 12281 / 15129 | `eaca7d4cf0ad36c4` |
| Arrest 8 | 301 | 3269 | 28 / 6 | 22627 / 25191 | `298ca4c8802a0e48` |
| Bounce 2 | 301 | 3 | 0 / 1 | 7201 / 9785 | identical to base |
| Bounce 4 | 301 | 27 | 6 / 0 | 9665 / 14184 | `8692dcb2513c21c0` |
| Bounce 8 | 301 | 3273 | 10 / 2 | 25890 / 45134 | `417de8e1940825ee` |

All bodies are at rest at step 300 in every run. Step costs come from runs executed two or
three at a time, so treat differences under about 10% as noise.

## Rubble Press

`--wake`, `--wake --bounce` (modes 0/1/2) and `--compact` (mode 2) all print `PRESS PASS`.
Stage hashes are identical across modes (`1bdd604dad72493d`, `1639248355eaa186`,
`c213142a77742d02`). The only two arrests are `immovable`.

## Godot regressions with the branch runtime (defaults)

- `test_object_shard_held_frame`: `M5_HELD_FRAME 85`.
- `test_object_shard_m5_loaded_support`, `test_object_shard_grazing_continuity`
  (`c062ceabb2b463af`) and `test_object_shard_compact_capacity`: all pass.
- `test_object_shard_lever_holds` reports `pivot_rubble: arm released as rubble` on both the
  base and the branch. Its records differ only in timings, so this is not a regression.

## Iterations recorded, including failures

1. **Uncapped `J`, no previous-arrest guard.**
   - Bounce held at 85, 121 and 123 (2, 4 and 8 segments) with
     `contact_chain_destination_unavailable`.
   - Cause: a support moving into the owner made the two-body `J` exceed the owner's own
     arrest. The owner's energy guard then refused, and so did the cohort.
   - Fixed by capping `J` at the one-sided arrest impulse.
2. **Unpaired exchanges.**
   - When both owners were each other's support in one cohort, each softened its stop, but
     neither support could receive its reaction.
   - Fixed by restoring the exact incumbent arrest (`reverted`). This also brought the
     2-segment runs back to the base hash.
3. **Final.**
   - No refusal anywhere.
   - At 8 segments the remaining effect is the mutual arrest pair (`support_arrested`
     3,200+). That pair is the next hold.

## Gaps

- The probe sums only arrest-path impulses. Impulses already delivered through ordinary
  Rapier contacts or sleeping weight are not decomposed per support; `owner_contacts` gives
  only their count.
- Linux only. Windows and Web, and 2-worker or 8-worker World settings, were not run.
- There is no Workbench control.
- Step costs come from a shared machine.
