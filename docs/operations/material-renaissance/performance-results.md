# Material Renaissance performance results

**Latest campaign 7: HOLD.** One of 12 unchanged median-throughput gates fails: 2048/four-requested-worker sparse rest retains **94.30842382820159%**, below 95%. Coverage and all state checks pass, with zero tail flags and zero observed material workers in the failed resting case. Runtime publication remains blocked. Earlier local failures and campaign 4 tail HOLD remain recorded.

**HOLD: the complete local matrix has two throughput failures and six tail-review
flags.** All registered coverage and state-identity checks completed. The failures
were not caused by missing groups, and they remain failures under the original
thresholds. This first section records local evidence. [Hosted run 3](#hosted-run-3-numeric-gates-pass)
passed every registered numeric and identity gate in a separate environment;
its results and source-bound receipts appear below. Subsequent hosted campaigns
4–6 are recorded separately at the end; campaign 4 retains its tail HOLD and
campaigns 5/6 pass their standalone O2 checks. The local failures remain.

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

The local result remains HOLD. The following hosted result is separately bound
to its source and environment; it does not overwrite, relabel or average away
this attempt. The cause of the local sparse-rest shortfall remains unresolved.

## Hosted run 3: numeric gates pass

**All 12 unchanged-workload throughput gates pass, with zero tail flags.**
The [performance job](https://github.com/techrote/cybersand/actions/runs/46471121778/job/142032940612)
completed successfully and retained the
[original artifact](https://github.com/techrote/cybersand/actions/runs/46471121778/artifacts/15404742682).
An independent arithmetic review and the integrated `publication.verify_performance`
both reproduced its `NUMERIC_GATES_PASS` disposition from all 108 original JSONL
records. The least throughput retention is 96.708%; the largest p95/p99 ratio is
1.080156. Thresholds remain 95% and strictly greater than 1.10, respectively.

| Item | Hosted campaign 3 |
| --- | --- |
| Workflow identity | Run `46471121778`, run number 3, attempt 1; performance job `142032940612` |
| Accepted baseline | `2e8d81dd9510657e537e52a6e9e493e9576bf89c` |
| Compiled candidate | `32ebf5c13f860a185b66c370e9387002185ab4fb` |
| Hardware | Intel Xeon 6975P-C; four logical CPUs; x86_64 |
| OS | Ubuntu 24.04.5 LTS; Linux `7.0.0-1018-aws`; glibc 2.39 |
| Hosted image | `ubuntu-24.04`, image version `20261122.23.1`; runner version `2.338.2`; AWS `us-west-2` |
| Recorded compiler command | `g++-13 -std=c++20 -O2 -pthread`; identical apparatus and accepted/candidate source inputs |
| Backend | Native C++ World, PhasedInPlace, Current/FreeMass Water, default material profile |
| UTC measurement window | 2026-11-30 17:16:03.323520 through 17:32:09.035275 |
| Matrix | 108 processes, 24 groups, three repeats; 512/1024/2048; one/four requested workers; seed 807 |
| Measured semantic work | 156,672 completed ticks; sparse 4,096 per process, other arms 128; warmups 32 or mature 1,024 |
| Artifact identity | `15404742682`, 266,264-byte ZIP; GitHub expiry `2027-02-28T17:14:48Z` |

The compiler patch version was not printed by this job; no patch-level version
is inferred from the runner image. Both build logs are empty because compilation
succeeded without emitted diagnostics. The exact commands are retained in the job
log, while `probe-binaries.sha256` binds the common apparatus and both executables.
The downloaded ZIP digest matches GitHub artifact metadata before extraction.
The workflow times paired processes serially and alternates their order exactly as
registered. These native Linux CPU measurements do not establish rendering,
Windows frame pacing or physical owner hardware acceptance.

### Hosted unchanged comparisons

| Workload | Side | Workers | Baseline ticks/s | Candidate ticks/s | Retention | p95 ratio | p99 ratio | Throughput gate | Tail review |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- | --- |
| sparse_rest | 512 | 1 | 1059763.851 | 1043804.627 | 98.494% | 1.003 | 1.003 | PASS | No flag |
| sparse_rest | 512 | 4 | 990067.898 | 983108.582 | 99.297% | 1.001 | 0.985 | PASS | No flag |
| sparse_rest | 1024 | 1 | 262707.413 | 254059.068 | 96.708% | 1.000 | 0.878 | PASS | No flag |
| sparse_rest | 1024 | 4 | 242210.201 | 240389.793 | 99.248% | 1.021 | 1.068 | PASS | No flag |
| sparse_rest | 2048 | 1 | 59710.624 | 58073.570 | 97.258% | 1.002 | 1.036 | PASS | No flag |
| sparse_rest | 2048 | 4 | 58985.326 | 58238.563 | 98.734% | 0.996 | 1.080 | PASS | No flag |
| active_liquids | 512 | 1 | 121.103 | 123.906 | 102.315% | 0.973 | 0.973 | PASS | No flag |
| active_liquids | 512 | 4 | 248.714 | 245.900 | 98.869% | 1.033 | 1.049 | PASS | No flag |
| active_liquids | 1024 | 1 | 30.405 | 30.886 | 101.581% | 0.986 | 0.990 | PASS | No flag |
| active_liquids | 1024 | 4 | 65.194 | 64.614 | 99.111% | 1.003 | 0.999 | PASS | No flag |
| active_liquids | 2048 | 1 | 7.463 | 7.578 | 101.549% | 0.977 | 0.976 | PASS | No flag |
| active_liquids | 2048 | 4 | 16.319 | 16.280 | 99.763% | 1.003 | 1.005 | PASS | No flag |

All 12 baseline/candidate setup and final tuple comparisons match. All 24 groups
are deterministic across their repeats, and all 12 candidate one/four-worker
pairs match exactly. Original per-process sums, throughput, nearest-rank
p50/p95/p99 and maximum intervals reproduce the report. No interval was removed.

Every hosted sparse-rest measured tick has zero visited material cells and zero
observed pool workers. All active-liquid and new-workload ticks visit material
cells, with the requested one or four workers actually observed. A supplemental
cross-campaign comparison also matches all 108 hosted setup/final tuple digests
and recorded activity/population counters against local attempt 1. This is
fixture-specific evidence across the two recorded compiler/hardware environments.

### Hosted new-workload costs

New arms remain separate costs with no legacy comparator. The final column is
again the largest actual interval across all three processes; other timing columns
are medians of the per-process statistics.

| Candidate workload | Side | Workers | Median ticks/s | p50 ms | p95 ms | p99 ms | Maximum ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| heavy_growth | 512 | 1 | 173.090 | 5.870 | 6.105 | 6.186 | 6.524 |
| heavy_growth | 512 | 4 | 334.196 | 3.019 | 3.207 | 3.279 | 3.337 |
| heavy_growth | 1024 | 1 | 42.701 | 23.732 | 24.531 | 24.617 | 25.122 |
| heavy_growth | 1024 | 4 | 93.252 | 10.872 | 11.271 | 11.711 | 12.204 |
| heavy_growth | 2048 | 1 | 10.307 | 98.406 | 101.721 | 102.161 | 103.602 |
| heavy_growth | 2048 | 4 | 23.606 | 42.927 | 44.140 | 44.819 | 45.605 |
| mature_ecology | 512 | 1 | 166.176 | 6.032 | 6.166 | 6.245 | 6.953 |
| mature_ecology | 512 | 4 | 327.564 | 3.059 | 3.195 | 3.249 | 3.990 |
| mature_ecology | 1024 | 1 | 41.275 | 24.246 | 24.562 | 25.119 | 25.305 |
| mature_ecology | 1024 | 4 | 92.506 | 10.736 | 11.142 | 11.664 | 12.034 |
| mature_ecology | 2048 | 1 | 10.108 | 98.896 | 100.013 | 100.704 | 101.246 |
| mature_ecology | 2048 | 4 | 23.070 | 43.271 | 44.027 | 44.708 | 46.678 |

| Workload | Side | Mean / peak active blocks | Resident chunks | Median process-peak RSS range MiB | Final living cells | Final nano cells |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| heavy_growth | 512 | 233.992 / 256 | 35 | 51.156–51.277 | 41,592 | 14,424 |
| heavy_growth | 1024 | 949.883 / 1024 | 99 | 59.363–59.527 | 166,630 | 57,661 |
| heavy_growth | 2048 | 3828.305 / 4096 | 323 | 88.277–88.402 | 666,301 | 231,566 |
| mature_ecology | 512 | 222.500 / 240 | 35 | 51.199–51.258 | 41,325 | 14,691 |
| mature_ecology | 1024 | 906.812 / 955 | 99 | 59.488–59.523 | 165,555 | 58,736 |
| mature_ecology | 2048 | 3664.406 / 3855 | 323 | 88.348–88.402 | 661,978 | 235,889 |

Activity and terminal populations agree between one/four workers. RSS uses the
same median-of-process-peaks definition as the local table and includes setup and
maturation. At 2048, four-worker heavy growth reaches 23.606 ticks/s and mature
ecology 23.070 ticks/s; their p99 intervals are 44.819 ms and 44.708 ms. These dense
simulation costs remain relevant even though the unchanged-workload gates pass.

### Hosted custody and remaining interpretation

| Retained item | SHA256 |
| --- | --- |
| Original artifact ZIP | `a5257baf95ed6a254ebbcf5f0f9e84796e60850489a23a73d320b1d6d3ead729` |
| `performance.json` | `d596e2e9f9adaad91bc15f8a4540d568694b6f012cc609d4f5b55f3bd9c5ca95` |
| `performance.runs.jsonl` | `9effe6fa9150070d895956edcfe50a8dd0bf1eb44f222b25c8b4ed89f96ec737` |
| `probe-binaries.sha256` | `f3d97c64080e8a3812d8955baf353db7663ce3d65692da77af5419245258b6c3` |
| Baseline executable recorded by job | `2815612f2ae26a5efe6fdd7aafa924c27603fb2dac691929eb674b7330b17404` |
| Candidate executable recorded by job | `9545dd19bda193dfcc6e59d1915a2bfb2746568facde0e90f706ab15de139400` |
| Common native apparatus | `48d2030ae7fc59c85044c38077bad2a6323c85cd3f7c20269f95d92e489692e3` |
| Supplemental independent review | `81dbf8fe3086217075ff92655c8408c62c01ba5237e3da56af96e18a2f791c3a` |
| Supplemental cross-campaign state comparison | `ac00a9fa37df0190c8451601804b6b47d34caa5319093f7e8fbd76782998114d` |

The original artifact retains the two source text files, two build logs, binary
hash manifest and both complete performance files. The mission workspace also
retains the downloaded ZIP, decoded completed job log, artifact metadata, independent
review script and supplemental review receipts under
`/tmp/material-renaissance-001/hosted-performance-run3`. The supplemental receipts
are local review files; the linked GitHub artifact supplies the original evidence.

This result closes the registered numeric and strict-tail checks for hosted
campaign 3 at its exact source. It does not establish why the local GCC 14/O3
AMD run failed or turn that earlier result into a pass. The long local diagnostic
also remains separately recorded. No production optimization, threshold revision
or discarded measurement separates these conclusions. Runtime publication, other
qualification gates and physical owner acceptance retain their own requirements;
the material mission remains Draft/HOLD until the owner accepts it.

## Subsequent hosted campaigns 4–6

**Campaign 6: `NUMERIC_GATES_PASS`; 0 median-throughput failures and 0 strict tail flags.**
Earlier outcomes remain separate: local attempt 1 has two throughput failures
and six tail flags; hosted campaign 3 passes, campaign 4 has two tail flags,
and campaign 5 passes. No record is pooled, discarded or replaced.

**Hosted results cover standalone GCC 13/O2 World probes. They do not qualify
shipped O3/NDEBUG extension throughput, Windows runtime throughput, full
Workbench frame pacing or owner GPU behavior.** The earlier local GCC 14/O3
failure also used standalone probes and remains unresolved.

### Sources and original artifacts

| Campaign | Exact candidate source | Original artifact | UTC measurement window | Disposition |
| --- | --- | --- | --- | --- |
| 4 | `7f5ac45359cc8896d827b2b828497913a2df021f` | [46475835140 / 15405498461](https://github.com/techrote/cybersand/actions/runs/46475835140/artifacts/15405498461) | 2026-11-30T17:41:17.962917+00:00 → 2026-11-30T17:57:04.904364+00:00 | `HOLD_FOR_TAIL_REVIEW` |
| 5 | `4014907d28002c27856d20248e40acdcbf595cb8` | [46481541522 / 15408649588](https://github.com/techrote/cybersand/actions/runs/46481541522/artifacts/15408649588) | 2026-11-30T18:12:33.418760+00:00 → 2026-11-30T18:28:43.213231+00:00 | `NUMERIC_GATES_PASS` |
| 6 | `df087600128c8af038e84cd078b65d66a28f04f2` | [46484050943 / 15410538485](https://github.com/techrote/cybersand/actions/runs/46484050943/artifacts/15410538485) | 2026-11-30T18:26:26.265241+00:00 → 2026-11-30T18:50:37.222097+00:00 | `NUMERIC_GATES_PASS` |

Every campaign retains the accepted baseline `2e8d81dd9510657e537e52a6e9e493e9576bf89c`,
all 108 original rows, 24 groups, three repeats and 156,672 measured semantic
ticks. Sizes, workers, warmups, seed and paired order remain registered. All
source tuple, deterministic-repeat and worker-parity checks pass. Independent
arithmetic and the integrated verifier reproduce every interval sum, throughput,
nearest-rank p50/p95/p99, maximum, summary and gate. No interval was removed.

### Campaigns 4 and 5: all unchanged comparisons

| Workload | Side | Workers | Run 4 retention | Run 4 maximum tail ratio | Run 5 retention | Run 5 maximum tail ratio |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| sparse_rest | 512 | 1 | 98.698% | 1.085260 | 99.515% | 1.005714 |
| sparse_rest | 512 | 4 | 100.885% | **1.125182** | 99.964% | 0.998557 |
| sparse_rest | 1024 | 1 | 100.933% | **1.160782** | 101.043% | 0.997290 |
| sparse_rest | 1024 | 4 | 100.727% | 0.998447 | 100.186% | 1.001556 |
| sparse_rest | 2048 | 1 | 101.874% | 0.999481 | 99.444% | 1.002428 |
| sparse_rest | 2048 | 4 | 103.473% | 0.996363 | 96.131% | 0.997404 |
| active_liquids | 512 | 1 | 101.657% | 0.984815 | 102.201% | 0.979107 |
| active_liquids | 512 | 4 | 99.148% | 1.030544 | 97.870% | 0.995287 |
| active_liquids | 1024 | 1 | 101.788% | 0.980215 | 101.842% | 0.980157 |
| active_liquids | 1024 | 4 | 99.810% | 1.004160 | 99.090% | 1.006279 |
| active_liquids | 2048 | 1 | 102.039% | 0.977028 | 101.781% | 0.982897 |
| active_liquids | 2048 | 4 | 99.627% | 1.000405 | 99.578% | 1.002049 |

Thresholds remain at least 95% median throughput retention and a tail flag
when either p95 or p99 ratio exceeds 1.10. Run 4 flags 512/four-worker sparse
rest at p99 ratio **1.1251819505094616** and 1024/one-worker sparse rest at
**1.1607816249571479**. Their median-run p99 intervals are 0.687→0.773 µs and
2.917→3.386 µs. Those flags remain unresolved. A successful job exit covers
median/identity/coverage gates; the strict tail requirement separately blocks
runtime publication. The independent eligibility-status helper confirms this.

### Campaign 6: complete unchanged comparisons

| Workload | Side | Workers | Baseline ticks/s | Candidate ticks/s | Retention | p95 ratio | p99 ratio | Median gate | Tail review |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- | --- |
| sparse_rest | 512 | 1 | 1164071.898 | 1145646.780 | 98.417% | 1.000000 | 0.986587 | PASS | No flag |
| sparse_rest | 512 | 4 | 1119001.553 | 1121711.135 | 100.242% | 1.000000 | 0.998534 | PASS | No flag |
| sparse_rest | 1024 | 1 | 300826.583 | 303416.240 | 100.861% | 0.995842 | 0.526562 | PASS | No flag |
| sparse_rest | 1024 | 4 | 294436.367 | 297109.543 | 100.908% | 0.996272 | 1.020121 | PASS | No flag |
| sparse_rest | 2048 | 1 | 53280.522 | 52510.133 | 98.554% | 0.998333 | 0.994180 | PASS | No flag |
| sparse_rest | 2048 | 4 | 51450.096 | 53990.545 | 104.938% | 0.942590 | 0.894127 | PASS | No flag |
| active_liquids | 512 | 1 | 80.762 | 81.713 | 101.177% | 0.993772 | 1.006152 | PASS | No flag |
| active_liquids | 512 | 4 | 168.886 | 171.189 | 101.363% | 0.962972 | 0.945730 | PASS | No flag |
| active_liquids | 1024 | 1 | 19.414 | 19.677 | 101.357% | 0.993076 | 0.992243 | PASS | No flag |
| active_liquids | 1024 | 4 | 42.861 | 42.480 | 99.112% | 1.013980 | 1.014607 | PASS | No flag |
| active_liquids | 2048 | 1 | 4.808 | 4.880 | 101.505% | 0.988890 | 0.995087 | PASS | No flag |
| active_liquids | 2048 | 4 | 10.840 | 10.761 | 99.269% | 1.012175 | 1.054652 | PASS | No flag |

### Campaign 6: separately measured new workloads

| Workload | Side | Workers | Median ticks/s | p50 ms | p95 ms | p99 ms | Maximum ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| heavy_growth | 512 | 1 | 121.622 | 8.331 | 8.829 | 8.996 | 9.151 |
| heavy_growth | 512 | 4 | 244.262 | 4.025 | 4.464 | 4.509 | 5.553 |
| heavy_growth | 1024 | 1 | 28.403 | 35.645 | 36.859 | 37.816 | 40.364 |
| heavy_growth | 1024 | 4 | 63.310 | 15.990 | 16.752 | 18.028 | 21.340 |
| heavy_growth | 2048 | 1 | 6.980 | 145.391 | 148.969 | 150.892 | 153.008 |
| heavy_growth | 2048 | 4 | 15.633 | 64.745 | 66.256 | 68.707 | 74.294 |
| mature_ecology | 512 | 1 | 117.905 | 8.484 | 8.870 | 8.975 | 9.730 |
| mature_ecology | 512 | 4 | 239.268 | 4.151 | 4.455 | 4.981 | 5.807 |
| mature_ecology | 1024 | 1 | 27.571 | 36.278 | 36.883 | 38.106 | 38.898 |
| mature_ecology | 1024 | 4 | 60.930 | 16.349 | 16.783 | 18.009 | 20.158 |
| mature_ecology | 2048 | 1 | 6.852 | 145.792 | 148.573 | 149.885 | 167.068 |
| mature_ecology | 2048 | 4 | 15.365 | 65.071 | 66.535 | 68.558 | 69.322 |

| Workload | Side | Mean / peak active blocks | Resident chunks | Median process-peak RSS range MiB | Final living cells | Final nano cells |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| heavy_growth | 512 | 233.992 / 256 | 35 | 51.055–51.152 | 41,592 | 14,424 |
| heavy_growth | 1024 | 949.883 / 1024 | 99 | 59.234–59.398 | 166,630 | 57,661 |
| heavy_growth | 2048 | 3828.305 / 4096 | 323 | 88.219–88.340 | 666,301 | 231,566 |
| mature_ecology | 512 | 222.500 / 240 | 35 | 51.004–51.164 | 41,325 | 14,691 |
| mature_ecology | 1024 | 906.812 / 955 | 99 | 59.336–59.352 | 165,555 | 58,736 |
| mature_ecology | 2048 | 3664.406 / 3855 | 323 | 88.055–88.156 | 661,978 | 235,889 |

Campaign 6 reports `AMD EPYC 7763 64-Core Processor`, 4 logical CPUs, `Linux-7.0.0-1020-azure-x86_64-with-glibc2.39`.
Compiler: `g++-13 -std=c++20 -O2 -pthread; identical apparatus and accepted/candidate sources`; patch version was not printed.
The backend is native World/PhasedInPlace, Current/FreeMass Water and default
material profiles, with explicit one/four workers and `parallel_job_threshold=1`.
Maximum timing is the largest actual tick across repeats; other statistics are
medians of per-process values. RSS is the median of process peaks including
setup/maturation, with its range spanning one/four workers. New workloads have
no invented legacy comparator. All additional raw counters remain retained.

### Custody, repeated measurements and build-mode limits

| Campaign | Original file | SHA256 |
| --- | --- | --- |
| 4 | `Artifact ZIP` | `67566cef2043f7f3a154f97b00767e1ea7c54cf7bcda116b43e27011e64fe9a6` |
| 4 | `performance.json` | `9e4d4dc949bbd762d875dd90f7a91262ff08420cc2e656fa83a18846711562db` |
| 4 | `performance.runs.jsonl` | `1992f100bed4320949e3196e517387efe92d8326431fd9d32f358f4716db9791` |
| 5 | `Artifact ZIP` | `875e9f38fdca8e957f8319c15eb94962de0b9bdf5ab6885566b1c4d829d4214b` |
| 5 | `performance.json` | `7b2a2ba89e5338d011800c2d81464b099bdc12197125567ad0fd7886f2ecec5d` |
| 5 | `performance.runs.jsonl` | `231b53010ffdbc497d74fc72985d747b3bc27e228920c28d8881a33709ff47b4` |
| 6 | `Artifact ZIP` | `094bdd77d196a82ed3bedf2e16715dba4eae418127e4bd395fde79d82f68d975` |
| 6 | `performance.json` | `e585b525f8ef92b64fb471e88d8d471cecebd04a682f1e2411fb42628bfc10ae` |
| 6 | `performance.runs.jsonl` | `e1e105064ce02c79ad91a84d52854d54fb66e2a45c7093c7ffd7641b14a2cbfa` |

Both executable hashes are identical across campaigns 4–6:

- Baseline: `2815612f2ae26a5efe6fdd7aafa924c27603fb2dac691929eb674b7330b17404`.
- Candidate: `9545dd19bda193dfcc6e59d1915a2bfb2746568facde0e90f706ab15de139400`.

Each campaign retains its own source, runner and outcome. Identical binaries
and state do not establish why timing outcomes differ. Campaign 5 corrected
Windows checkout line endings; campaign 6 passes the four Renaissance scene
names explicitly to the exact seven-frame validator. These delivery changes
did not alter production laws, benchmark inputs, thresholds or failure records.

Shipped Linux builds use `-O3 -DNDEBUG -fPIC -shared -pthread -fno-math-errno`;
Windows builds use `-O3 -DNDEBUG -DWINDOWS_ENABLED` plus shared/link options.
The standalone probes do not load either extension. O2 was already selected in
local delivery commit `4bb695fc00f0631c0111cc48aa17a3e5d1283a74` at 14:54:34 UTC
and [public source 9c7a8743](https://github.com/techrote/cybersand/blob/9c7a8743b9ac33cd1b11d2c5e83f9da49954ad55/.github/workflows/material-renaissance.yml)
at 15:09:44 UTC. [GitHub PR run 46447104348](https://github.com/techrote/cybersand/actions/runs/46447104348)
references that source at 15:09:53 UTC, before local O3 measurements began at
15:27:52.530497 UTC. O2 was not selected in response to the local failures.

The long local diagnostic measured existing epoch-reset cost. It did not
establish the cause of the candidate throughput shortfall. No cause is assigned
to host noise or memory layout. Shipped-runtime performance and physical owner
acceptance remain open beyond this standalone comparison.

Each `hosted-performance-runN` workspace directory retains the original ZIP,
decoded completed log, GitHub metadata, independent review and source/cross-run
receipts. Original hosted artifacts are linked above; supplemental reviews are
local evidence. No source lease was changed to prepare this appendix.

## Campaign 7: current unchanged-workload throughput failure

**HOLD: the complete campaign fails the original 95% median-throughput gate. Runtime publication remains blocked.** The failed comparison is `sparse_rest`, 2048×2048, four requested workers: median baseline **52,946.3013854 semantic ticks/s**, candidate **49,932.8223119 ticks/s**, retention **94.30842382820159%**. The other 11 median gates pass. There are no strict tail flags, and every source-state, deterministic-repeat and worker-parity check passes. The cause remains unresolved.

### Source, runner and completed coverage

| Item | Campaign 7 |
| --- | --- |
| Candidate | `41da04299612101cebc5df9787a697329177d653` |
| Accepted baseline | `2e8d81dd9510657e537e52a6e9e493e9576bf89c` |
| Workflow | [Run 46491451278](https://github.com/techrote/cybersand/actions/runs/46491451278), number 7, attempt 1; performance job `142104821357` |
| Original evidence | [Artifact 15412869458](https://github.com/techrote/cybersand/actions/runs/46491451278/artifacts/15412869458); 268,785-byte ZIP; expiry `2027-02-28T19:05:50Z` |
| UTC measurement window | 2026-11-30 19:07:03.530869 through 19:23:15.128989 |
| Hardware and OS | Intel Xeon 6975P-C, four logical CPUs, x86_64; Linux `7.0.0-1018-aws`, glibc 2.39 |
| Recorded compiler command | `g++-13 -std=c++20 -O2 -pthread`; compiler patch version not printed |
| Coverage | All 108 processes, 24 groups and 156,672 measured semantic ticks, with the original repeats, sizes, workers, warmups, seed and paired order |

The report disposition is named `GATE_FAILURE_OR_INCOMPLETE_COVERAGE`, but this campaign has **complete coverage**. Its failure is numeric. The independent raw review reproduces every interval sum, throughput, percentile, maximum, summary and gate. The integrated verifier rejects it with `Registered 5 percent throughput or exact identity gate failed`; the eligibility-status reduction returns `HOLD_PERFORMANCE_GATE` and `runtime_publication_eligible: false`.

### All unchanged comparisons

| Workload | Side | Workers | Baseline ticks/s | Candidate ticks/s | Retention | p95 ratio | p99 ratio | Median gate | Tail review |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- | --- |
| sparse_rest | 512 | 1 | 1059445.333 | 1055926.465 | 99.668% | 1.001447 | 0.979196 | PASS | No flag |
| sparse_rest | 512 | 4 | 965719.094 | 979261.227 | 101.402% | 0.995683 | 0.975278 | PASS | No flag |
| sparse_rest | 1024 | 1 | 259963.204 | 259560.110 | 99.845% | 1.000379 | 0.990865 | PASS | No flag |
| sparse_rest | 1024 | 4 | 244021.023 | 243493.301 | 99.784% | 0.991271 | 0.892729 | PASS | No flag |
| sparse_rest | 2048 | 1 | 53955.383 | 53034.087 | 98.292% | 0.999662 | 1.002519 | PASS | No flag |
| sparse_rest | 2048 | 4 | 52946.301 | 49932.822 | 94.308% | 0.995781 | 1.026490 | **FAIL** | No flag |
| active_liquids | 512 | 1 | 121.384 | 123.512 | 101.753% | 0.983462 | 0.982385 | PASS | No flag |
| active_liquids | 512 | 4 | 246.626 | 245.606 | 99.586% | 0.958656 | 1.000413 | PASS | No flag |
| active_liquids | 1024 | 1 | 29.806 | 30.340 | 101.793% | 0.981323 | 0.986168 | PASS | No flag |
| active_liquids | 1024 | 4 | 64.663 | 64.352 | 99.520% | 1.007706 | 1.011407 | PASS | No flag |
| active_liquids | 2048 | 1 | 7.413 | 7.586 | 102.341% | 0.976138 | 0.974019 | PASS | No flag |
| active_liquids | 2048 | 4 | 16.244 | 16.221 | 99.861% | 0.999425 | 1.001392 | PASS | No flag |

The failed row has p95 ratio **0.9957809467555481** and p99 ratio **1.0264900662251655**, both below the unchanged 1.10 strict-tail trigger. Throughput uses the sum of every measured interval in each process before taking the median across processes; it is not the inverse of a median tick interval. Passing percentile checks do not cancel the failed throughput gate. All original intervals remain included.

Every sparse-rest measured tick has zero material-cell visits and **zero observed material workers**. Four is the requested worker configuration for the failed comparison. Active workload rows execute material work with their requested one or four workers observed. These are semantic simulation tick rates; they are not application FPS.

### Separately measured new-workload costs

| Workload | Side | Workers | Median ticks/s | p50 ms | p95 ms | p99 ms | Maximum ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| heavy_growth | 512 | 1 | 171.617 | 5.934 | 6.172 | 6.209 | 6.745 |
| heavy_growth | 512 | 4 | 330.898 | 3.039 | 3.230 | 3.273 | 3.898 |
| heavy_growth | 1024 | 1 | 42.383 | 23.992 | 24.716 | 24.832 | 25.321 |
| heavy_growth | 1024 | 4 | 93.232 | 10.807 | 11.626 | 11.761 | 12.267 |
| heavy_growth | 2048 | 1 | 10.252 | 99.098 | 101.734 | 102.119 | 103.162 |
| heavy_growth | 2048 | 4 | 23.323 | 43.395 | 44.694 | 45.192 | 46.694 |
| mature_ecology | 512 | 1 | 165.915 | 6.029 | 6.146 | 6.220 | 6.607 |
| mature_ecology | 512 | 4 | 354.169 | 2.811 | 2.912 | 3.000 | 4.520 |
| mature_ecology | 1024 | 1 | 40.864 | 24.498 | 24.842 | 24.929 | 24.996 |
| mature_ecology | 1024 | 4 | 91.421 | 10.909 | 11.097 | 11.891 | 14.028 |
| mature_ecology | 2048 | 1 | 10.055 | 99.506 | 100.660 | 100.916 | 101.547 |
| mature_ecology | 2048 | 4 | 23.288 | 42.912 | 43.470 | 44.509 | 45.102 |

| Workload | Side | Mean / peak active blocks | Resident chunks | Median process-peak RSS range MiB | Final living cells | Final nano cells |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| heavy_growth | 512 | 233.992 / 256 | 35 | 51.145–51.156 | 41,592 | 14,424 |
| heavy_growth | 1024 | 949.883 / 1024 | 99 | 59.469–59.504 | 166,630 | 57,661 |
| heavy_growth | 2048 | 3828.305 / 4096 | 323 | 88.211–88.289 | 666,301 | 231,566 |
| mature_ecology | 512 | 222.500 / 240 | 35 | 51.121–51.172 | 41,325 | 14,691 |
| mature_ecology | 1024 | 906.812 / 955 | 99 | 59.523–59.531 | 165,555 | 58,736 |
| mature_ecology | 2048 | 3664.406 / 3855 | 323 | 88.191–88.258 | 661,978 | 235,889 |

Maximum timing is the largest actual tick across all repeats; other timing columns are medians of per-process statistics. RSS is the median of process peaks including setup/maturation, with the range spanning one/four-worker configurations. New workloads have no invented legacy comparator. The original artifact retains all scheduled-core, visit/move, population and individual-interval counters.

All 108 state/activity/population records match campaign 6. Both probe executable hashes and their complete manifest remain identical to campaigns 3–6. Earlier passes remain their own observations and do not replace this source-qualified failure. The original local O3 failures and campaign 4 tail HOLD remain unchanged.

### Original evidence and interpretation limits

| Item | SHA256 |
| --- | --- |
| `Original ZIP` | `eb6606ea62ab239abeac06448690164dbdaf766d352a3b0f732d2a4a96f35af5` |
| `performance.json` | `06b6c6ea54f8fe1b5718ac0311f4cffb9120a68451e170f88fd0eaa4529b0bca` |
| `performance.runs.jsonl` | `fbb7cd221470c45b96d1e78dcb4b58b736c763e57ba975f2bd2536178b22893a` |
| `probe-binaries.sha256` | `f3d97c64080e8a3812d8955baf353db7663ce3d65692da77af5419245258b6c3` |
| `Independent raw review` | `00800f3bc19c32cb92fc395daa212fc54dab1266a872332e2509848edb9630a4` |

This is a standalone GCC 13/O2 World comparison: PhasedInPlace, Current/FreeMass Water, default material profiles, one/four requested workers and `parallel_job_threshold=1`. Shipped Linux/Windows extensions use O3/NDEBUG, with additional `-fno-math-errno` on Linux. These probes do not qualify shipped-extension throughput, Windows runtime throughput, full Workbench frame pacing or owner GPU behavior. The prospective O2 chronology remains recorded above.

The local diagnostic observed existing epoch-reset cost. It did not establish the cause of a candidate throughput shortfall. No cause is assigned to host noise or memory layout. No rerun, changed threshold, removed outlier, pooled estimate or substituted earlier result was used to clear campaign 7. Functional Windows/package qualification is separate from the failed performance gate and cannot promote it to a pass.

Original ZIP, complete raw report and JSONL, decoded completed job log, GitHub metadata and independent reductions remain in `/tmp/material-renaissance-001/hosted-performance-run7`. No leased repository source was edited to prepare this appendix.
