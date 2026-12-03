# Published Workbench: complete sequence-2 observation readback

## Result and exact scope

All **96 admissions across 16 actual processes** completed against the published sequence-2 bytes. The independent readback reopened both original observer archives, verified their immutable provider identity and ZIP/member hashes, recovered the full embedded native build manifests, compared all 119 native and 1486 complete build inputs to the exact implementation, and reran the original complete-window reducer. It retained every operation, both recording modes, both reversed-order repeats, actual process CPU/memory samples, graphical-startup records and the 48 recording-on phase rows.

This is a cumulative hosted application observation at 1280×720. It is not physical owner acceptance, not a matched predecessor comparison, and not proof that the owner's 250ms Mixed2048 target has been reached. The current source contains the native-only runtime observation view; its complete original build/source ledger remains embedded and verified. The older full-manifest observation remains in [published-workbench-observations.md](published-workbench-observations.md), with its adverse observations intact.

| Identity | Exact value |
|---|---|
| Application / build source | `1d92833f4429a88b2e798f54a9c3758193657da2` |
| Application tree | `cf017b21a080a15f952a5a74b86c3749fe89d8ee` |
| Published runtime source | `6235af5ef3ee9b15ceb16a2135870b34fd193ff8` |
| Publication tree | `911c0150beef50be6540728470789084ba6fcae3` |
| Original observer run | [47020087514](https://github.com/techrote/cybersand/actions/runs/47020087514) |
| Original Linux / Windows observer jobs |143969417691 /143969417860 |
| Readback source / request | `c9cce957babba37a31d4464fcd0aaa7c8b7f6637` / `73e5ced2443de1421392d602e96574231da9eb5f` |
| Executed readback | [47025572568 /143977510025](https://github.com/techrote/cybersand/actions/runs/47025572568/job/143977510025) |
| Combined verified population SHA-256 | `492ecc0b4ba065091b032cb5fd512f58f8edb42124224f08566a4d81f1b68552` |

The Linux native SHA-256 is `99c36b1a5f4a0d0d665e336034562e61c4ea763ca806435bc53b23bdb6985c4f`. The Windows observer executes the actual published DLL, `ad3def739d3c50f00eae0525cbab6b060d03db68faaad344582471db7b300c13`; the independently built full-application-suite Windows DLL remains a separately authenticated population.

## Archive custody

| Archive | Bytes | SHA-256 |
|---|---:|---|
| [Original Linux15679634168](https://github.com/techrote/cybersand/actions/runs/47020087514/artifacts/15679634168) |1038983 | `72ba523b58dd52ffa5a0f6e3d313178639641ea058a29d92b84f2d780c3a99aa` |
| [Original Windows15681195873](https://github.com/techrote/cybersand/actions/runs/47020087514/artifacts/15681195873) |888832 | `47a8dbb02070a5c064d4ef6c83dfe5c5f59752f7a72f8501bc448a912a44b164` |
| [Independent readback15681765817](https://github.com/techrote/cybersand/actions/runs/47025572568/artifacts/15681765817) |2324404 | `2a4051f5846ba6689e912ba81161c1313ced6234c5316bd709408db1449addea` |

The readback artifact retains the original archive/provider/member ledgers, complete 96-case population, individual process records, exact phase events and the unchanged reducer outputs. The source reader is [reduce_final_workbench.py at c9cce957](https://github.com/techrote/cybersand/blob/c9cce957babba37a31d4464fcd0aaa7c8b7f6637/tools/mainline_convergence/reduce_final_workbench.py). Its declared scope remains cumulative-only and all completed raw windows are included.

## Hosts and workloads

The Linux host reported Intel Xeon 6975P-C, four logical processors and 16078392KiB total memory; its Compatibility renderer used Mesa 25.2.8 llvmpipe/LLVM 20.1.2. The Windows Server 2022 host reported Intel Xeon 6973P-C, two cores/four logical processors and 16771836KiB visible memory; its Compatibility renderer used ANGLE with Microsoft Basic Render Driver. These are software rendering hosts. They differ from the earlier EPYC7763 hosts and from the owner's Ryzen 5600X/TITAN RTX/1920×1080 machine.

Per platform, each scene ran four fresh processes: recording on/off in the first repeat, then off/on in the second. Each process executed the six retained operations: first-air-fire-off Place; warm-air-fire-off Reset; warm-air-fire-on Reset; near-material-fire-on Place; scene-replacement Restore; post-replacement-spawn Place. Each complete operation includes its retained play window. Actor state was actual application state: Mixed starts with four authored actors and observes 5/5/5/6/6/7 after successive operations; Wave starts with one and observes 2/2/2/3/3/4. These are not the isolated0/1/5/10 native transient-mask microbenchmarks.

Both scenes reported the actual Wave runtime with four requested workers, two substeps and ballistic workbench behavior enabled. All recorded observer/recorder windows closed without loss intervals. The targeted owner 0/1/5/10 actor matrix, physical GPU/display cadence and owner latency target remain separate evaluation obligations.

## Admission and case-window responsiveness

Each table row covers **12 completed operation windows**: six operation labels ×two repeats, retaining the individual values in the artifact. The admission columns are observed minima/maxima across those twelve windows. The p95 column is a range of **individual-window p95 values**, not a pooled p95. The worst draw gap is the maximum within those operation observation windows. Callback measurements do not establish GPU busy time or physical scanout.

| Platform | Scene | Recording | Admission range, ms | Individual-window draw-gap p95 range, ms | Worst case-window draw gap, ms |
|---|---|---|---:|---:|---:|
| linux | mixed2048 | off | 540.009–615.973 | 40.139–75.735 | 85.965 |
| linux | mixed2048 | on | 523.522–649.064 | 40.643–76.083 | 90.259 |
| linux | wave512 | off | 178.310–266.453 | 27.811–56.239 | 68.145 |
| linux | wave512 | on | 175.433–242.045 | 28.268–51.983 | 61.335 |
| windows | mixed2048 | off | 923.741–1202.225 | 106.268–167.105 | 283.328 |
| windows | mixed2048 | on | 909.784–1304.838 | 98.198–270.735 | 296.703 |
| windows | wave512 | off | 370.885–740.066 | 81.341–162.782 | 280.481 |
| windows | wave512 | on | 336.054–664.026 | 81.301–121.368 | 283.456 |

These ordinary hosted windows leave substantial Windows admission cost and adverse frame gaps visible. The shortest and longest Mixed admissions across both modes were523.522–649.064ms on Linux and909.784–1304.838ms on Windows. Wave ranged175.433–266.453ms and336.054–740.066ms respectively. Neither population establishes the owner's 250ms Mixed objective.

The source-bound same-host ABBA component experiment separately measured the manifest-view optimization. It supplies the causal component evidence; cross-host differences between the older and current coupled campaigns do not supply a matched full-application speedup percentage. The actual full-admission intervals here include required owner identity observations and retained/commit World guards.

## Whole-process drawn-callback and physical intervals

The following values retain each whole process independently, including setup, admission, replacement and play. The whole-observer maxima can exceed case-window maxima because their observation domains differ. Recording-off physical completion timestamps are sampled upper bounds; they are not substituted for absent actual recording data. Every listed percentile is calculated within the original completed process window.

| Platform | Scene | Recording | Repeat | Draw gaps | p50 ms | p95 ms | p99 ms | Worst draw gap ms | Worst actual recorded physical gap ms |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|
| linux | mixed2048 | on | 1 | 605 | 37.494 | 63.093 | 71.163 | 852.215 | 690.158 |
| linux | mixed2048 | off | 1 | 615 | 35.829 | 68.530 | 75.735 | 872.388 | unavailable |
| linux | wave512 | on | 1 | 685 | 27.380 | 47.953 | 52.537 | 823.639 | 267.550 |
| linux | wave512 | off | 1 | 673 | 28.073 | 48.151 | 54.380 | 817.858 | unavailable |
| linux | mixed2048 | off | 2 | 599 | 38.532 | 63.306 | 77.363 | 898.859 | unavailable |
| linux | mixed2048 | on | 2 | 602 | 36.902 | 69.454 | 76.083 | 843.442 | 634.159 |
| linux | wave512 | off | 2 | 673 | 27.527 | 53.162 | 56.239 | 828.349 | unavailable |
| linux | wave512 | on | 2 | 689 | 27.101 | 48.140 | 54.225 | 843.830 | 271.897 |
| windows | mixed2048 | on | 1 | 310 | 90.038 | 146.954 | 288.518 | 1114.464 | 1309.923 |
| windows | mixed2048 | off | 1 | 315 | 90.491 | 144.080 | 235.871 | 1096.833 | unavailable |
| windows | wave512 | on | 1 | 295 | 79.763 | 115.111 | 283.456 | 1113.036 | 688.815 |
| windows | wave512 | off | 1 | 296 | 79.959 | 113.265 | 280.481 | 1109.716 | unavailable |
| windows | mixed2048 | off | 2 | 319 | 92.460 | 146.237 | 238.308 | 1148.974 | unavailable |
| windows | mixed2048 | on | 2 | 310 | 95.243 | 145.076 | 282.897 | 1175.576 | 1348.536 |
| windows | wave512 | off | 2 | 300 | 79.391 | 113.411 | 163.620 | 1096.397 | unavailable |
| windows | wave512 | on | 2 | 291 | 79.478 | 112.447 | 163.229 | 1110.600 | 407.229 |

Linux whole-process draw gaps reached 898.859ms for Mixed and 843.830ms for Wave. Windows reached 1175.576ms and 1113.036ms. Actual recorded physical gaps reached 1348.536ms for Windows Mixed and 688.815ms for Windows Wave. These adverse intervals are retained. They are not native tick timings, nor are whole-window percentiles interchangeable with the shorter post-admission observation windows.

The complete logs also retain post-admission semantic native ticks/s and physical steps/s as distinct channels. Across all complete case windows, Linux Mixed native progression ranged 13.476–15.775ticks/s and Wave 17.903–29.438; Windows Mixed 10.201–13.982 and Wave 14.695–21.816. Actor composition, software rendering and physical work differ between operation labels, so these ranges are descriptive and are not a worker-scaling experiment or graphical FPS.

## Process memory, Godot memory and CPU attribution

The independent sampler binds every sample to the actual owned process PID and process-creation identity. It records process working set/RSS and available commit/virtual metrics approximately every250ms. Whole-process sampling includes setup and capture; its timestamps are not aligned with Godot case clocks. It does not measure native allocator live/peak allocations, per-cell derived storage, or allocator-reserved capacity.

Each row below covers four complete processes. Working-set columns show the range of the four per-process sampled maxima. Kernel peak-working-set values remain separate. Godot values are the range of all 24 reported case-end static-memory values. MiB means 1048576bytes.

| Platform | Scene | Sampled RSS/working-set maxima, MiB | Kernel peak RSS/working-set maxima, MiB | Commit maxima, MiB | Godot case-end static range, MiB |
|---|---|---:|---:|---:|---:|
| linux | mixed2048 | 1389.69–1390.27 | 1389.69–1390.27 | unavailable | 152.92–153.96 |
| linux | wave512 | 1138.84–1141.45 | 1138.84–1141.45 | unavailable | 129.28–130.06 |
| windows | mixed2048 | 955.06–965.41 | 961.45–967.10 | 994.94–1006.74 | 156.70–159.98 |
| windows | wave512 | 747.43–759.74 | 751.51–762.34 | 769.00–779.86 | 133.26–135.15 |

Linux virtual-size maxima ranged 3910.82–4054.85MiB for Mixed and 3590.996–3673.031MiB for Wave; reserved address space is not resident memory. Windows virtual size was unavailable; commit is reported above. The graphical witness explicitly records native live allocation as unmeasured. Repeated replacement is exercised, but these records do not prove memory equivalence or absence of a leak.

Observed process CPU divided by its actual sampled wall interval ranged 2.054–2.541 core equivalents for Linux Mixed, 2.488–2.511 for Linux Wave, 1.812–1.847 for Windows Mixed, and 1.677–1.698 for Windows Wave. These values include all owned Godot threads, setup and capture, exclude the unobserved launch/exit tails from interval deltas, and say nothing about GPU utilization. They must not be divided by a case's native semantic ticks and presented as isolated simulation CPU.

## Remaining attribution and admission decision

The48 recording-on phase rows cover 24 admissions per platform. Off-mode phase fields are absent and are not treated as zero. Builder subphases are nested under the builder duration; candidate facts capture occurs later. Retained fingerprint and final commit guard are separate. Host observation intervals require timestamp differences and must not be reconstructed by adding overlapping event durations. The admission specialist's phase audit retains every scene/operation/repeat and identifies the exact residual work.

This completed observer is suitable evidence for evaluating the source-matched portable candidate with explicit hosted-performance limitations. It does not grant physical acceptance, establish the 250 ms owner target, demonstrate complete graphical memory equivalence, or replace the separately executed full application and native suites. Any subsequent source/runtime publication must carry its own identity and required execution evidence; this record remains permanently bound to sequence 2.
