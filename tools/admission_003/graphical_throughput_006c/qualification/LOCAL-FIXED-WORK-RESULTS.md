# Source-separated fixed native Step evidence

The independently replayed B/C/C/B experiment establishes equal actual native work and both material-image histories across all five measured populations. It shows improvements in four ordinary populations and an adverse active botanical seed result. It does not establish Mature completion or physical GPU performance.

## Source and method

Untouched application B is `cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f`, tree `907bb921f42375afae6b2b909019b5682c7a3ecc`. Candidate source is `79448d4c779d556b0a97a1b196e611c70b2a8a37`, tree `72b97f6949caaed167e311a8273a68f9bec7fdcf`; its five production file hashes equal the integrated af87 checkpoint. Both use the original worker and Step fixture. The common external additive probe is SHA256 `874cbdd8f7c2141c64d43ca399f09fc4997320b351fba2b8c16c6921c3739107`.

Four fresh local NativeGL llvmpipe processes ran sequentially B,C,C,B. Each completed 847 checks and 160 ordinary Steps: 32 Steps in each of Empty, sparse, Water, dense mixed and the original 2048×1024 botanical seed. Thus there are 640 measured Steps, 20 blocks and 80 actual GPU current/previous endpoint readbacks. The reducer verifies all raw bytes, all acknowledged per-Step material histories, complete counter sequences and initial/final native 64-bit physical hashes. Two ordinary Apply operations normalize both histories before timing. B contains no optional helper resources or selectors; C has all three graphical mechanisms enabled at launch.

## Acknowledgement distributions

Milliseconds; 64 Steps per source/population. p50 is median and p95/p99 are nearest-rank observations. Two process blocks per source are not 64 independent hosts.

| Population | Source | Mean | p50 | p95 | p99 | Worst |
|---|---|---:|---:|---:|---:|---:|
| empty | B | 30.750 | 29.628 | 41.105 | 83.402 | 83.402 |
| empty | C | 26.880 | 24.720 | 35.944 | 67.778 | 67.778 |
| sparse | B | 28.863 | 26.805 | 38.234 | 74.684 | 74.684 |
| sparse | C | 25.645 | 24.931 | 29.976 | 48.701 | 48.701 |
| water | B | 35.432 | 32.376 | 44.971 | 131.813 | 131.813 |
| water | C | 31.246 | 29.926 | 38.119 | 63.886 | 63.886 |
| dense_mixed | B | 40.882 | 34.236 | 59.950 | 201.906 | 201.906 |
| dense_mixed | C | 36.105 | 33.773 | 52.774 | 55.811 | 55.811 |
| original_botanical_seed | B | 62.812 | 54.721 | 101.399 | 226.669 | 226.669 |
| original_botanical_seed | C | 68.180 | 64.266 | 100.277 | 166.144 | 166.144 |

## CPU and memory

CPU is mean seconds for each complete 32-Step block, including intervening observer digests but excluding endpoint GPU readbacks. RSS and Godot static allocations are mean observed values in decimal MB. Procfs CPU includes all software-renderer threads and has 10 ms tick granularity.

| Population | CPU B→C (s) | RSS B→C (MB) | Godot static B→C (MB) |
|---|---:|---:|---:|
| empty | 5.440 → 5.065 | 1168.904 → 1166.914 | 146.552 → 147.317 |
| sparse | 5.455 → 4.900 | 1170.952 → 1169.097 | 148.026 → 149.054 |
| water | 6.040 → 5.650 | 1171.053 → 1169.162 | 150.039 → 151.376 |
| dense_mixed | 7.230 → 6.580 | 1171.079 → 1169.220 | 151.688 → 153.334 |
| original_botanical_seed | 12.865 → 13.875 | 1199.190 → 1197.588 | 166.003 → 167.983 |

## Adverse botanical result and attribution

The active botanical seed acknowledgement mean rises 62.812→68.180 ms (+8.55%) and median 54.721→64.266 ms (+17.44%). Whole-block process CPU rises 12.865→13.875 s (+7.85%). These adverse outcomes remain part of candidate selection. The reported native tick mean also rises 20.929→25.722 ms despite identical counters and physical/image tapes. This overlaps most of the observed acknowledgement difference, but it does not establish a root cause: native wall timing can include descheduling, and GPU execution was not measured.

