# ObjectShard P0: Linux native and selected-Rapier evidence (17 December)

**Disposition:** qualification scaffolding only. No product/runtime change, sleep-default change, merge, or claim that sleeping grains transmit weight. The first question is now narrower: can the proposed transfer apply the right incremental load at the right segment without unnecessarily waking a settled support?

## Baseline and exact results

- Main `08645f629162f1afb1097e2129d95464939d403c`, tree `07e88c2e7723a20a2115188e84ea43974657d3f6`. Standalone native owner suite built with Linux GCC 14.2, C++20, `-O2 -g -pthread`: **2,473,898 assertions passed**. Executable SHA-256 `48a92c43c38dd8813738e901afff9d2908bbc4fcf805110460439792ccb4b20c`; stdout SHA-256 `a671797fef6e3d24e6c29c9f414639c442df6c1fb5600cf786a2c796fe0911b9`. This is not a new heavy timing or Windows result.
- Exact Godot `4.7.stable.official.5b4e0cb0f` (`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`) and Rapier2D `0.35.2` (`e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`). Hydrated native Linux library matched committed provenance `80fa4e127edb0819859aade62ad071e30dd79a96c54b611c6faba7238b5cbc29`. Its producing source `de8444ff7328560f359e6aa6509001aa9f72a289` has no Git delta to main in `native`, `godot/native_extension`, `godot/SConstruct`, or the native-debris probes. Engine and both library digests checked. This is headless Linux, not a graphical evaluator.
- Unchanged `test_object_shard_m5_tower_jam_response.gd`: **46/46**. Off reaches its known explicit `contact_chain_destination_unavailable` refusal at 85 (four segments) and 84 (eight). Both opt-in modes finish the tested trajectories; this does not reclassify the historical 928/1423 holds. Full console SHA-256 `5525c860af5ead14a341bb2bd0845c277320caf3c9dbc3f933434ea9c75a1c7f`.

## What the new application fixture established

