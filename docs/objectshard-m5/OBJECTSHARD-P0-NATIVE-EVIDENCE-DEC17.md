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
"$GODOT_BIN" --headless --audio-driver Dummy --path godot --editor --import
"$GODOT_BIN" --headless --audio-driver Dummy --path godot \
  --script res://tests/test_object_shard_incumbent_load.gd -- --rapier-production-owned
```

Check decisive JSON verdicts, not just text or return codes. Larger square fixtures can be slow in the old shortcut-off arm; use a hard wall-time budget and do not interpret censored output as a completion.

## Next Codex implementation cut

1. Add a read-only **omitted-gravity** receipt at the actual skip branch, not from the completed `asleep_now` counter alone. Walk only witnessed sleeping links through the current lane/cohort to terminal bottom mask, with native serial, support-generation and lane-epoch identity. Refuse unresolved, changing, or next-interval-woken chains; do not transfer native material custody.
2. At the owner boundary rebind terminal mask to exact body ID, RID, geometry/COM, movement and upcoming actual segment durations. Aggregate once before scaling/quantizing. Validate all rows before application; no replay after a partial solver/native commit. Initially emit only a shadow receipt and compare totals/origins on the two-shelf and real support-withdrawal cases.
3. Do **not** use incumbent force commands to prove resting-preserving application. Qualify any alternative against zero force, always-wakes control, intentionally awake and genuinely asleep owners, and free-body segment calibration. Preserve zero movement when appropriately constrained, but require actual fall/wake on support loss. Read support-graph reaction and owner sleep separately from native-grain wake. A post-solver kick matching final velocity is not equivalent to an in-window solver response. Keep sleep opt-in.

### Actual omitted-gravity payer cohort, scratch-only

`python3 docs/objectshard-m5/qualification/run_omitted_gravity_shadow.py` creates an ephemeral header overlay only after verifying the exact baseline header SHA-256. One non-mutating test callback records the native piece serial at the production branch that actually skips gravity; no GDExtension, production header, owner callback policy or solver is changed. The small linked native fixture passed: **8 actual serials skipped when settled; only the 4 rooted on untouched shelf 101 skipped after marking shelf 100 moving; sleep-off skipped 0**. Newly sleeping pieces are excluded until they actually reach the next skip; invalid segment count and a second begin on an open interval emitted no duplicate. This makes the intended receipt frontier executable. It does not yet carry mass, transform a mask into an authenticated Rapier owner, or apply a load.
