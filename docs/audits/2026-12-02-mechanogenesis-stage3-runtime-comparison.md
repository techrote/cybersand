---
title: Stage 3 source-bound Genesis and Mechanogenesis runtime comparison
status: Current
document-kind: audit
scope: Historical stage 3 predecessor measurement; later braking correction requires final-source comparison
last-reviewed: 2026-12-02
related-documents: [../operations/pixeltanks-runtime-comparison.md, 2026-12-02-mechanogenesis-runtime-comparison-development.md, 2026-12-02-mechanogenesis-frame-restoration.md]
---

# Stage 3 source-bound Genesis and Mechanogenesis runtime comparison

This record preserves the completed paired runtime comparison for the
**stage 3 predecessor** at published `ba30caa8`. A subsequent hosted braking
failure requires a bounded braking correction and a fresh comparison against
the eventual final runtime; the present receipts are not relabelled as that
later candidate. All results below remain bound to their stated source. Its [current apparatus guide](../operations/pixeltanks-runtime-comparison.md)
defines the reproducible observer and admission rules. The comparison calls each
generation's actual ordinary runtime using the same committed external observer.
It includes changed mechanics and native terrain work; it is not a new locomotion
architecture competition or an equal-distance benchmark.

## Qualified identities and scope

| Input | Exact identity |
| --- | --- |
| Original Genesis project | `0d33fd5cf9f9712f3e9b56de972a3df4680d7bb8` |
| Measured local Mechanogenesis project | `a69af45c66161fcd50084a2e2f8120fbb6b99e01` |
| Published equivalent Mechanogenesis project | `ba30caa8ef3dabe0792f20afed63d0058f63e6b2` |
| Independently verified identical local/published Git tree | `8cc982b987c4b85d83c06600242b8fe28fd895c5` |
| Genesis native producer source | `0d33fd5cf9f9712f3e9b56de972a3df4680d7bb8` |
| Mechanogenesis native producer source | `de91b6a1fcf1630e8168ed3e2f3a05414c1018bd` |
| Genesis Linux native SHA-256 | `a80f331cb444e6d4df1d66e6d26e4f18317fa1584894f4e7c3e22fb4db672a18` |
| Mechanogenesis Linux native SHA-256 | `b0f1f62a1046dd5d734cdfda0adcea133d5f2e564f491b4b25cfca4521a3c304` |
| Shared repaired Rapier Linux SHA-256 | `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a` |
| Pinned engine | `4.7.stable.official.5b4e0cb0f` |
| Engine executable SHA-256 | `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75` |
| Python observer SHA-256 | `3bfb025c828f0dbf6230881ff1e86f591048d58a2a8303147bc3af7b28d5ca26` |
| Unchanged neutral GDScript observer SHA-256 | `aa403e43bee7ed0365f4237d0f5df90a61d9e2ec15af57cd2e7972dcffecc737` |

All 119 baseline and 136 candidate native input hashes matched their retained
hosted producer receipts, including the complete candidate terramechanics source
inventory. Both native candidates were built with GCC 13.3. The runtime source,
installed binary, engine and observer inventories remained unchanged across each
campaign. The native build commit is preserved separately from the later product
GDScript commit; no earlier application qualification is reused for that later
source. The selected repaired addon is Godot Rapier 0.35.2 with Rapier2D 0.35.1.

This was a Linux headless CPU comparison on the shared hosted AMD EPYC environment
with nine exposed logical CPUs and one native worker per process. It does not
measure the owner's Ryzen 5 5600X, TITAN RTX, renderer FPS, GPU cost or Windows
application performance. Those qualifications remain separate.

## Workload and timing contract

The complete matrix contains three common scenarios, one/two/four real Scout
machines and idle/drive/loaded-drive controls: 27 matched pairs and 54 fresh
processes. Flat and the legacy proving course use 1024 × 512 worlds. The original
Traverse uses 8192 × 1024. Initial material fingerprints and authored spawn
positions match between paired generations. State and temperature use authored
defaults; the fingerprint is explicitly a material-ID comparison.

