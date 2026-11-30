# Material Renaissance local performance results

**HOLD: the complete local matrix has two throughput failures and six tail-review
flags.** All registered coverage and state-identity checks completed. The failures
were not caused by missing groups, and they remain failures under the original
thresholds. This note records local evidence; a hosted campaign must appear as a
separate result with its own source, toolchain and raw receipts.

The prospective [performance registration](performance-registration.md) requires
at least 95% median throughput retention for every unchanged workload, and raises
a tail review when either the p95 or p99 ratio exceeds 1.10. These thresholds have
not changed. The report's disposition is `GATE_FAILURE_OR_INCOMPLETE_COVERAGE`;
here coverage is complete and the numeric gate failed. The publication verifier
also rejected these actual measurements.

## Sources and measurement

| Item | Local attempt 1 |
| --- | --- |
| Accepted baseline | `2e8d81dd9510657e537e52a6e9e493e9576bf89c` |
| Compiled candidate | `40cdf8e5fa12a57cd729460798ee4f44710a6c00` |
| Source mapping | All compiler-discovered candidate native inputs also match published checkpoint `1ffc410c83fbdd726be9b895c8486bbf196dea74`; receipt `source-mapping-1ffc410.json` |
| Hardware | AMD EPYC 7763 64-Core Processor; 9 logical CPUs visible; x86_64 |
| OS | Linux 6.18.57, glibc 2.41 |
| Compiler/options | GCC 14.2.0 (Debian 14.2.0-19), C++20, `-O3 -DNDEBUG -pthread`; identical apparatus for both sources |
| Backend | Native C++ World, PhasedInPlace, Current/FreeMass Water, default material profile |
| UTC measurement window | 2026-11-30 15:27:52.530497 through 15:50:41.786021 |
| Matrix | 108 separate processes; 24 groups; three repeats; 512/1024/2048 square canvases; one/four requested workers; seed 807 |
| Measurement lengths | Sparse rest 4,096 ticks; all other arms 128 ticks; 32 warmup ticks, or 1,024 for mature ecology |
| Order | Baseline then candidate on even repeats; candidate then baseline on odd repeats; paired arms never timed concurrently |

The host also ran the principal's compilation and headless Workbench work.
Host/cache/memory/frequency interference was not isolated. This limits attribution;
it does not erase the failed gates. No renderer, GPU, Windows, frame-rate or owner
hardware acceptance result is inferred from these native measurements.

Throughput is completed semantic ticks divided by the sum of all measured tick
intervals, followed by the median across three processes. It is not the inverse
of a median tick interval. Tail values are medians of each process's nearest-rank
percentiles. Tables round for readability; gate decisions use the original
values. No epoch-reset interval or other outlier was removed.

## All unchanged-workload comparisons

| Workload | Side | Workers | Baseline ticks/s | Candidate ticks/s | Retention | p95 ratio | p99 ratio | Throughput gate | Tail review |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- | --- |
| sparse_rest | 512 | 1 | 907247.861 | 885175.302 | 97.567% | 0.731 | 1.037 | PASS | No flag |
| sparse_rest | 512 | 4 | 986735.443 | 978292.464 | 99.144% | 0.603 | 1.125 | PASS | **Required** |
| sparse_rest | 1024 | 1 | 286377.533 | 247075.777 | 86.276% | 1.851 | 1.561 | **FAIL** | **Required** |
| sparse_rest | 1024 | 4 | 250094.854 | 227852.650 | 91.106% | 1.126 | 2.607 | **FAIL** | **Required** |
| sparse_rest | 2048 | 1 | 52605.737 | 52222.849 | 99.272% | 0.955 | 1.104 | PASS | **Required** |
| sparse_rest | 2048 | 4 | 45523.609 | 43780.542 | 96.171% | 0.962 | 1.338 | PASS | **Required** |
| active_liquids | 512 | 1 | 74.686 | 81.407 | 108.999% | 0.758 | 0.861 | PASS | No flag |
| active_liquids | 512 | 4 | 186.105 | 194.975 | 104.766% | 1.082 | 1.097 | PASS | No flag |
| active_liquids | 1024 | 1 | 18.115 | 19.289 | 106.482% | 0.909 | 1.072 | PASS | No flag |
| active_liquids | 1024 | 4 | 63.160 | 65.601 | 103.865% | 1.038 | 0.894 | PASS | No flag |
| active_liquids | 2048 | 1 | 4.540 | 4.554 | 100.313% | 1.027 | 1.155 | PASS | **Required** |
| active_liquids | 2048 | 4 | 15.941 | 16.306 | 102.288% | 1.011 | 0.947 | PASS | No flag |