Observed completed Main processing samples decrease in mean 2.703→1.558 ms, while their median increases 1.334→1.371 ms. The candidate correctly takes the literal emission path for 61 of 64 botanical observations and reuses it only 3 times. Changed botanical emission cannot be suppressed merely because some material cells are unchanged. A mixed result is not converted into a uniform speedup claim.

## Validated native-call timing boundaries

All 640 Steps satisfy `before ≤ request ≤ native-start ≤ native-complete ≤ worker-handoff ≤ observed ≤ after`. The original native-call bracket is therefore inside each measured acknowledgement interval. No missing timestamp is replaced with zero; an incomplete record fails the replay. Native pacing, descheduling and GPU execution are not separately measured.

Means in milliseconds. The first three columns for each arm form disjoint wall intervals. The final column is request-to-start plus complete-to-observation; it is an aggregate, not another additive component.

| Population | Source | Request→native start | Native call bracket | Native complete→observation | Outside native bracket |
|---|---|---:|---:|---:|---:|
| empty | B | 10.3336 | 0.5186 | 19.8976 | 30.2311 |
| empty | C | 11.0432 | 0.4918 | 15.3454 | 26.3886 |
| sparse | B | 11.6929 | 1.0232 | 16.1468 | 27.8397 |
| sparse | C | 8.4809 | 0.9734 | 16.1903 | 24.6713 |
| water | B | 8.8765 | 9.4348 | 17.1206 | 25.9972 |
| water | C | 9.2568 | 8.4593 | 13.5301 | 22.7870 |
| dense_mixed | B | 9.0926 | 12.0777 | 19.7117 | 28.8043 |
| dense_mixed | C | 9.5328 | 12.0068 | 14.5656 | 24.0984 |
| original_botanical_seed | B | 10.5925 | 20.9623 | 31.2574 | 41.8500 |
| original_botanical_seed | C | 10.0840 | 25.7932 | 32.3029 | 42.3869 |

In the botanical population the directly timestamped native bracket rises 20.9623→25.7932 ms, while the remaining acknowledgement interval rises 41.8499→42.3869 ms. This locates the observed wall-time difference more precisely than the reported native timer, but it does not identify its cause. Graphics CPU contention or other descheduling can lengthen a native-call wall bracket. Neither a worker defect nor GPU cost follows from this partition.

## Limits and rejected first tape

The botanical seed advances only 32 native ticks; no 32,768-tick growth, settled census, cutting, recovery, editing, reopening or gallery conclusion follows. Camera 2, 1600×900 root size and eight settling frames are source-controlled protocol, but actual camera/shader uniforms were not separately receipted here. The separate real Main replay receipts those actual identities. Authored TIME remains live; final framebuffer equality is not asserted. Native 64-bit endpoints are owner-provided identities, not retained complete physical state bytes.

Image hashing occurs after each stopped acknowledgement timer and can perturb later cadence. Native/worker timestamps are wall intervals, and overlapping timers must not be added or described as GPU execution. CPU and memory include the instrumentation. Parent execution attests the common local host/session; the individual probe tapes do not carry a host identifier.

The earlier `fixed-steps-02` controlled ABBA tape remains **REFUSED**. Its first nonempty blocks inherited a different previous history from the preceding population, and the v1 observer lacked per-Step image tapes. Equal native hashes/counters did not rescue unequal graphical inputs. Its complete raw observation and byte-authenticated original v1 source are retained. The independent reducer still rejects it after the corrected source experiment passes.

## Recovery and reproducibility

`LOCAL-FIXED-WORK-RESULTS.json` includes all distributions, source/probe hashes, launch/process log identities, full native counter sequences and material-history comparison tapes. Raw results, actual texture bytes, launches, natural process receipts and exact B/C source copies are retained in the parent recovery archive. `REJECTED-FIXED-HISTORY-RESULT.json` records the earlier refusal. `test_fixed_steps.py` adversarially checks missing/reordered Steps, previous-only history changes, every work counter, physical endpoints, generation/ACK timing, nonfinite measurements, raw-file corruption/path reuse and CPU counter rollback.