Each process settles for 180 turns, warms up for 30 and measures 600 turns. It
verifies one completed native tick, one direct Rapier step and one coupled
semantic turn on every call, then retires all admitted bodies. Measured wall
progress includes the same 512 × 288 cropped presentation update every fourth
turn and periodic scene-loop service. The full-call timer surrounds the entire
`runtime.step` invocation, including its observation/history work. The original
Genesis internal `step_ms` ends earlier and is excluded from paired full-call
ratios.

Loaded cases use two actual authored mass units per machine, with the resulting
chassis mass and inertia recorded. These cases establish load-sensitive driving
work, not an excavation cargo lifecycle. One machine is controlled at drive
0.65; unattended machines remain real physical participants. Pump, Unweight,
manual braking at ledges and recovery controls are not exercised by this timed
input sequence. The selected current mechanism remains finite virtual traction,
not a physically simulated continuous track belt.

The report retains native cellular time, the direct Rapier `space_step` timer,
material processing, collider maintenance, locomotion, machinery and contact
projection separately. The contact-projection stage includes adapter admission
and the native soil transaction; it is not a solver-only soil timer. Focused
native terramechanics cost and bounded-work measurements remain separate component
evidence. Missing legacy stage fields remain absent rather than zero-filled.

## Concurrent campaign and reserved repeat

The initial full matrix, `compare-final-source`, passed its source and execution
checks but overlapped other mission work. Alpha's final optional continuation
ended at approximately 03:26:30 UTC; root also retained graphical and journey
qualification activity around the campaign intake. The entire first matrix,
including its tails, is retained as a concurrent-host observation.

The principal then reserved local simulation CPU time across all four agents for
one complete repeat, `compare-final-isolated`. The reservation began at
**2026-12-02 03:35:18 UTC**. During this window the team avoided additional Godot,
native-test and screenshot workloads and continued source/evidence work. This is
a team quiet window, not proof of exclusive physical-host allocation. Its end,
process-name inventory, affinity, load averages and shared-host qualification are
retained in `compare-final-isolated-quiet-window.json`.

The reserved matrix completed **54/54 processes and 27/27 comparable pairs**. It
performed **43,740 native ticks, 43,740 direct Rapier steps and 43,740 coupled
semantic turns**, of which 32,400 per owner were measured. All 126 admitted
chassis bodies retired. The concurrent matrix independently completed the same
counts. The four additional worker-scaling processes below bring the complete
campaign to **90,720 actual turns per owner, 67,200 measured turns per owner and
262 retired bodies**. Both imports and every post-run source/runtime/observer
guard passed in all three campaigns.

### Primary reserved measurements

Full-call distributions below are milliseconds. A positive median change means
more wall time per completed coupled call. All 27 pairs are retained, including
improvements, regressions and long tails; these are observed hosted results, not
guaranteed hardware performance.

