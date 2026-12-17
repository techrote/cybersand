# OBJECTSHARD-M5-SLEEP-LOAD-TRANSMISSION-001 evidence record (2026-12-17)

Dated evidence for the [Sleeping weight guide](../../operations/objectshard-sleep-load-001.md).
This record grants no merge, Ready status, runtime publication or default change.

## Identity

- Base: admitted main `08645f629162f1afb1097e2129d95464939d403c`; branch
  `claude/cybersand-sleeping-load-1284b0`. First implementation checkpoint
  `b0d444e71ebdb1bf25462f32e6b1bcfe3d82f9da`; this record belongs to the commit that adds it.
- Research intake: Dot's `research/objectshard-p0-preflight-dec17` at
  `ffdcc42f72d10aafd5189b65d0ba63eabfe21296` (read, not merged). Reused: the
  actual-skip receipt frontier, unit calibration (1 impulse unit per skipped
  carrier per interval), the distinction between wake, support and dispatch,
  and the no-publication-on-hold rule.
- Host: owner Windows 11 machine, WSL2 Ubuntu 24.04 (kernel 6.18.58.1), 12 logical CPUs,
  `g++-13` 13.3.0, toolchain drift allowed (`CYBERSAND_ALLOW_TOOLCHAIN_DRIFT=1`, not a
  release build). Pinned godot-cpp `101ae380…` from an existing local tools root.
