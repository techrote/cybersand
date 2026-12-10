# 006B independent fixed-work adjudication

**Decision: neither opt-in scheduler mode is selected for production from these observations.** All three retained campaigns pass independent equal-work and custody replay. Headless runs already sustain approximately 60 Hz. ANGLE results include favorable, neutral and adverse runs; one favorable group is driven by a single degraded reference run. The observations support bounded further causal investigation, not a reliable cadence correction or original Mature completion claim.

## Exact evidence boundary

Application and genuine producer source: `3d15bff1bc6cb6c0016a041f552d9fb77f1de0f9`, tree `2137678404f1b41ca3b51fca5507aa1cbeb23f57`. Both arms execute the same newly produced native binary. A explicitly selects `published_poll`; B selects the named default-OFF mode. The native cadence remains 60 Hz, with unchanged 16,667 µs deadline advancement and existing late-debt policy.

Each group runs **A, B, B, A sequentially on one hosted runner**, with 120 warmup ticks and exactly 600 measured authoritative native ticks per process. The independent reader joins contiguous native events, terminal native tick, world/generation, physical hashes, actual worker population and the original fixed recipe. Every group has equal ordered physical-work identity. There are **24 groups, 96 actual processes, 57,600 measured ticks and 11,520 warmup ticks**. The companion has its own unchanged 240-second supervisor bound; the original 1,200-second graphical watchdog and original fixtures are untouched.

| Platform | Genuine native SHA-256 | Producer artifact |
|---|---|---|
| Windows | `2fbca7dde1ee2b5ac0ad62ba1d9facd1f1966f3de7dd71f7ff51afe6b06909ab` | `16415079597` |
| Linux | `2ae48f5c6bdd168b4aaefdcc40e078c6c3cd7886d648410c33f443c0e6276e18` | `16417676469` |