| Common workload | Genesis median / p95 / p99 | Mechanogenesis median / p95 / p99 | Median change |
| --- | ---: | ---: | ---: |
| flat-1-idle | 1.593 / 4.564 / 7.380 | 1.895 / 3.969 / 6.170 | +19.0% |
| flat-1-drive | 1.332 / 3.825 / 6.958 | 1.897 / 4.587 / 8.525 | +42.4% |
| flat-1-loaded drive | 1.448 / 3.762 / 10.208 | 1.832 / 3.967 / 5.597 | +26.5% |
| flat-2-idle | 1.739 / 3.103 / 3.929 | 2.872 / 5.091 / 9.506 | +65.2% |
| flat-2-drive | 2.006 / 4.191 / 8.013 | 3.039 / 4.920 / 7.501 | +51.5% |
| flat-2-loaded drive | 1.582 / 2.145 / 2.640 | 2.279 / 3.821 / 5.294 | +44.0% |
| flat-4-idle | 2.566 / 4.662 / 6.969 | 4.598 / 7.302 / 8.761 | +79.2% |
| flat-4-drive | 2.170 / 3.294 / 19.035 | 4.114 / 6.788 / 32.979 | +89.6% |
| flat-4-loaded drive | 2.381 / 3.874 / 9.870 | 5.437 / 7.126 / 10.363 | +128.3% |
| proving-1-idle | 1.000 / 1.332 / 1.550 | 1.353 / 1.598 / 7.886 | +35.4% |
| proving-1-drive | 1.051 / 1.498 / 1.867 | 1.876 / 2.547 / 3.824 | +78.4% |
| proving-1-loaded drive | 1.340 / 1.917 / 4.651 | 1.571 / 2.627 / 5.347 | +17.2% |
| proving-2-idle | 1.366 / 2.146 / 3.370 | 2.251 / 3.049 / 5.517 | +64.8% |
| proving-2-drive | 1.815 / 2.832 / 8.960 | 2.258 / 4.328 / 9.654 | +24.4% |
| proving-2-loaded drive | 1.462 / 2.539 / 16.498 | 2.488 / 3.867 / 6.255 | +70.1% |
| proving-4-idle | 2.194 / 3.124 / 3.551 | 3.769 / 5.849 / 7.612 | +71.7% |
| proving-4-drive | 2.949 / 8.563 / 12.648 | 6.299 / 20.054 / 39.534 | +113.6% |
| proving-4-loaded drive | 3.032 / 5.709 / 11.179 | 5.176 / 15.297 / 19.638 | +70.7% |
| traverse-1-idle | 16.519 / 33.746 / 50.843 | 17.896 / 31.352 / 45.062 | +8.3% |
| traverse-1-drive | 25.860 / 58.872 / 77.309 | 17.776 / 31.033 / 77.838 | -31.3% |
| traverse-1-loaded drive | 21.962 / 32.581 / 51.823 | 35.693 / 74.259 / 104.559 | +62.5% |
| traverse-2-idle | 27.578 / 53.552 / 66.949 | 24.362 / 46.401 / 102.401 | -11.7% |
| traverse-2-drive | 23.126 / 48.398 / 79.610 | 20.826 / 42.405 / 146.232 | -9.9% |
| traverse-2-loaded drive | 15.877 / 26.569 / 68.649 | 23.496 / 36.267 / 107.974 | +48.0% |
| traverse-4-idle | 22.694 / 29.900 / 49.830 | 20.663 / 30.810 / 47.230 | -8.9% |
| traverse-4-drive | 25.581 / 46.334 / 54.556 | 23.849 / 32.453 / 53.404 | -6.8% |
| traverse-4-loaded drive | 21.818 / 41.121 / 50.246 | 28.954 / 56.321 / 72.333 | +32.7% |

Compact reserved Mechanogenesis workloads sustained 107–583 completed coupled
steps per wall second across the tested input/fleet combinations. The 8192 × 1024
Traverse workloads sustained 24.4–48.1 with one native worker. These rates include
the scheduled crop and observer work and agree with independently observed
native and Rapier completion counts. They are not renderer FPS.

The larger canvas is principally native cellular work in these cases. For the
loaded one/four-machine current cases, native median costs were 27.85/19.59 ms,
while median collider maintenance was 0.003 ms. Direct Rapier median costs were
2.046/0.413 ms respectively; the outlying one-machine result prevents a blanket
claim that solver time is always below a millisecond. In compact four-machine
cases the selected locomotion and native-contact submission add visible work
over the original sampled model. Stage distributions remain in the raw receipts;
nested material/projection stages must not be summed as independent exclusive
costs.

