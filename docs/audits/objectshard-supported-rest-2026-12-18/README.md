# OBJECTSHARD-SUPPORTED-REST-001 evidence record (2026-12-18)

Dated evidence for the [guide](../../operations/objectshard-supported-rest-001.md).
No merge, workflow dispatch, runtime publication or default change.

## Identity

- Branch `claude/objectshard-supported-rest`, from
  `05e319e83aa6e508b7cc8c99611e0f7fffe1fe1a` (shared wedge).
- Checkpoints:

  | Commit | Contents |
  | --- | --- |
  | `47ce017b2` | M1 |
  | `6e81066bd` | M2 |
  | `586892a5a` | fall and identity |
  | `cd0f37609` | M3 lever push |
  | `400913f97` | rollback |
  | `e25ece7a0` | stacked load and gravity reset |

- Codex's `codex/m5-chain-membership-001` delta was inspected, not merged. It replaces
  planned-claim scans with an index bitset and changes `plan_protected_contact`'s signature,
  so it merges mechanically with the proof capture here.
- WSL2 Ubuntu 24.04, `g++-13` 13.3.0, toolchain drift allowed, one build at a time with two
  jobs. Godot 4.7 Linux `f85bbc6b…`, Rapier2D 0.35.2.
- Final extension `e98b9352bc2d8a58848fbbb027f35c637204e94b002f8bcdbcca6117fec4c83f`, built
  from source, not committed.
- Raw receipts:

  | File | Contents |
  | --- | --- |
  | [m1-cost.json](m1-cost.json) | M1 segment cost split |
  | [m2-rest.json](m2-rest.json) | M2 matrix and kick witnesses |
  | [m2-fall.json](m2-fall.json) | fall arms with solver and native traces |
  | [m2-close.json](m2-close.json) | maps, wide withdrawal, cap fallback |
  | [m2-stack.json](m2-stack.json) | stacked load |
  | [m3-loaded-push.json](m3-loaded-push.json) | loaded versus empty lever |
  | [m4.json](m4.json) | correctness matrix, kicks, serial ABBA timings, regressions |

## Reproduction

```sh
# imported Godot project (Linux); CYBERSAND_REST_OUT=<file>
godot --headless --path godot --script res://tests/probe_object_shard_supported_rest.gd -- \
  '{"segments":8,"jam":2,"mode":0,"rest":1,"steps":300,"track":[],"trace":[2,10],"cert_rows":true}'
godot --headless --path godot --script res://tests/probe_object_shard_rest_tower_fall.gd -- \
  '{"segments":4,"jam":1,"rest":1,"steps":235,"workers":4,"trace":[2],"actions":[{"kind":"tower_floor","owner":2,"after":200}]}'
godot --headless --path godot --script res://tests/probe_object_shard_loaded_push.gd -- --segments=4 --impulse=8 --arm=rest --rest=1
godot --headless --path godot --script res://tests/probe_object_shard_rest_press.gd -- --wake --supported-rest=1
godot --headless --path godot --script res://tests/probe_rapier_sleep_semantics.gd
```

Native: `test_object_shard_coordinator` passes 565,646 checks with 0 failures, including:
- `m5_shared_wedge_resting_partner`;
- `m5_supported_rest_certificates`;
- `m5_supported_rest_identity`;
- `m5_supported_rest_post_validation_rollback`;
- `m5_supported_rest_movable_support_with_delivery`.

`test_object_shard_contact` passes 81,540 checks with 0 failures.

## Results

- **Cost (M1).** Each arrest response costs about 0.9–1.0 ms of session recovery plus about
  0.27 ms of native commit. 98% of eight-segment responses move no rubble.
- **Backend sleep semantics** (`probe_rapier_sleep_semantics.gd`).
  - A slept body stays asleep in a manual space, in any call order.
  - A body whose transform changed since its last step is woken at that step.
  - Arming the body weightless for one step and then sealing velocity-only keeps it asleep,
    and an impulse still wakes it. This is why rest is two-phase.
