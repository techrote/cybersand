# 007 physical-usable copy simplification — isolated result

**Experimental / Draft / HOLD. No merge or default promotion.**

C2 removes two inherited copies without changing native solver inputs, actor features, the public `PhysicalUsableRuntime.step()` API or completed-image authority. The focused Windows run passed all selected original tests and measured a large CPU cost reduction for an already supported sparse actor-ID population. These are function-call observations, not gameplay FPS or owner TITAN RTX measurements.

## Exact source and runtime

| Arm | Application source | Tree |
|---|---|---|
| Literal baseline | cb372da107f94e37d151ad29543889fec035fc38 | 9d606375f66f302450c3b725839c341a6dc55152 |
| C1: omit discarded worker return | fde8bff68e47b4ceaea6da4c861491b4f8d8af7f | 159d3434c3a6b056aea1fcd406461a3685439ac9 |
| C2: also copy published rows once | 95016ffcb4cb6315a30498928ff9cd7ee1645e35 | dbf8919aa82bb04ae9a0c5b7e99236acf5950f46 |

All arms retain native compiled source 5feaf97c9bde0525b360bbb3f25a978d75aaddc6, Windows DLL SHA256 de886329ced1d4728801e4c025f9f70e869a610158820ffcbf9a36e752ce4b26; Rapier source ec3755372b78ab6929c86492b8e2a9eeeb3cfe52, DLL SHA256 8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22. The original runtime guard and full 163-file native/build equivalence passed before and after each process group. No native rebuild or relabelling occurred.

Executed apparatus: bb9dd1c418831e8440ca6dd34ac338b1866894dd on integration/admission-003-performance-purge-007-usable-copy. Application checkouts were independently pinned above. The selected cb372 product and assigned integration branch were not changed.

## Simplification and inherited-main attribution

Both literal _consume_physical_usables branches call step() inside the existing worker mutex and discard its complete returned snapshot. Regular publication later requests another snapshot. C1 adds void advance() with the same engine call and changes only those two ignored-return calls. The original public step() body is byte-identical.

PhysicalEngine.physical_snapshot() also copied every internal actor via super.snapshot(), then replaced that array with separately copied/decorated physical rows. C2 supplies those already detached rows to a small common snapshot helper. Other arrays, capacities and receipts retain their original copying and field semantics.