Cold configuration and settled operation are reported separately. For the large
canvas, reserved configuration ranged 318–1,093 ms for Genesis and 275–669 ms for
Mechanogenesis. Sampled measured process RSS was 351.7–353.7 MiB and
360.8–361.8 MiB respectively. RSS includes native and Rapier memory, is sampled
every 50 ms and can miss short peaks; Godot static allocator memory is a separate
field. These cold and memory ranges include all nine large-canvas workloads,
not just the loaded cases.

### Narrow four-worker extension

The measured native-stage cost justified one additional comparison using four
native workers, limited to loaded Traverse with one/four machines. It used the
same 180/30/600 turns, fixed source, unchanged observer and team CPU reservation.
Every process completed 810 actual turns and retired its bodies. The reservation
ended at **03:47:30 UTC** after all guards passed. No product default changed;
the runtime default remains one worker, with four available as a selected
configuration.

| Generation / fleet | Workers 1 full median / p95 / p99 ms | Workers 4 full median / p95 / p99 ms | Coupled steps/s, 1 → 4 |
| --- | ---: | ---: | ---: |
| genesis / 1.0 | 21.962 / 32.581 / 51.823 | 16.919 / 26.674 / 81.860 | 42.33 → 51.56 |
| mechanogenesis / 1.0 | 35.693 / 74.259 / 104.559 | 18.338 / 27.308 / 41.872 | 24.42 → 49.49 |
| mechanogenesis / 4.0 | 28.954 / 56.321 / 72.333 | 24.604 / 41.715 / 80.197 | 30.60 → 35.38 |
| genesis / 4.0 | 21.818 / 41.121 / 50.246 | 21.198 / 36.067 / 56.308 | 40.93 → 42.12 |

In the current one-machine case, four workers reduced native median time from
27.85 to 13.18 ms and approximately doubled completed progress. In the current
four-machine case, native median time fell from 19.59 to 13.40 ms, while full
coupled progress improved by about 15.6%. The smaller full-runtime improvement
reflects work outside the cellular stage and retained timing variability. This
supports trying the four-worker setting on large worlds; it does not establish
a universal worker count or the owner machine’s result.

For all 54 repeated cases, the retained per-turn position-x, speed-x, contact
count, active-native-block count, soil relocation/examination/history sequences,
final populations and motion summaries were **exactly identical** between the
concurrent and reserved campaigns. The same compared fields were also exactly
identical for all four worker-scaling cases. Thus the measured improvement did
not come from omitted turns or changed observed physical work. This is a
comparison of the specified observables, not an assertion that every cell tuple
or opaque solver cache was serialized and compared after every turn.

### Retained concurrent measurements

The first matrix is preserved in full below. Its different timings despite
identical retained physical traces show why the team quiet window cannot be
promoted to dedicated-hardware isolation. External host variation and correlated
within-process samples remain limitations; results are not pooled selectively
to discard slower observations.