The retained [producer and fixed-work run](https://github.com/techrote/cybersand/actions/runs/48569329047) contains both pinned producers. Their 155 source/header inputs are independently matched to exact Git blobs; each producer has 19 actual translation-unit compilations and one successful link. The pinned engine is Godot 4.7 stable, `4.7.stable.official.5b4e0cb0f`; the original Rapier binaries remain unchanged.

## All 24 comparisons

Cadence cells preserve the two separate observations in each arm. The completion ratio is mean reference elapsed divided by mean candidate elapsed: above one favors the candidate. CPU is the mean owner-thread CPU milliseconds over measured native work. Frame p99 and worst native gap each report the **larger of the two independently calculated per-process values**, not a pooled percentile. Backlog values are the total reset count across the two runs. Every value is in milliseconds unless labeled otherwise. `inner` means `native_inner_poll`; `event` means `interruptible_sliced_deadline`.

### Windows headless

Retained artifact `16418587066`, ZIP SHA-256 `1450c62310571e6d2e2862be8f66a924d7cd3121c64bc633c7ae8c99645283cf`. Host `runnervmoglh7`, runner `GitHub Actions 1000207240`, four reported CPUs. This host identity binds this campaign; it does not make separate campaigns a balanced cross-platform comparison.

| Work / mode | Reference Hz | Candidate Hz | Completion ratio | Owner CPU R → C | Frame p99 R → C | Worst native gap R → C | Backlog resets R → C |
|---|---:|---:|---:|---:|---:|---:|---:|
| wall / 1 / inner | 60.001 / 59.999 | 59.998 / 59.999 | 1.000020 | 156.250 → 164.062 | 7.050 → 7.038 | 17.219 → 17.235 | 0 → 0 |
| wall / 1 / event | 59.997 / 60.001 | 59.999 / 59.999 | 1.000024 | 93.750 → 117.188 | 7.033 → 7.038 | 17.407 → 17.220 | 0 → 0 |
| wall / 4 / inner | 59.998 / 59.998 | 60.002 / 59.999 | 1.000044 | 148.438 → 93.750 | 7.065 → 7.047 | 17.278 → 17.222 | 0 → 0 |
| wall / 4 / event | 59.997 / 60.001 | 59.998 / 59.999 | 0.999996 | 109.375 → 125.000 | 7.041 → 7.065 | 17.177 → 17.219 | 0 → 0 |
| sand_water / 1 / inner | 59.998 / 59.997 | 60.000 / 60.001 | 1.000036 | 4492.188 → 4687.500 | 7.082 → 7.074 | 17.221 → 17.224 | 0 → 0 |
| sand_water / 1 / event | 60.000 / 59.998 | 59.999 / 60.001 | 1.000071 | 4750.000 → 4632.812 | 7.069 → 7.077 | 17.251 → 17.360 | 0 → 0 |
| sand_water / 4 / inner | 59.997 / 59.999 | 60.000 / 60.000 | 0.999973 | 703.125 → 531.250 | 7.313 → 7.068 | 17.290 → 17.205 | 0 → 0 |
| sand_water / 4 / event | 59.999 / 60.000 | 59.998 / 59.998 | 1.000033 | 625.000 → 640.625 | 7.585 → 7.538 | 17.223 → 17.259 | 0 → 0 |

### Linux headless

Retained artifact `16418467629`, ZIP SHA-256 `fd47ebc79768bc4278718eb93e93af429ecf2da806a4ff745d0977d302ba07e6`. Host `ip-10-0-130-184`, runner `GitHub Actions 1000207255`, four reported CPUs. This host identity binds this campaign; it does not make separate campaigns a balanced cross-platform comparison.

| Work / mode | Reference Hz | Candidate Hz | Completion ratio | Owner CPU R → C | Frame p99 R → C | Worst native gap R → C | Backlog resets R → C |
|---|---:|---:|---:|---:|---:|---:|---:|
| wall / 1 / inner | 59.999 / 60.000 | 59.998 / 59.999 | 1.000010 | 651.607 → 583.140 | 7.273 → 7.289 | 17.117 → 17.007 | 0 → 0 |
| wall / 1 / event | 59.999 / 60.000 | 59.999 / 59.997 | 1.000011 | 671.988 → 602.625 | 7.280 → 7.270 | 17.070 → 17.019 | 0 → 0 |
| wall / 4 / inner | 59.997 / 59.997 | 59.999 / 59.999 | 1.000013 | 650.121 → 561.926 | 7.316 → 7.263 | 17.015 → 17.050 | 0 → 0 |
| wall / 4 / event | 60.000 / 59.998 | 59.999 / 60.000 | 1.000003 | 550.615 → 512.382 | 7.290 → 7.244 | 16.976 → 16.985 | 0 → 0 |
| sand_water / 1 / inner | 59.999 / 59.998 | 59.998 / 59.999 | 1.000015 | 4072.381 → 4044.545 | 7.238 → 7.202 | 17.026 → 17.043 | 0 → 0 |
| sand_water / 1 / event | 59.998 / 59.999 | 59.999 / 59.999 | 1.000021 | 4087.999 → 4025.504 | 7.308 → 7.268 | 17.000 → 17.161 | 0 → 0 |
| sand_water / 4 / inner | 59.998 / 59.998 | 59.998 / 59.996 | 0.999932 | 992.683 → 904.780 | 7.869 → 7.575 | 17.063 → 17.064 | 0 → 0 |
| sand_water / 4 / event | 59.999 / 60.000 | 59.999 / 59.998 | 1.000000 | 1025.029 → 977.976 | 7.546 → 7.799 | 17.078 → 17.052 | 0 → 0 |

### Windows ANGLE

Retained artifact `16419680535`, ZIP SHA-256 `96ac0b9de52fa6527e1ac4bc3cb82bc17f3d430c41a5e01da53a2c67a1c2fe5c`. Host `runnervmoglh7`, runner `GitHub Actions 1000207242`, four reported CPUs. This host identity binds this campaign; it does not make separate campaigns a balanced cross-platform comparison.

| Work / mode | Reference Hz | Candidate Hz | Completion ratio | Owner CPU R → C | Frame p99 R → C | Worst native gap R → C | Backlog resets R → C |
|---|---:|---:|---:|---:|---:|---:|---:|
| wall / 1 / inner | 59.887 / 59.981 | 59.900 / 59.997 | 1.002324 | 617.188 → 476.562 | 83.242 → 81.302 | 65.802 → 65.877 | 1 → 0 |
| wall / 1 / event | 60.025 / 60.008 | 59.888 / 59.927 | 0.998204 | 625.000 → 515.625 | 90.514 → 80.556 | 65.544 → 66.361 | 0 → 0 |
| wall / 4 / inner | 59.999 / 46.703 | 59.980 / 60.175 | 1.144357 | 375.000 → 687.500 | 97.602 → 88.497 | 78.190 → 66.585 | 51 → 0 |
| wall / 4 / event | 59.514 / 60.084 | 59.747 / 59.224 | 0.997033 | 531.250 → 664.062 | 80.235 → 133.116 | 66.458 → 66.860 | 2 → 3 |
| sand_water / 1 / inner | 54.460 / 57.208 | 55.612 / 55.586 | 0.996346 | 5695.312 → 5867.188 | 106.232 → 106.851 | 78.340 → 70.696 | 24 → 26 |
| sand_water / 1 / event | 56.631 / 56.078 | 57.630 / 51.967 | 0.969995 | 5453.125 → 5523.438 | 127.862 → 128.190 | 73.553 → 78.227 | 20 → 34 |
| sand_water / 4 / inner | 59.583 / 59.998 | 59.910 / 59.998 | 1.002665 | 1195.312 → 1101.562 | 125.410 → 112.699 | 63.422 → 57.927 | 1 → 0 |
| sand_water / 4 / event | 59.999 / 59.999 | 60.000 / 60.000 | 0.999980 | 1156.250 → 1093.750 | 117.328 → 117.168 | 54.113 → 63.301 | 0 → 0 |

The adjacent [96-process metrics CSV](qualification_fixed_work_metrics.csv) retains exact execution IDs, physical-work hashes, raw SHA-256 identities, native process creation IDs, cadence, elapsed time, CPU, backlog, shutdown and all p50/p95/p99/worst native/frame/deadline distributions. It retains whole-case sampled process CPU separately from the measured owner interval. All original raw JSON, logs, producer receipts and ZIPs remain in the recovery archive.

## What the observations establish

Both headless campaigns already run at approximately 60 Hz in all arms. Their fixed-work completion ratios remain approximately one; they do not establish a cadence improvement. Linux owner CPU decreases in these observations, particularly for the cheap wall workload and four-worker cases, while Windows CPU outcomes vary in sign. Two observations per arm and coarse Windows accounting do not justify a broad efficiency or power claim.

The ANGLE `wall / 4 / inner` group has a 1.144357 completion ratio, but its reference observations are 59.999 and 46.703 Hz. The candidate observations are 59.980 and 60.175 Hz. This is a real equal-work difference under the recorded host conditions, with a substantial adverse CPU tradeoff: mean owner CPU rises from 375.000 to 687.500 ms. It is insufficient to establish repeatable benefit or to identify fewer GDScript returns as the cause.

The ANGLE `sand_water / 1 / event` group is adverse: completion ratio 0.969995, reference cadence 56.631 / 56.078 Hz, candidate cadence 57.630 / 51.967 Hz. The retained inner mode on that workload is also slightly slower overall (0.996346). Other graphical groups are near parity. These results prohibit selecting the event or retained-inner mode as a demonstrated general solution from this campaign.

The candidate wait-path counters prove that the selected native mechanisms actually executed. They do not identify timer expiration or split operating-system waiting from Ready-to-Running resumption delay. That causal distinction depends on the separate authenticated actual-application ETW observations. Headless and ANGLE ETW windows are separately scoped; no ETW attribution is imported into an untraced ABBA process.

## CPU, frame and timing limits

Owner CPU comes from native `GetThreadTimes` on Windows and `CLOCK_THREAD_CPUTIME_ID` on Linux, joined before and after the measured interval to one actual native owner. Windows measurements visibly use coarse increments; the reader does not treat zero or a small delta as zero cost. No energy or system-wide timer-resolution measurement was made.

Application frame intervals are measured by the companion Main process; they include the companion’s observed frame window and are not synchronized to a kernel scheduler epoch. Native cadence uses start-to-start intervals; completion uses the exact 600-tick terminal work boundary. Values above 60 Hz in a short window can occur while preserving the existing backlog policy and are not a change to the simulation rate. Native timing distributions, backlog resets, final-hash exclusion and shutdown are retained individually.

The original supervisor samples process-tree CPU over the entire application case, including import-related startup, fixture installation and final hashing. That quantity is useful context but must not be described as CPU for exactly the measured 600-tick interval. The CSV names this scope explicitly. External host contention, graphics scheduling and startup variability remain uncontrolled. ABBA reduces simple order bias; it does not remove these limitations.

## Independent custody and adverse-reader results

Independent receipt `candidate-fixed-work-independent-v2.json` has SHA-256 `995439c7022464dc87839267b568204aa4530c39b8e5fcaee128c5b76034da59`. The replay source is `qualification_fixed_work_replay.py`, SHA-256 `e3eb03b44fa941299fd8d178cb58bac355ef574746d8d9bcff43cb44b1032fec`. It validates every ZIP and extracted member, the two genuine producer manifests and compilation receipts, all 2,006 guarded application inputs, all four runtime binaries before/after each process, exact original commands and watchdogs, process logs, raw-value reader output and actual OS process creation identities.

The frozen collector driver SHA-256 is `ba63562224a474868244d9089fc974016059dd3aae1da24e6e2d1f0dd41833be`. Its old derived process joins omit the OS creation field. The separate current validator SHA-256 `1443f85f2648251226e0832a3fd04b051a3a80f28a482b43dfbcc29844d25804` authenticates those four retained fields unchanged, derives creation identity from the original Win32 engine-child or Linux process-tree receipt, and requires four distinct process lifetimes. It reproduces every old derived numerical comparison unchanged. It does not rewrite old raw or derived records.

All 110 Windows LF-to-CRLF checkout representations are exact whole-file conversions permitted by the frozen Git `text`, `eol` and `filter` attributes. Every original stored SHA remains retained. Native source/header hashes are exact producer matches. This checkout representation join is separate from physical-result equality and does not normalize scientific outputs.

The raw-value reader rejects 407 adverse controls; the process-creation campaign addendum rejects 74 controls, including the explicit exact legacy-schema cases. This outer reader adds 46 rejected mutations over three actual positive campaigns, including a coordinated attempt to move a CRLF conversion onto an `eol=lf` executable script while preserving the overall conversion count. Outer-control receipt SHA-256: `a8c16ba3cbb381f967e5b5e256bf6da7827948e2682df00d47480e76aace876c`. Earlier weaker-reader outcomes remain preserved; current passes are not retroactively assigned to old readers.

## Acceptance and scientific applicability

The companion is additive and supplies no original Mature, focused Megaflora or owner-physical acceptance credit. The original 1,200-second failures remain failures. The failed full-remaining-deadline specimen under Windows contention remains adverse evidence and is not erased by these sliced-wait results.

The two new opt-in scheduling mechanisms change compiled native bridge inputs; both genuine producer binaries were rebuilt and source-bound. Core physical kernels and direct scientific input fields remain equal to B. Fresh original Windows and Linux lifecycle/Wave/Step cohorts separately execute both modes: 18 original cases per mode per platform, including original 1,274-assertion Wave and 33-check completed-image Step. This report does not substitute for those receipts.

The owner’s historical scientific authorization remains exactly the 12+4 spill pins, 24 dated default-OFF equalities and 72 checkpoint physical-hash equalities. Historical failures and the four Q-four-workers versus B-three-workers participation differences remain explicit. The fixed-work equalities are new measurements for this bounded recipe; they do not broaden that historical authorization.