[Exact headless fixture](https://github.com/techrote/cybersand/blob/63766e327fddbe01f7a3be957994bdceeb1489ab/godot/tests/test_object_shard_incumbent_load.gd), Git blob `247f2ab377cd9cd7a2fda1ea8865495ecebbbc7c`. **11 cases, 1,593 assertions, zero failures**, including repeated settling checks; console SHA-256 `310801da81acedaaa557bdf8d8f7577f7ec705646196919dacccba2b6bf3c993`.

| Actual selected solver control | Result |
| --- | --- |
| Parked support, zero force | Stays asleep at identical pose and velocity |
| Same settled support, incumbent nonzero force | Wakes; floor contact keeps downward velocity near zero |
| Two separate naturally sleeping owners, force sent to one | Selected owner wakes; the other retains sleep, pose and velocity |
| Free 27-unit body with and without a 10-unit force | Matched delta-v 0.00616264 / 0.00616670 / 0.00616765 for 1 / 4 / 8 segments, all within 0.3% of undamped 10/(27×60) |
| Authenticated removal of 192 supporting wall cells | Same owner wakes immediately, no time or displacement consumed by the edit; next actual solver interval falls |

This replaces a hypothesis with an observed causal control: the incumbent duration-scaled impulse is suitable to calibrate units and **to demonstrate waking**. It is not the no-spurious-wake candidate. The Wood-support behavior is independent of sleeping grain attribution and velocity deletion. No fallback engine or hand-fabricated solver state was accepted.

## Native fixed-shelf discriminator

[Executable C++ source](https://github.com/techrote/cybersand/blob/e12c3dd4995841da8fa52c652c047764cdb1c804/tools/objectshard_m5/native_debris/fixed_shelf_smoke.cpp). The fixture runs real native World with a **scripted fixed shelf**, not a dynamic Rapier body. Sleep stays off in all four exact shortcut arms (0=off, 1=prediction, 2=reuse, 3=both), with 1 or 4 requested World workers. It compares every interval's reduced World/claim/owner trace digest before the separately timed runs; no trace construction in measured windows. Timed output includes total and stage p50/p95, 40 warmup and 48 samples per arm; sleep ON is a behavior-changing comparator only. A two-root audit runs **after timing**, with a post-completion sleeper inventory and controlled moving mask; it is not a receipt of which grains skipped gravity, a published impulse, or actual support load. The 256-grain published-source execution proved a balanced 128/128 inventory, then 128 wake and 128 remain asleep. The 4-worker setting is a parity arm; do not claim worker scaling when `workers_observed` stays 1.

### 4,096-grain result: cost sits in native preparation

Three rotated repetitions, 48 measured intervals per arm (values are medians of per-run percentiles). Sleep-off trace digests matched across all eight requested-worker/shortcut combinations. A scripted shelf and sparse native world kept the observed native-World worker count at one; this is not a test of scheduler scaling.

| One requested worker | Whole p50 / p95, ms | Prepare p50, ms |
| --- | ---: | ---: |
| Both shortcuts off | 25.910 / 30.013 | 25.784 |
| Prediction only | 14.807 / 18.418 | 14.715 |
| Reuse only | 24.229 / 26.900 | 24.082 |
| Both on, sleep off | 12.848 / 13.913 | 12.755 |
| Both on, experimental sleep | 1.202 / 1.326 | 0.894 |

With sleep off all compared arms made 3,072 owner proposals in each measured window. With sleep on there were zero in those settled windows, and the audit rooted 2,048 carriers to each shelf. Making mask 100 moving woke those 2,048 only. Timings and owner calls are not interchangeable across the sleep switch. Exact rows digest `4f1e22c5251fa67878bf9f4a7a05bb8952ad5e7ea3adccfed65f5569376f7d15`.

The optimized, sleep-off arm still records 6,193,152 predictions and the same number of reuse visits in 48 intervals, i.e. 129,024 per interval, exactly `64 × (64×63/2)` for this fixture. The feature speeds repeated visits rather than removing them. At four times the population in the earlier one-shelf exploratory 128×128 run, the counted dependency visits tracked `128 × (128×127/2)`. This is direct evidence of height-sensitive repetition on this constructed case, not universal scaling. If a second lane is available, examine a **masked-column exactness** fast path: current bottom-up preordering explicitly falls back when any touched candidate is masked, to preserve owner callback order. A proposed batch scheduler needs an ordered owner-callback and receipt equivalence oracle, plus mixed-height interleaving, contact seams and mid-prepare hold/retry controls. Do not just remove the conservative mask guard.

### 16,384-grain check: same bottleneck, larger tail

One timing repetition at the largest scripted shelf, not a statistically matched cross-host or game/FPS benchmark. The separate eight-arm sleep-off trace check passed. Native preparation remained the bottleneck:

| One requested worker | Whole p50 / p95, ms | Prepare p50, ms |
| --- | ---: | ---: |
| Both shortcuts off | 261.985 / 291.472 | 261.422 |
| Prediction only | 173.598 / 205.580 | 173.046 |
| Reuse only | 243.020 / 288.327 | 242.492 |
| Both on, sleep off | 160.875 / 177.047 | 160.330 |
| Both on, experimental sleep | 5.058 / 5.702 | 3.781 |

All sleep-off arms retained 6,144 sampled owner calls; sleep ON made zero calls in the settled window and therefore cannot stand in for load-sensitive gameplay. A moving root woke exactly 8,192 and left the other 8,192 asleep. The optimized awake arm still traversed 49,938,432 dependencies in the measured 48 intervals (1,040,384 per interval). Exact rows digest `71551ef93a2284f0ba343ebf5903ca2af178e75ca50c958a2c853dae38b09d68`. [Machine-readable evidence](qualification/objectshard-native-dec17-results.json) includes both shelf scales, native receipts, the Tower verdict and all application rows.

## Re-run from this branch

Hydrate the two Linux library paths from their LFS objects and verify the above SHA-256s. Use the pinned Godot executable and an isolated import/cache, not a modified running checkout. Worktree build products can remain outside the repository:

```sh
set -eu
OUT="$(mktemp -d)"
for case in tools/objectshard_m5/native_debris/{world_renaissance_probe,fixed_shelf_smoke}.cpp; do
  # bash brace expansion; run from the repo root
  g++ -std=c++20 -O2 -g -pthread -Inative/include \
    native/src/{world,material_rules,scheduler_geometry,settled_world_discovery,object_shard,object_shard_coordinator}.cpp \
    "$case" -o "$OUT/$(basename "$case" .cpp)"
done
"$OUT/world_renaissance_probe"
"$OUT/fixed_shelf_smoke" 16 1
"$OUT/fixed_shelf_smoke" 64 3
"$OUT/fixed_shelf_smoke" 128 1
"$GODOT_BIN" --headless --audio-driver Dummy --path godot --editor --import
"$GODOT_BIN" --headless --audio-driver Dummy --path godot \
  --script res://tests/test_object_shard_incumbent_load.gd -- --rapier-production-owned
```

Check decisive JSON verdicts, not just text or return codes. Larger square fixtures can be slow in the old shortcut-off arm; use a hard wall-time budget and do not interpret censored output as a completion.

## Units that the production baseline actually uses

The earlier `g=10, m=1` example and the 10-unit application-fixture force are **controls**, not native grain calibration. The selected `original_60_ballistic` law is **60 cells/s² at 60 Hz**: from rest the omitted vertical increment is 64 in its `15*q256 + residual` representation, exactly **1 cell/s** over one interval. The current native↔owner contact boundary explicitly converts that vertical representation by dividing by 64 and applies the opposite velocity delta divided by the **owner** effective mass. That path uses a unit-inertia carrier, not the lab's arbitrary density-proxy values (e.g. 720 for Wood). A first matched load hypothesis is therefore **1 impulse unit per skipped unit carrier per interval**, partitioned across actual segments (for four equal segments, 1/4 each), before any future mass-model change. Use the current stable COM and force line when forming a candidate moment. This arithmetic is not evidence that dormant contacts carry the same forces or work as a live, colliding stack.

## Next Codex implementation cut

1. Add a read-only **omitted-gravity** receipt at the actual skip branch, not from the completed `asleep_now` counter alone. Walk only witnessed sleeping links through the current lane/cohort to terminal bottom mask, with native serial, support-generation and lane-epoch identity. Refuse unresolved, changing, or next-interval-woken chains; do not transfer native material custody.
2. At the owner boundary rebind terminal mask to exact body ID, RID, geometry/COM, movement and upcoming actual segment durations. Aggregate once before scaling/quantizing. Validate all rows before application; no replay after a partial solver/native commit. Initially emit only a shadow receipt and compare totals/origins on the two-shelf and real support-withdrawal cases.
3. Do **not** use incumbent force commands to prove resting-preserving application. Qualify any alternative against zero force, always-wakes control, intentionally awake and genuinely asleep owners, and free-body segment calibration. Preserve zero movement when appropriately constrained, but require actual fall/wake on support loss. Read support-graph reaction and owner sleep separately from native-grain wake. A post-solver kick matching final velocity is not equivalent to an in-window solver response. Keep sleep opt-in.

### Actual omitted-gravity payer cohort, scratch-only

`python3 docs/objectshard-m5/qualification/run_omitted_gravity_shadow.py` creates an ephemeral header overlay only after verifying the exact baseline header SHA-256. One non-mutating test callback records the native piece serial at the production branch that actually skips gravity; no GDExtension, production header, owner callback policy or solver is changed. The small linked native fixture passed: **8 actual serials skipped when settled; only the 4 rooted on untouched shelf 101 skipped after marking shelf 100 moving; sleep-off skipped 0**. Newly sleeping pieces are excluded until they actually reach the next skip; invalid segment count and a second begin on an open interval emitted no duplicate. The scratch reducer credits observed rows through actual sampled chains only. On mirrored fictional COMs it reports impulses [4,4] and moments [-8,+8]; after one mask moves, only the unaffected shelf keeps a shadow contribution. A missing sampled support or stale terminal mask refuses the reduction. An additional real forward-hold control admits an awake grain hitting a third mask: the actual skip rows already exist when the subsequent owner contact refuses. A retry does not recapture them, no completed frontier or time is published during the hold, and one eventual continuation completes one boundary. This is why prepared shadow rows can never directly authorize delivery. Exact final stdout SHA-256 `4b0855f0ed1208f81f9b25c347ff2559826b3c613fed1300e29dbcef8b541e42`. This makes the intended receipt frontier and sign convention executable. It does not use material density, transform a mask into an authenticated Rapier owner, or apply a load.