- **Gravity stored in sleeping bodies (defect found and fixed).**
  - Bounce 8: before the fix, 630 of 642 asleep samples of the sealed body carried up to
    14.6 cells/s with no movement. After a wake, up to 1.0 cells/s leaked out sideways.
  - After the fix: 974 resets removed 15,507.7 impulse, against 974 × 49 × 0.325 = 15,515
    expected (one gravity substep each).
  - No asleep sample carries velocity, post-wake |vx| is at most 0.16, and the run is
    hash-identical to rest off.
- **Fall, Tower floor withdrawal, 4 segments, step 202.**
  - Rest-on and rest-off removal arms are identical at every native-accepted substep for 40
    substeps: first substep vy +0.650, then a 0.339-cell drop before landing.
  - The sham stays sealed and supported.
  - The 8/60 s sustained-fall gate is a **HOLD**. The rubble layer under the body stays in
    place after the whole Wall span below is withdrawn, with open air below row 227.
    Erasing it is refused (`native_edit_protected_gap`), and so is waking it
    (`native_wake_protected_or_already_claimed`).
  - The staged compact cap never sealed in 300 intervals (Rapier terrain rest): unexercised.
- **Refusal after validation.** An isolated second owner stepping past its last resident pose
  gives `NotResident` after validation had decided to wake the sealed owner.
  - The certificate, pose, velocity, sleep, serial, accepted tick and material census are
    unchanged.
  - The same-serial retry publishes exactly the Wake of a never-refused control.
  - Wake, backoff and chatter counters are equal; only the diagnostic `wake_band`
    evaluation count differs.
  - Two earlier fixture attempts produced accepted arrests and are recorded.
- **Recycled identity.** A changed body generation on the same handle drops the certificate
  without a wake.
- **Stacked load.**
  - Plain Bounce 8: body 2 is sealed on movable body 10 for 124 world steps, 946 of 960
    samples directly asleep at zero velocity. Rest on and off are hash-identical, with
    identical body-10 motion.
  - Deliver: 2,595 `refused_load`, and no certificate ever lands on a movable support.
- **Loaded versus empty lever (M3, incumbent baseline).** Same 800-unit push, travel against
  0.672 cells empty:

  | Lever 1 load | Travel (cells) |
  | --- | --- |
  | Awake rubble | 0.247 |
  | Legacy sleep | 0.341 |
  | Rest ledger | 0.312 |

  Rest issued no certificate there.
- **M4 correctness and timing.** See the guide table and [m4.json](m4.json).

## Follow-up (2026-12-18): removable-support attempt and workers

Raw receipts: [followup.json](followup.json).

- **Sustained fall stays HOLD (blocker reproduced without rest).** The bounded attempt sealed
  body 2 on its Tower support and withdrew the full 192-cell Wall span x190..237, rows
  224..227, through the sanctioned path.
  - The rest-off arm is the same, and the result is identical in both: the live rubble claims
    in rows 221..223 under the body stay suspended with open air below row 227, and the body
    ends where it started (drop 0.33 cells, then back to -0.01/-0.03).
  - The gap is therefore not clear in either arm. No guard was weakened.
- **Workers, Bounce 8, rest off/on.**

  | Workers (effective native threads) | Rest | Arrests | p50 / p95 / max (ms) | Total (s) |
  | --- | --- | --- | --- | --- |
  | 1 | off | 1,629 | 20.1 / 21.3 / 24.6 | 5.37 |
  | 1 | on | 328 | 12.7 / 21.0 / 24.7 | 4.12 |
  | 8 | off | 1,629 | 20.5 / 21.6 / 24.8 | 5.44 |
  | 8 | on | 328 | 13.7 / 23.7 / 45.0 | 4.62 |

  - All four runs share the World hash `69986542770011ce`.
  - The single 45 ms maximum (8 workers, rest on) is one run and unconfirmed.

## Adverse results and gaps

- The shared-wedge or Deliver candidate gets no rest benefit (movable supports are refused).
  Its eight-segment cost stays at about 21 ms p50.
- p95 and maximum step times do not improve: arrests cluster before certification.
- Supported rest does not transmit stacked weight in plain Jam; neither does the incumbent.
- The session gravity reset touches backend state directly (bounded, counted, sealed bodies
  only).
- Linux only. World workers were fixed at the scene defaults; 2-worker and 8-worker variation
  was not run.
- There is no Workbench control.