| Common workload | Genesis median / p95 / p99 ms | Mechanogenesis median / p95 / p99 ms | Median change |
| --- | ---: | ---: | ---: |
| flat-1-idle | 1.131 / 1.570 / 2.919 | 1.432 / 2.020 / 4.285 | +26.7% |
| flat-1-drive | 1.036 / 1.400 / 3.129 | 1.685 / 2.891 / 6.870 | +62.6% |
| flat-1-loaded drive | 1.152 / 1.798 / 9.097 | 1.462 / 1.976 / 2.307 | +26.9% |
| flat-2-idle | 1.621 / 2.201 / 13.677 | 2.515 / 3.124 / 5.519 | +55.2% |
| flat-2-drive | 1.704 / 3.218 / 4.339 | 2.786 / 3.917 / 8.152 | +63.5% |
| flat-2-loaded drive | 1.837 / 2.478 / 4.047 | 2.634 / 4.255 / 7.938 | +43.4% |
| flat-4-idle | 2.290 / 3.531 / 6.638 | 3.942 / 5.311 / 7.609 | +72.1% |
| flat-4-drive | 2.147 / 3.161 / 4.622 | 4.848 / 6.673 / 8.710 | +125.8% |
| flat-4-loaded drive | 2.168 / 3.445 / 5.007 | 4.685 / 7.260 / 10.694 | +116.1% |
| proving-1-idle | 1.246 / 2.322 / 4.328 | 1.571 / 1.977 / 2.754 | +26.0% |
| proving-1-drive | 1.024 / 1.410 / 2.470 | 1.522 / 2.080 / 2.636 | +48.6% |
| proving-1-loaded drive | 1.002 / 1.411 / 2.630 | 1.504 / 2.277 / 5.466 | +50.2% |
| proving-2-idle | 1.330 / 3.119 / 5.376 | 2.274 / 3.129 / 6.536 | +71.0% |
| proving-2-drive | 1.364 / 1.756 / 3.483 | 3.211 / 13.969 / 18.711 | +135.4% |
| proving-2-loaded drive | 1.346 / 1.698 / 2.581 | 2.374 / 3.323 / 6.654 | +76.4% |
| proving-4-idle | 2.170 / 3.295 / 4.916 | 3.617 / 5.323 / 7.420 | +66.7% |
| proving-4-drive | 2.173 / 3.289 / 6.277 | 5.038 / 6.070 / 8.328 | +131.9% |
| proving-4-loaded drive | 2.255 / 3.144 / 6.873 | 3.944 / 6.611 / 10.079 | +74.8% |
| traverse-1-idle | 21.603 / 25.826 / 32.889 | 17.065 / 27.268 / 39.116 | -21.0% |
| traverse-1-drive | 22.431 / 35.537 / 61.970 | 15.014 / 26.580 / 33.782 | -33.1% |
| traverse-1-loaded drive | 22.404 / 30.207 / 63.158 | 23.410 / 33.463 / 57.517 | +4.5% |
| traverse-2-idle | 24.010 / 38.904 / 62.709 | 25.469 / 37.360 / 86.616 | +6.1% |
| traverse-2-drive | 24.376 / 52.345 / 111.577 | 25.635 / 44.407 / 67.622 | +5.2% |
| traverse-2-loaded drive | 21.553 / 34.412 / 56.216 | 27.834 / 59.626 / 122.193 | +29.1% |
| traverse-4-idle | 24.035 / 37.829 / 84.258 | 26.560 / 40.898 / 53.493 | +10.5% |
| traverse-4-drive | 21.459 / 30.318 / 81.072 | 26.062 / 62.682 / 103.720 | +21.4% |
| traverse-4-loaded drive | 23.616 / 33.571 / 50.856 | 24.184 / 33.883 / 42.291 | +2.4% |

## Physical outcomes retained separately from throughput

The loaded two/four-machine proving cases stalled in both generations. The
primary ended at x213.54/214.98 for Genesis/current, with the first unattended
peer at x253.60/254.20. Each hull is 40 cells long. The current primary still
reported three supporting contacts and its finite 244.44 drive force. This
preserves an actual traffic/load interaction, not a claim of disappearing native
traction. The unselected machine remains a physical obstacle rather than being
removed for the benchmark.

The current single-machine loaded proving case travelled 290.59 cells, compared
with 218.84 for Genesis, but ended at x380.54 with pitch 1.6803 radians and zero
support contacts, normal load and traction. The legacy source course contains
seven 24-cell treads rising four cells each from x180, ending at x348 with a
28-cell drop. The drop is a plausible source-based explanation for the tipped
endpoint; intervening orientations were not sampled, so this causal explanation
remains an inference. The faster current machine and slower Genesis machine
reached different parts of the course in the fixed-duration window. The current
positive distance is not presented as controlled full-course traversal.

The loaded Traverse cases retain a further mechanical difference: Genesis
advanced 295.81 cells for each tested population, while the current one/two/four
machine cases advanced 141.64/169.23/195.12. The current mechanism also moved
actual native soil; these are changed-generation workloads, not equal-distance
traction laws. All remained in positive motion during their last sixty turns.