All 12 setup/final tuple comparisons passed. All 24 groups have deterministic repeat
digests, and all 12 candidate scene/size pairs have exact one/four-worker tuple
parity. The tuple is row-major material ID:u8, state_a:u16 little-endian,
state_b:u8 and temperature:i16 little-endian, hashed with SHA256. Catalogue/policy
identity differs by source and is deliberately reported separately.

Every sparse-rest measured tick had zero material-cell visits and zero observed
pool workers. Thus its worker columns describe requested configurations, not
parallel material work. Active-liquid cases did execute actual simulation work.
The six tail flags are the five marked sparse-rest rows and 2048/one-worker active
liquids; they remain unresolved even where median throughput passes.

## Separate new-workload costs

The two new arms have no invented legacy-material comparator. All their measured
ticks did material work. Requested and maximum observed workers agree: one or
four as shown. `mature_ecology` means the seeded fixture after its 1,024-tick
pre-roll; it is not a claim that every organism has matured, died or stopped.

The final column is the largest actual tick interval among all three processes,
not a percentile or a replacement throughput metric.

| Candidate workload | Side | Workers | Median ticks/s | p50 ms | p95 ms | p99 ms | Maximum ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| heavy_growth | 512 | 1 | 131.229 | 7.666 | 8.835 | 10.073 | 14.476 |
| heavy_growth | 512 | 4 | 368.161 | 2.607 | 3.323 | 4.325 | 10.382 |
| heavy_growth | 1024 | 1 | 29.549 | 32.699 | 43.191 | 60.855 | 84.030 |
| heavy_growth | 1024 | 4 | 99.890 | 9.279 | 15.260 | 20.277 | 92.438 |
| heavy_growth | 2048 | 1 | 6.945 | 140.614 | 188.923 | 212.287 | 395.929 |
| heavy_growth | 2048 | 4 | 23.487 | 40.167 | 55.239 | 61.748 | 190.830 |
| mature_ecology | 512 | 1 | 118.049 | 7.955 | 10.404 | 16.228 | 29.519 |
| mature_ecology | 512 | 4 | 377.014 | 2.522 | 3.234 | 3.825 | 5.957 |
| mature_ecology | 1024 | 1 | 28.273 | 33.586 | 42.436 | 72.359 | 206.685 |
| mature_ecology | 1024 | 4 | 94.279 | 10.256 | 13.320 | 14.907 | 55.803 |
| mature_ecology | 2048 | 1 | 6.357 | 155.146 | 179.195 | 231.470 | 290.880 |
| mature_ecology | 2048 | 4 | 22.657 | 42.668 | 52.416 | 62.494 | 112.727 |

The populations and activity counters below are identical under one/four workers.
For RSS, the reducer takes the median of the three process-peak measurements,
including construction and maturation; the range spans the one/four-worker
medians. It is not a cell-storage-only estimate or a bound on every observed
process peak. Living counts cover IDs 150–160 (plants, spores and critters); nano
counts cover IDs 139–149 (feed, waste and programmable materials). All original
visited/moved-cell, scheduled-core, zero-work and individual interval counters
remain in the raw JSONL.

| Workload | Side | Mean / peak active blocks | Resident chunks | Median process-peak RSS range MiB | Final living cells | Final nano cells |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| heavy_growth | 512 | 233.992 / 256 | 35 | 49.105–49.105 | 41,592 | 14,424 |
| heavy_growth | 1024 | 949.883 / 1024 | 99 | 57.293–57.418 | 166,630 | 57,661 |
| heavy_growth | 2048 | 3828.305 / 4096 | 323 | 86.105–86.293 | 666,301 | 231,566 |
| mature_ecology | 512 | 222.500 / 240 | 35 | 48.980–49.125 | 41,325 | 14,691 |
| mature_ecology | 1024 | 906.812 / 955 | 99 | 57.293–57.480 | 165,555 | 58,736 |
| mature_ecology | 2048 | 3664.406 / 3855 | 323 | 86.125–86.168 | 661,978 | 235,889 |

These dense fixtures show a practical cost: at 2048, four-worker median throughput
is 23.487 ticks/s for heavy growth and 22.657 for mature ecology. The corresponding
p99 intervals are 61.748 ms and 62.494 ms. This is native simulation timing, not a
promised playable frame rate after rendering and host work.

## Separately registered sparse-rest diagnostic

The longer diagnosis was registered at 2026-11-30 16:04:08.056162 UTC, before its
measurements from 16:08:23.557302 through 16:08:42.620358. It uses the same production
inputs and GCC 14.2/O3 options, size 1024 and seed 807, with 4,096 untimed warmup ticks
and 262,144 measured ticks per process. Twelve alternating processes cover three
repeats at one/four requested workers: 3,145,728 actual semantic ticks. Both arms
were identically pinned with `taskset -c 8`; CPU 8 was selected from the allowed set
before measurement. Affinity controls migration, not host contention or isolation.
The original matrix and gate were not replaced.