- Linux extension under test SHA-256 `546e36a98ebdd9976740832a96ce68f44ac1a0a920221de780b92a6e5e37a269`
  (built from this branch's native and extension sources; not committed).
- Godot `4.7.stable.official` Linux SHA-256 `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`;
  Rapier2D Linux library SHA-256 `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`
  (both match Dot's recorded pins). Headless, isolated project copy in WSL.
- Committed runtimes (`godot/addons/cybersand_native/bin/*`) are **stale** for this
  branch; Codex's publication workflow must rebuild them.

## Native ledger controls

`tools/objectshard_m5/native_debris/sleep_load_qualification.inc`, run inside
`world_renaissance_probe.cpp`: **2,475,304** native checks passed (probe
SHA-256 `732355d2…`). The ledger case covers: refusal outside peer mechanics;
default off; no omission before a sleeper actually skips; exact counts and
doubled moments for two terminals (stacked columns resolve through a sleeping
carrier); a quiet steady receipt republished per interval (a rate, not a
stock); a forward-held owner contact that publishes no receipt, a repeated
hold that publishes nothing, and a resumption that publishes the staged
skips exactly once; a moving support that removes only its own column before
gravity; support withdrawal with no stale charge; sleep off and ledger off;
and bit-identical trajectories and sleep census with the ledger on versus off
over 60 intervals.

## Matched native timing

[native-bench.jsonl](native-bench.jsonl) (SHA-256 `ff2981a0…`), harness
`tools/objectshard_m5/native_debris/sleep_load_bench.cpp` (binary `54f2afdd…`):
SIDE columns two cells apart and SIDE rows high on two scripted static shelves
(the #1052/Dec17 fixed-shelf geometry), exact prediction and chain reuse on,
one World worker, 40 warm-up intervals, 48 measured intervals, three
repetitions with rotated arm order. Medians across repetitions (ms per native
interval: begin + `World::tick` + finish):

| Grains | Arm | Quiet p50 | Quiet p95 | Local disturbance mean / max | Resettle mean |
| ---: | --- | ---: | ---: | ---: | ---: |
| 1,024 | A awake | 1.116 | 1.503 | 1.214 / 1.529 | 1.214 |
| 1,024 | B legacy sleep | 0.255 | 0.350 | 0.266 / 0.729 | 0.294 |
| 1,024 | C sleep + ledger | 0.262 | 0.341 | 0.289 / 0.829 | 0.295 |
| 4,096 | A awake | 11.165 | 12.506 | 12.057 / 13.744 | 11.631 |
| 4,096 | B legacy sleep | 1.108 | 1.497 | 1.592 / 6.187 | 1.339 |
| 4,096 | C sleep + ledger | 1.106 | 1.229 | 1.513 / 6.300 | 1.346 |
| 16,384 | A awake | 121.593 | 129.589 | 125.490 / 133.219 | 123.655 |
| 16,384 | B legacy sleep | 4.508 | 5.468 | 10.498 / 65.589 | 7.245 |
| 16,384 | C sleep + ledger | 4.583 | 6.116 | 10.618 / 64.426 | 7.014 |

Arm C is the native cost of both carried modes; their GDExtension delivery is
per loaded owner (two rows here) and was not timed in this native harness.
The awake arm visits 1,040,384 dependencies and makes 128 owner calls per
interval at 16,384; both sleep arms make none. "Local disturbance" marks one
shelf moving for one interval (waking half) and resettles. The ledger keeps
**about 26×** of the awake cost at 16,384 grains (121.6 → 4.58 ms); its own
cost is within repetition noise (+0.07 ms p50). Ledger memory: 143,496 bytes
per lane while recording. Timings differ from #1052's 62.23 ms shelf (other
fixture/host/build) and must not be compared across tables.

## Rapier constant-load semantics

[rapier-constant-load.json](rapier-constant-load.json), fixture
`godot/tests/test_rapier_constant_load_semantics.gd` (no ObjectShard code):
11/11. Constant force and torque integrate actual segment time (Δv 0.416667
for 1/4/8 segments; Δω matches I = 146). A resting body sleeps naturally;
setting a constant force does not wake it immediately but the next step
does, even for an unchanged value; under a held force it re-sleeps with
0.00016 cell drift; on support loss Δv is exactly (60 + F/m)/60. A pivoted
lever tips in the torque's sign.

## Loaded Levers in the actual Workshop

[levers-segments4.json](levers-segments4.json) and
[levers-segments8.json](levers-segments8.json):
`godot/tests/test_object_shard_sleep_load.gd -- --segments=N`, 75/75 checks at
4 and at 8 segments. Command:

```sh
"$GODOT_BIN" --headless --audio-driver Dummy --path godot \
  --script res://tests/test_object_shard_sleep_load.gd -- --segments=4
```

Rotation of the right-loaded lever three intervals after its cap is removed:

| Segments | awake | legacy | wake | rest | unloaded control |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 4 | 0.000843 | 0.000123 | 0.000834 | 0.000715 | 0.000086 |
| 8 | 0.000986 | 0.000133 | 0.000876 | 0.000722 | 0.000096 |

After 60 intervals (4 segments) the loaded levers stand at +0.120/−0.117 rad
(awake, then the existing native hold at interval 56), 0.000/0.000 (legacy),
+0.044/−0.045 (wake) and +0.044/−0.047 (rest); the control stays level.
Rest-loaded levers sleep under 2,940 units of held weight with torques
+27,930/−27,930; Wake-loaded levers stay awake; legacy delivers nothing; no
stale receipt is used; held forces equal the recorded contributions at the
end of every arm.

## Regression

Unchanged `godot/tests/test_object_shard_m5_tower_jam_response.gd` (includes the
#1051 sleep control) with the extension above: `M5_TOWER_JAM_RESPONSE`
46 checks, no failures, 23 s; the Off reference still holds at tick 85 with
four segments.

## Failed candidates and adverse findings

1. **#1051 speed wake + carried load = limit cycle.** Without displacement
   hysteresis both carried modes reached only 0.0005 rad early and ~0.001 rad
   final: grains slept and woke about four times per 60 intervals. Replaced
   by half-cell displacement hysteresis (carried modes only).
2. **Wake staging precision.** Adding a double-precision Δv tripped the
   incumbent exact backend readback (`native_contact_backend_readback_partial_hold`).
   Fixed by rounding to the backend's single precision.
3. **Support removal under native rubble was impossible.** Any live rubble
   fenced the edit (`world_support_owner_frontier`) and then the wake
   publication. Admitted at the managed-edit boundary.
4. **Terrain pivots.** A lever rocking on a 2-cell terrain pivot is refused by
   the native raster coupling (`contact_sweep_budget`,
   `native_material_motion_refused`) even under a 40,000-unit applied torque
   and with no sleep. Body fulcrums avoid it.
   **Correction (2026-12-17, OBJECTSHARD-LEVER-HOLDS-001):** not reproduced.
   An authored lever on a 2-cell terrain pivot rocks 0.23 rad onto its post,
   unloaded and with rubble, for 200 intervals on `6f60f4f4`. The refusals in
   that probe came from rubble on the other two levers, not from the
   terrain pivot. See the [lever-hold record](../objectshard-lever-holds-2026-12-17/README.md).
5. **Awake rubble delivers its weight in bursts.** Measured owner-contact
   impulse 53–88 units per interval for 84–98 carriers.
6. **Native release from a resting parent.** Cutting an already settled
   module splits it into two coherent bodies before routing, so Release
   moving native refuses `Unsupported`; the experiment cuts at authoring
   time, as the Tower route does.

## Lifecycle hardening (second pass, 2026-12-17)

Prompted by Codex's review of `07a5545b2f`. Codex independently combined that
checkpoint with #1055 and reported 2,475,312 native checks and a 16,384-grain
median of 44.28 ms awake, 4.21 ms sleep, 4.20 ms sleep + ledger (Codex's
measurement, not re-run here). Extension under test SHA-256
`2999c5ae8eafc715cb5141c138f7d8df72d09b5bad0fdfffe0004149725b709c`.

Hypotheses and outcomes:

| Hypothesis | Outcome |
| --- | --- |
| First carrying interval: an anchor is created and `false` returned before the fast-motion check | **Confirmed by code review; fixed.** Fast (or falling) supports now wake before anchoring. Real test: an impulse in the first carrying interval wakes all 49 (`fast_first_wakes` 1). |
| Rest release leaves a residue | **Confirmed defect; fixed.** Single-precision constant torque left −0.00095 after add/subtract. Release now restores the exact prior value when nothing else wrote it; otherwise it removes only its own contribution. Residue is now exactly 0. |
| A foreign constant force/torque is lost or double-counted | Not reproduced. A foreign write while load is held is detected (`foreign_rebases` 2) and preserved exactly through release. |
| Support loss under Wake injects energy | **Confirmed defect; fixed.** On a compact that lost its cap, Wake kicked the falling compact by about 1 cell/s per interval for several intervals; the woken rubble then met it with a `native_contact_quantized_energy` hold. A carried support falling faster than 1 cell/s now wakes its cohort at once (`fall_wakes`). The compact now falls (7.8 cells in 40 intervals; legacy 6.9; Rest 13.7 with a different landing — fall distances depend on what each compact lands on). |
| Stale anchors across retirement, RID or compact-slot reuse; anchor capacity churn | Anchors are now pruned at every boundary to the authenticated owner cohort (`anchor_prunes`, `anchor_peak`, `anchor_overflows` reported), so capacity is bounded by owners (≤ 20 of 64). World replacement leaves no record and no constant load on any replacement body. Same-world compact-slot reuse is not exercised. |
| Rest load outlives a failed interval | Code path added: any `simulation_tick` that does not complete releases Rest loads (`failure_releases`); a forward continuation re-applies from its own completed receipt. Not exercised by a real failed interval in this pass. |
| Mode changes leave load | Not reproduced. Rest → Wake → Off → Rest and Debris sleep off each leave exactly the unrelated load at once; returning to Rest re-applies 2,940 once. Sleep off now also releases immediately. |
| Geometry/COM change with retained RID | Cutting a loaded lever's middle column kept its RID (revision 1 → 3, COM 26.00 → 25.99) and it still held exactly its recorded load. The cut parent was not split into a new body within 30 intervals in this scene, so a new child receiver is not observed. COM shifts below 0.25 cell are not re-applied (≤ 29 moment units here). |
| Abrupt translation and rotation | A 30 cells/s impulse (translation or spin) on a Rest-loaded lever wakes its 49 carriers, releases the load exactly and leaves the other lever loaded. |

[lifecycle.json](lifecycle.json): `godot/tests/test_object_shard_sleep_load_lifecycle.gd`,
114/114 (Loaded Compact Rest and Wake receivers with an unloaded compact
control, mode switching, World replacement, translate, rotate, first carrying
interval, recut). Re-run after these changes: Loaded Levers 75/75 at 4 and 8
segments with identical tip values, Rapier semantics 11/11, Tower 46/46,
native Renaissance 2,475,304.

## Gaps

No Windows build or run, no graphical capture, no integrated populations above
98 carriers, no real failed interval with a Rest load held, no same-world
compact-slot reuse, no split-off child receiver, no machinery claim (Machinery Lab uses its own cargo path), no
hosted CI. Payload inertia is not modelled (moving supports wake their
rubble).