Across all 27 reserved current cases, the native receipts recorded **9,046
conservative relocations** during measurement. Observed per-turn maxima were
14 relocated cells and 16,652 examinations, within the configured shared limits
of 48 and 24,576. Maximum retained history was 480 columns; reported fixed
history storage remained 1,507,328 bytes. This full-runtime observation supports
bounded work, while full tuple conservation and deterministic native ownership
remain separately qualified by the component and combined material witnesses.

**Loaded Traverse soil diagnostics remain incomplete.** All 600 measured turns
in each loaded Traverse population recorded `work_limited` and
`metrics_complete=false`. The native flag covers outstanding requested work,
blocked transfers, depth or local budget limits; it is not synonymous with
exhausting the shared global examination or move cap. Actual witnessed material
moves continue within the budgets. The report retains these flags instead of
claiming a completely evaluated soil bearing solution. Native pressure/support
receipts remain authored model diagnostics; the struts respond to native geometry
and material observations without applying a second native force reaction.


Positive timing completion cannot establish successful route clearance or stable
operation. The paired receipt retains the traffic stalls, loss of contact,
final body poses and declared traversal warnings. The new Expedition/Quarry work
and asynchronous file-continuation qualifications are separate application
fixtures; this common-generation comparison does not replace them.

## Reproduction and evidence custody

The frozen project used its own committed observer with both exact native
producer receipts. No development-unqualified exception or import skip was used.
The full command was:

```sh
python3 tools/pixeltanks/compare_runtime.py \
  --godot /path/to/pinned/Godot \
  --baseline /path/to/genesis-0d33fd5 \
  --candidate /path/to/mechanogenesis-ba30caa \
  --baseline-receipt /path/to/genesis/actor-candidate.json \
  --candidate-receipt /path/to/mechanogenesis/actor-candidate.json \
  --output /path/to/new-comparison-directory \
  --steps 600 --settle-steps 180 --warmup-steps 30 \
  --workers 1 --crop-every 4 --timeout 900
```

All three campaigns retain their complete per-turn timing series, independent counters,
configuration, process logs, source inventories, exact producer receipts and
lifecycle observations. The publication map independently confirms local and
published Git-tree equality without changing the recorded measured revision.
The separate preflight and development evidence retains compiler/restore failures,
source-drift refusal and the earlier unqualified developer-native runs.

The retained archive is `mechanogenesis-stage3-runtime-comparison-evidence.zip`
(4,590,762 bytes; 490 individually verified entries). Its SHA-256 is
`9f4bd9f966cd544495869d09d021ce61b90470fe93adb2e1fe7e040798d38c0e`. Every retained entry passed size, hash and
archive readback verification. Generated profile caches are excluded. Original
directory names containing `final` are preserved historical filenames, not
claims about the later delivered candidate.

| Receipt | SHA-256 |
| --- | --- |
| compare-final-source/comparison.json | `fbf99039e97399411d459b5be0ae940c5510b45d888e444581eefbef973d32a3` |
| compare-final-isolated/comparison.json | `c3a8ff6a5232848f962834ab1c09357c79d26b565975dfb7068137d134428db6` |
| compare-final-workers4/comparison.json | `66cf003c90d44c0fcd37c0d3b6dbc7fbae83190bc38eec09736d0e87a01f3d16` |
| Derived full analysis | `91b109e59f7ba582d5ab2c50194390dbfcab8d2421b97317c39876f18db7ab15` |

Final-runtime measurements require a fresh frozen product manifest. Reusing the
same native bytes requires exact compiled-input verification; a changed
GDScript braking law requires new application evidence.

Physical owner Windows acceptance remains outstanding. This source-bound Linux
comparison does not change the candidate's Draft/HOLD disposition.

Historical M11 integrity and source diff checks passed at this report checkpoint.
Documentation validation retained six known missing companion-workspace fact
sources and reported no new local link/corpus errors; the overall documentation
gate is not represented as green.
