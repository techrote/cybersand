# Full independent production fixed-work adjudication

## Complete population and decision

All **112 actual application processes in 28 same-host ABBA groups** independently join their original source, genuine producer, four binaries, command, raw records, process creation identity and unchanged frozen readers. Every group retains exact physical/native-work equality. Each process performs 120 warmup and 600 measured authoritative native ticks: 13,440 warmup and 67,200 measured ticks in total. This completes the earlier headless-only independent report with all 48 ANGLE processes.

The observations support a conditional Windows scheduling correction while retaining all adverse and near-neutral groups. They do not select a default, guarantee 60 Hz under arbitrary contention, or supply original Mature acceptance. The existing physical work, simulation rate, watchdog and catch-up policy are unchanged. All observed costs stay attached to their own actual process.

Actual [producer and application run 48586115226](https://github.com/techrote/cybersand/actions/runs/48586115226), source `02ee99eb882890301af2946c4566ab8b64e587eb`, tree `8c3a5229c6ff6a66a7dc719cc52637f182871d10`. The genuine Windows native binary is `f3a0a66e09e1767a74323b354c884cec931160b18be2eb47034c2d87e65e89ad`; Linux is `f40a3147e54539359e92b10c0c3f914de0cc91f26eac8b246983892e244ec314`. Each producer has 157 exact native inputs and 19 actual translation-unit compilations plus one link.

## Assigned experiments

| Experiment | Windows reference | Windows candidate |
| --- | --- | --- |
| owner_priority | normal owner, original polling | scoped owner +1, original polling |
| owner_wait | scoped owner +1, original polling | scoped owner +1, interruptible remaining-deadline wait |
| owner_combined | normal owner, original polling | scoped owner +1, interruptible remaining-deadline wait |

Linux owner priority remains normal and reports platform inapplicability; there is no Linux priority intervention. The Linux combined experiment changes waiting only. Headless cohorts contain owner_priority and owner_combined. ANGLE additionally contains owner_wait. Each group is ordered reference/candidate/candidate/reference, with two actual observations per arm.

## Every timing and CPU group

The speed ratio is reference mean fixed-work duration divided by candidate mean duration; values below one are adverse. Cadence and CPU columns retain both original arm observations. Native-owner CPU is the actual measured native interval. Process-tree CPU and application frame observers have wider scopes and are exported separately in the complete per-process CSV.

| Route | Fixture / workers | Experiment | Reference cadence, Hz | Candidate cadence, Hz | Fixed-work ratio | Reference → candidate owner CPU, ms |
| --- | --- | --- | --- | --- | ---: | --- |
| windows-headless | wall / 1 | owner_priority | 59.999, 60.000 | 59.999, 60.000 | 0.999986 | 250.000, 187.500 → 78.125, 203.125 |
| windows-headless | wall / 1 | owner_combined | 59.999, 60.000 | 59.996, 60.001 | 1.000008 | 78.125, 156.250 → 156.250, 15.625 |
| windows-headless | wall / 4 | owner_priority | 59.999, 59.998 | 59.997, 59.999 | 0.999995 | 140.625, 156.250 → 203.125, 125.000 |
| windows-headless | wall / 4 | owner_combined | 60.001, 59.997 | 60.001, 59.997 | 0.999943 | 125.000, 218.750 → 0.000, 31.250 |
| windows-headless | sand_water / 1 | owner_priority | 59.998, 60.000 | 59.999, 60.001 | 0.999974 | 6265.625, 6015.625 → 6203.125, 6187.500 |
| windows-headless | sand_water / 1 | owner_combined | 60.000, 59.998 | 59.999, 59.998 | 1.000034 | 5781.250, 6109.375 → 6171.875, 6062.500 |
| windows-headless | sand_water / 4 | owner_priority | 59.997, 59.997 | 59.998, 59.998 | 1.000033 | 890.625, 921.875 → 937.500, 843.750 |
| windows-headless | sand_water / 4 | owner_combined | 59.998, 59.997 | 60.003, 59.998 | 1.000062 | 921.875, 1093.750 → 734.375, 781.250 |
| linux-headless | wall / 1 | owner_priority | 60.000, 59.998 | 59.998, 59.999 | 0.999987 | 578.028, 517.555 → 521.919, 536.514 |
| linux-headless | wall / 1 | owner_combined | 59.999, 60.000 | 59.999, 59.999 | 1.000003 | 524.047, 554.877 → 453.469, 494.064 |
| linux-headless | wall / 4 | owner_priority | 59.998, 59.999 | 59.998, 60.000 | 1.000000 | 552.341, 566.129 → 579.481, 574.599 |
| linux-headless | wall / 4 | owner_combined | 59.998, 60.000 | 59.999, 59.999 | 1.000002 | 570.831, 552.009 → 525.676, 538.570 |
| linux-headless | sand_water / 1 | owner_priority | 59.999, 60.000 | 59.999, 59.999 | 0.999980 | 4084.374, 4084.277 → 4016.082, 4031.531 |
| linux-headless | sand_water / 1 | owner_combined | 59.999, 59.999 | 59.999, 59.998 | 0.999901 | 4016.620, 4041.319 → 3922.874, 4016.416 |
| linux-headless | sand_water / 4 | owner_priority | 59.998, 59.999 | 59.999, 59.999 | 0.999994 | 769.189, 815.767 → 793.771, 785.424 |
| linux-headless | sand_water / 4 | owner_combined | 59.999, 59.999 | 59.999, 59.999 | 1.000039 | 789.765, 782.566 → 680.044, 710.965 |
| windows-angle | wall / 1 | owner_priority | 59.308, 59.607 | 60.000, 59.998 | 1.010308 | 500.000, 328.125 → 750.000, 937.500 |
| windows-angle | wall / 1 | owner_wait | 59.999, 59.999 | 59.999, 59.998 | 0.999979 | 93.750, 93.750 → 406.250, 15.625 |
| windows-angle | wall / 1 | owner_combined | 59.947, 60.178 | 59.999, 59.995 | 1.002729 | 359.375, 406.250 → 609.375, 375.000 |
| windows-angle | wall / 4 | owner_priority | 54.484, 60.017 | 59.998, 60.000 | 1.049558 | 250.000, 296.875 → 125.000, 125.000 |
| windows-angle | wall / 4 | owner_wait | 60.001, 60.000 | 59.999, 59.997 | 0.999942 | 109.375, 421.875 → 31.250, 0.000 |
| windows-angle | wall / 4 | owner_combined | 49.558, 59.998 | 59.999, 60.000 | 1.105134 | 359.375, 250.000 → 0.000, 62.500 |
| windows-angle | sand_water / 1 | owner_priority | 57.516, 57.874 | 59.997, 59.998 | 1.039354 | 5437.500, 5593.750 → 5640.625, 5703.125 |
| windows-angle | sand_water / 1 | owner_wait | 60.037, 59.999 | 60.000, 60.002 | 0.999156 | 5281.250, 5468.750 → 5625.000, 5296.875 |
| windows-angle | sand_water / 1 | owner_combined | 56.689, 56.145 | 60.003, 60.000 | 1.062663 | 5218.750, 6203.125 → 5781.250, 5609.375 |
| windows-angle | sand_water / 4 | owner_priority | 60.000, 60.000 | 59.692, 59.998 | 0.997576 | 1390.625, 1218.750 → 1500.000, 1156.250 |
| windows-angle | sand_water / 4 | owner_wait | 59.997, 59.999 | 60.003, 59.994 | 1.000336 | 1031.250, 1000.000 → 1062.500, 1281.250 |
| windows-angle | sand_water / 4 | owner_combined | 60.001, 59.998 | 59.996, 60.001 | 1.000059 | 1312.500, 1203.125 → 1046.875, 1312.500 |

ANGLE Wall/4 and Sand/Water/1 show useful combined fixed-work gains in this population, while several other groups already run near 60 Hz. The Wall/4 reference pair is variable (one slower observation and one near 60 Hz), so the aggregate ratio is not a universal workload guarantee. Sand/Water/4 priority-only is slightly adverse. The complete table retains both observations and avoids selecting only favorable pairs.

CPU effects are mixed. For example, ANGLE Wall/1 priority-only raises owner CPU from 500/328.125 ms to 750/937.5 ms; Sand/Water/1 priority-only rises from 5,437.5/5,593.75 ms to 5,640.625/5,703.125 ms. Remaining-deadline waiting reduces polling work in several Wall groups, but does not universally reduce CPU. A reported zero Windows thread-CPU increment is accounting quantization, not proof of zero execution or energy consumption.

## Tail, frame and evidence limits

The accompanying CSV and machine-readable result contain all 112 per-process native start, deadline-error, native-computation, schedule-drift and frame-time distributions (mean, p50, p95, p99, worst), backlog resets, shutdown time, owner CPU and whole-process CPU. No percentile is averaged or pooled across differently shaped processes. Backlog recovery and legitimate pacing remain part of the actual production implementation.

All 2,010 application inputs, the genuine 157-input producer inventory, original execution policy, UUID assignments, distinct OS process creation identities, native QPC/Godot clock joins, actual policy coverage and restoration are checked before accepting each original numerical comparison. The independent receipt is `production-02ee-all-independent.json`, SHA-256 `20b9e99fdd34888e4546b073f3d28e45fb929d2c501eee7833063e450117138d`. The producer reader rejects 40 targeted mutations; the independent outer reader rejects 112 mutations on actual positive cohorts.

Original artifacts are retained:

- `16426791676`: SHA-256 `9d0a4fd17b2b508e0cababbbf959a79d477df8fb44f51e2b547432cad95f40c1`.

- `16424867862`: SHA-256 `e212fa469ab535b1305b9e41426ba536f1b2822958dc43cbc6debe442ba0bfeb`.

- `16426648801`: SHA-256 `e92c18e778a3764d3cabe2bf806dd4592a69462dd420b7b6703f51bb92a0d759`.

Host order controls do not eliminate external contention. These application brackets do not identify timer expiration or substitute for the separate ETW reversal evidence. The separate 64-World width sweep has seven unresolved protected participation inequalities; exact physical work in this fixed-work cohort does not normalize or approve those differences.