These mechanisms already exist in [accepted main 05e8049054bc3b7ef8c87a809ffd1c57fcba972e](https://github.com/techrote/cybersand/tree/05e8049054bc3b7ef8c87a809ffd1c57fcba972e). Its usable_runtime.gd blob 73d5ba023278154548bd6778e883d47a5fadb8d8 and physical_usable_runtime.gd blob b80564ac48a7f4bddb313d3de2085a31977044e6 equal cb372's files; the complete _consume_physical_usables function also matches byte for byte. This is an inherited improvement, not a newly introduced cumulative regression.

The original fixture admits IDs [0,63,64,127,255,4095]: its unchanged allocation needs 4,096 internal slots but publishes six actors. The literal snapshot copies all 4,096 dictionaries before discarding them. Evidence labels this slot count as source-inferred, not introspected.

## Correctness

Original flags, fixtures, watchdogs and strict engine-error policy remained unchanged.

| Original case | Assertions per source | Baseline / C1 / C2 |
|---|---:|---|
| test_usables | 196 | PASS / PASS / PASS |
| test_physical_usables_runtime | 272 | PASS / PASS / PASS |
| test_workbench_actor_equipment_extent | 29 | PASS / PASS / PASS |
| test_workbench_actor_composition_native | 351 | PASS / PASS / PASS |
| Total | 848 | 2,544 assertions; zero failures |

These retain genuine native writes/body masks, all 32 usable definitions, receipts, replay/cancellation, resource accounting, projectile/device lifecycle, high IDs, mutation isolation and the actual changed worker consume path at 2,048-wide native coordinates.

Six supplemental processes passed 142 checks each. Fixtures use the original real-native setup helpers. Mutating returned actor/projectile/receipt values did not mutate the owner. Complete detached usable-owner snapshots and native revisions matched across all arms. These are not full native-cell physical hashes.

| Fixture | Exact usable-owner snapshot SHA256 |
|---|---|
| one | 91506490b2c9685cbba351d6a553d4ee4f69c6dc9e85856a28219c100df640d4 |
| eight | 31cd3a8b18e7421f46741659eeb34b721fda05192226931c3dbb3b23b539cc90 |
| sparse_high_ids | 345fb1449bc54d7cc73a5895ac71a59847e6993edf3056fb9a8579e81ddbdd19 |

The subsequent exact-C2 run completed the remaining focused original population. [Run 48699589490](https://github.com/techrote/cybersand/actions/runs/48699589490), job 149695514449, passed with no changed fixture, assertion or original deadline.

| Additional original C2 case | Actual assertions/checks | Result and scope |
|---|---:|---|
| test_render_world_generation | 24 | PASS; original generation controls |
| test_workbench_step_completion_admission | 268 | PASS; original copied-value/private-protocol control, with no native/Rapier tick or timing credit |
| test_workbench_response_retirement | 118 | PASS; genuine native/Rapier constructed ordering and retirement, without pretending that its worker thread was running |
| test_cumulative_mechanical_scene_lifecycle | 156 | PASS; six original scenes, worker requests 1,2,4,6,1,4; actual observed native tick 2 in each |
| Original default graphical Main60 selection | 125 | PASS; original 600s outer registration and original Main acceptance, Compatibility/ANGLE; two saved 1920×1080 captures |

The additional 691 original checks bring the focused original total across all sources to 3,235. These counts do not include the 852 supplemental copy-observer checks. They are focused coverage, not the original 109-job/1,376-descriptor broad campaign.

The six lifecycle scenes were timber-acid, fire-water, granular, living-edge, authoring and mixed-large. Each preserved authored edits, confirmed restore, cancellation behavior and ordinary scene retirement. The exact C2 full Godot tree is **ee4fcd87a78e5105663fe130a65fb2d4e31b2d35**. Original Main and lifecycle receipts, full 163-file raw byte/mode equality and original producer custody are embedded in the separate evaluator. The original native 153-definition and Rapier 17-input guards also remained unchanged.

## CPU observations

One Windows 2022 hosted runner executed baseline,C1,C2,C2,C1,baseline serially. Each pair projects to ABBA. Each operation/fixture/source has 24 raw blocks of 64 calls: 432 blocks and 27,648 timed calls overall. Warmup, hashing, file output and correctness checks occur outside timed blocks. No native solver tick or rendered frame occurs inside the timed populations.

| Fixture | Operation | Baseline µs/call | C1 µs/call | C2 µs/call | C2 vs baseline |
|---|---|---:|---:|---:|---:|
| one | snapshot | 17.635 | 17.480 | 16.194 | -8.17% |
| one | worker_advance | 47.501 | 29.340 | 29.043 | -38.86% |
| eight | snapshot | 97.450 | 96.615 | 84.648 | -13.14% |
| eight | worker_advance | 260.093 | 156.501 | 157.546 | -39.43% |
| sparse_high_ids | snapshot | 6030.132 | 5740.816 | 68.758 | -98.86% |
| sparse_high_ids | worker_advance | 6961.374 | 118.387 | 118.344 | -98.30% |


The advance population measures literal step-and-discard against the new void advance API, with matched dynamic-call wrapper overhead. Suspending the real physical frame keeps owner state and native revision fixed. It does not falsely claim that unchanged public step() itself became faster.

The machine summary's p95/worst fields describe 64-call block averages, not individual-call or frame latency. Preserve the adverse maximum: C2's one-actor worst snapshot block averaged 20.250 µs/call versus 18.9375 for baseline, despite a lower mean/p95. Unchanged C1 snapshot cost varied by up to 4.80%. The large sparse-row reduction is the strongest result; smaller percentages are not promised on another CPU or in gameplay.

## Recommendation and limits

Recommend **SIMPLIFY** for the next experimental cumulative candidate. The separately named C2 evaluator has completed the focused application/lifecycle and ordinary portable controls. Preserve baseline and C1 for recovery/attribution. Functionality, capacities and public detached outputs remain; there is no visual tradeoff.

This does not solve the separate WARP texture stall. Another explicitly instrumented 2,048×1,024 Water observation measured mean ImageTexture.update wall time 237.634 ms, while known domain/companion callbacks averaged 15.26/0.789 µs and payload duplication 2.789 µs. Those specific copies/callbacks are not the dominant measured stall. Neither exact driver cause, GPU execution time nor owner-platform behavior follows. This separate observation is retained in [diagnostic run 48693528299](https://github.com/techrote/cybersand/actions/runs/48693528299), job 149674742597; it is not a matched historical or physical-GPU comparison.

No new default, worker-participation inequality or unticketed Step observation is admitted. PR #966 remains Draft/HOLD. The independent original Mature deadline failure remains adverse evidence, not a pass because of this unrelated improvement.

## Separate playable evaluator

[Download the C2 Windows evaluator artifact](https://github.com/techrote/cybersand/actions/runs/48699589490/artifacts/16481055979). The Actions wrapper contains one standalone ZIP.

| Item | Exact identity |
|---|---|
| Application source | 95016ffcb4cb6315a30498928ff9cd7ee1645e35 |
| Application tree | dbf8919aa82bb04ae9a0c5b7e99236acf5950f46 |
| Evaluator filename | CYBERSAND-007-C2-Copy-Candidate-Windows.zip |
| Evaluator bytes | 103,923,774 |
| Evaluator SHA256 | 4d3de64332e7c82cc0c13b655e6accc8aa9cbe957580c792f57ba6e160fe71c9 |
| Actions wrapper artifact | 16481055979; 103,923,974 bytes |
| Actions wrapper SHA256 | 15b650a415ba83f3c39909e297cbc89b7a0dca93fb4625d0fec3cadcca0e0e57 |
| PACKAGE.json SHA256 | 777cd02d805fceb1fc5bbf2bb898444ef55edd49b686e90a58d7640df4fc6a85 |

Extract the evaluator ZIP and run **000PLAY.bat**. **001CONFIGURE.bat** selects the existing candidate or literal settings, **002BENCHMARK.bat** runs the packaged common gameplay observer, and **003VERIFY.bat** checks delivered files. Water Lab and Workbench controls remain available.

Both C2 profiles contain the three structural copy corrections. The literal profile restores selected existing rendering, seed-scan and padded-copy settings; it cannot undo these source changes. Compare sealed Kit004's exact cb372 candidate with exact 950 candidate to isolate this CPU change. Do not label the C2 literal profile as a reversal of all 007 engineering.

The complete ZIP/source readback checked 1,927 immutable files. Original 003VERIFY passed. Both candidate and literal ordinary 000PLAY routes passed the original ready reader with source 950, native generation 2, completed revision 2, ANGLE and natural exit 0. The post-launch manifest and every immutable input remained equal to the original seal. Startup times differ between fresh and subsequent processes and are not a performance comparison or a new cold-start qualification.

The package preserves genuine native 5fea and Rapier ec375. It includes the exact cb372→950 source patch, independent full 163 raw-input/mode ledger, unchanged original producer custody and both original C2 focused gate receipts. The source remains separate from sealed Kit004 and the principal PR remains Draft/HOLD. This product excludes the separately evolving Water Feel, extended-observer and per-upload diagnostic supplements.

## Recovery

[Run 48696410064](https://github.com/techrote/cybersand/actions/runs/48696410064), Windows job 149684605670, passed. [Complete raw artifact 16478963738](https://github.com/techrote/cybersand/actions/runs/48696410064/artifacts/16478963738): 10,910,144 bytes; SHA256 7aa1bb52e0defb31673d2d356a3d92d2d425ebe9eb103bacea0056c43ae40f7d.

The artifact retains original logs/descriptors, nine before/after custody groups, six full observed.json files with every raw block and initial owner snapshot, COPY-COMPARISON.json, request and shared-input receipt. No raw block was discarded. Existing dependency artifact 16475934204/run 48692024718 was reused; receipt SHA256 5a7a07a300cfc3f0d730e90f14610aea4a1893d712c8a5e7044d0cbfc382ecb8.

The rendering specialist independently reviewed production and final apparatus before execution. Source claims and measured results are deliberately separate.

[Focused C2 delivery evidence](https://github.com/techrote/cybersand/actions/runs/48699589490/artifacts/16481740047): 8,098,054bytes; SHA256 cc29911109faf6dfb84184c2256d8ecb6827908346dc761408843216033bf45c. It preserves all new original logs, exact recovered old observed.json files, source patch, native/Rapier custody, both original portable launch populations and failure-free complete readback. Executed follow-up apparatus 23407eaf61b28b135f1a9515b0eec679fadb0dba is an ancestor-preserving support commit on the isolated usable-copy branch.

The durable [complete raw copy population](USABLE-COPY-RAW-POPULATION-007.json) contains all 432 original blocks plus each fixture's initial detached owner snapshot, source and original-file SHA256. Its six process payloads are copied from the authenticated readback log without numeric rewriting, block filtering or new measurements. The original six raw file bytes also remain in both Actions evidence artifacts.

The original Mature run failed its unchanged 1200s outer deadline after completing 32768 requested growth ticks and 257 rest ticks, then reaching the damage-response phase without a terminal result. [Run 48692024718](https://github.com/techrote/cybersand/actions/runs/48692024718), job 149670202573, artifact 16476939360 preserves this failure. C2 was not submitted to another Mature retry and is not asserted to repair a botanical fixture that lacks this sparse actor-copy workload.