| Requested workers | Baseline median ticks/s | Candidate median ticks/s | Full measured-time retention | Guest thread-CPU retention |
| --- | ---: | ---: | ---: | ---: |
| 1 | 292874.887 | 270701.007 | 92.429% | 92.430% |
| 4 | 256272.309 | 249344.255 | 97.297% | 97.787% |

All diagnostic physical tuples matched, with zero material visits and zero
observed material workers. The one-worker retention still lies below 95%; the
four-worker diagnostic result does not overrule the original failed group.

Inspection found identical source bodies for `begin_tick`, `finish_tick`,
`gather_active_cores`, `tick_phased` and `tick`. The existing full-cell epoch reset
at tick 256 and every 255 ticks afterward accounts for approximately 25.0–39.4% of
the original 1024 sparse-rest measured time. Its sixteen occurrences in 4,096 ticks
have only 0.39% frequency, so p95/p99 do not describe most reset costs. The longer
runs each contain 1,028 resets and retain large spikes in both binaries, including
roughly 99–122 ms intervals.

Back-to-back clock calibration measured 30 ns median and 31 ns p95/p99 against about
2.3 µs for an ordinary idle tick. Guest thread CPU time tracks batch wall time
closely. Neither timer resolution nor simple descheduling alone explains the
shortfall. A separate concrete layout change is `sizeof(World)` 47,408→47,440 bytes,
consistent with the catalogue-sized `inertial_materials_` array growing 132→161.
No causal contribution from that 32-byte change has been established. The cell
carrier remains eight bytes. No production optimization or protected-pin change
was made during diagnosis; the cause remains unresolved.

## Raw evidence and subsequent hosted result

The original files are retained in the mission workspace under
`/tmp/material-renaissance-001/paired-benchmark` and
`/tmp/material-renaissance-001/sparse-diagnostic-001`. They are not checked into the
repository or represented as publicly downloadable URLs here. The first directory
also retains both executables and their build logs. The build manifest lists 49
baseline and 51 candidate compiler-discovered inputs, including the identical
apparatus. Filenames and hashes below identify the exact evidence summarized.

| Directory | Original filename | SHA256 |
| --- | --- | --- |
| `paired-benchmark` | `performance-attempt1.json` | `0169505501da8f89b9a06074fdbe10b5440a34eb796605c2b43d909f20620a48` |
| `paired-benchmark` | `performance-attempt1.runs.jsonl` | `bba497508fca4b8a1409472a08dcfadf0e03f85ae56517b712cc205794586e4d` |
| `paired-benchmark` | `driver-attempt1.log` | `a761662e15cd99c6bdb3dced91d84f1f21eb10a712816ca4daf40f7ef12011f2` |
| `paired-benchmark` | `build-inputs-attempt1.json` | `d7c47406e1b544f020380c9f5786362bb0d603641ce6b8c6386156104e5c2ba6` |
| `paired-benchmark` | `build-receipt-validation-attempt1.json` | `70a01dcb9c70a7d48541e010de7abe79db06a3908d66fe1a74a6fa3e8c1ce088` |
| `paired-benchmark` | `source-mapping-1ffc410.json` | `d7da76ea8d9f776b325ea15a69c1c7d2ee92273ef120e9d7c664c1cea1dab548` |
| `paired-benchmark` | `publication-refusal-attempt1.json` | `c40f28154da4e944ad2d4f40dcfc488c1ada4816119ba3b435f00e0e0dee6ffc` |
| `sparse-diagnostic-001` | `registration.json` | `8d3623720811a8b1005ad9b25296de67b0695a9f61c7e701d1cb728306a44203` |
| `sparse-diagnostic-001` | `results.json` | `5e66461841bd4267540550a3c7c3867da5b45a60f021eddac937369cfdca6e60` |
| `sparse-diagnostic-001` | `idle-source-comparison.json` | `0dd35e90a6dd317cdd187750f82b1861695bfa0eea46a42c8ba61ef96825c54c` |
| `sparse-diagnostic-001` | `timer-calibration.json` | `7a1998ae05d1d18932b9eab679208ee38ae7bd8c23aa154a3cf4bc8b4adc7eb5` |

The diagnostic's twelve `repeat*-workers*-*.json` files retain their individual
intervals, command order, endpoint CPU observations and hashes indexed by
`results.json`. Its apparatus changes are confined to a larger input tick limit
and outside-loop timing/resource observations; production source is unchanged.

The local result remains HOLD. The hosted campaign will be appended separately
when its complete raw records and source/measurement identities are available.
A later result must not overwrite, relabel or silently average away this attempt.
