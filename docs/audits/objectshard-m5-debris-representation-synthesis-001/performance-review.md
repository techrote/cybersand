# Performance review: qualified H specimens

**The prototype demonstrates bounded physical execution and measurable capacity relief; it does not establish a production throughput envelope or an 8 ms worst-case operation.** These observations belong to source `6c008c411beb9fbfb0fd8546f30850e2c7cecbdf`, tree `fa87d9906e3f9ce1e06b03054ed8bf80ecc2b1d8`, and [campaign 47433505211](https://github.com/techrote/cybersand/actions/runs/47433505211). Both platforms were independently reduced from the original source-matched artifacts.

The exact samples, quantiles and scope labels are retained in [Linux measurements](performance-6c008c41-linux.json), [Windows measurements](performance-6c008c41-windows.json), and the [independent H aggregate](checkpoint-h-6c008c41.json). Each completed native interval advances semantic time by 1/60 second. Mechanical segmentation changes work inside that interval, not the amount of native time advanced. All durations below describe hosted direct-owner execution; rendering, queued application delivery and the owner's hardware are separate domains.

## Mixed World: intervals containing moving native debris

Each specimen has sixteen admitted full bodies, one compact body containing nine material cells, and nine native debris cells. The table includes **only the 110 of 180 intervals with a positive native motion population at entry**. It excludes the later intervals after native deposition. Every value is whole-owner elapsed time in milliseconds.

| Platform | Mechanical segments | Loaded samples | p50 | p95 | p99 | Worst |
|---|---:|---:|---:|---:|---:|---:|
| Linux | 1 | 110 | 5.345 | 5.553 | 5.645 | 6.136 |
| Linux | 4 | 110 | 8.206 | 8.575 | 9.147 | 10.009 |
| Windows | 1 | 110 | 5.275 | 5.456 | 5.651 | 6.115 |
| Windows | 4 | 110 | 8.782 | 9.179 | 9.454 | 10.114 |

Resource count is distinct from activity. Across each complete 180-interval record, native activity ranges from zero to nine claims and backend activity from zero to seventeen bodies. The compact body is observed active at interval end in 139 samples with one segment and 140 with four segments on each platform. The bodies and their material inventories remain admitted when they sleep. These settling specimens do not maintain a dense moving population throughout measurement.

## Native populations and repeated destruction

Every row below uses **four mechanical segments** and only intervals that began with active native claims. The repeated specimen releases 64 cells, waits for their natural deposition, transports the retained parent, and releases another 64 while preserving earlier deposits. The two releases are separate loaded windows, not a simultaneous 128-claim population. Whole-owner times are milliseconds; mean activity is the arithmetic mean of the population at interval entry.

| Platform | Release | Full bodies | Loaded samples | Peak / mean active | p50 | p95 | p99 | Worst |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| Linux | 64 cells | 1 | 115 | 64 / 54.26 | 2.790 | 3.135 | 3.213 | 3.295 |
| Linux | 256 cells | 1 | 152 | 256 / 192.84 | 3.136 | 3.546 | 3.922 | 4.111 |
| Linux | Repeated 64, first | 16 | 115 | 64 / 54.26 | 6.238 | 6.555 | 7.018 | 7.245 |
| Linux | Repeated 64, second | 16 | 112 | 64 / 54.00 | 6.085 | 6.477 | 6.871 | 7.398 |
| Windows | 64 cells | 1 | 115 | 64 / 54.26 | 3.154 | 3.249 | 3.629 | 4.187 |
| Windows | 256 cells | 1 | 152 | 256 / 192.84 | 3.456 | 3.702 | 3.727 | 3.732 |
| Windows | Repeated 64, first | 16 | 115 | 64 / 54.26 | 7.237 | 7.427 | 7.477 | 7.564 |
| Windows | Repeated 64, second | 16 | 112 | 64 / 54.00 | 7.154 | 7.364 | 7.481 | 7.895 |

These four windows total 494 loaded intervals per platform. Their respective authoritative relocation counts are 4,224, 16,128, 4,224 and 4,032. The reducer checks complete per-material census throughout and 47,392 individual native payload observations. The JSON also reports completed intervals divided by summed owner-call duration. That rate excludes setup and diagnostics and is neither wall-clock FPS nor complete application throughput.

## Admission and known-prefix recovery

The following values are **single observations**, in milliseconds. They are not timing distributions or independent p95 estimates. Admission includes overlapping capture, reservation, debit, physical geometry, destination credit and acknowledgement work. The prefix case advances four of nine cells, retains the other five in committed custody, and then completes the known suffix.

| Measured owner call | Linux | Windows |
|---|---:|---:|
| Admit 64 native cells | 11.308 | 11.499 |
| Admit 256 native cells | 30.148 | 42.969 |
| Admit compact nine cells, one-segment specimen | 7.519 | 7.620 |
| Admit compact nine cells, four-segment specimen | 7.513 | 7.580 |
| Admit native nine cells, one-segment specimen | 5.274 | 6.495 |
| Admit native nine cells, four-segment specimen | 5.310 | 6.405 |
| Bounded native credit: prefix four | 0.158 | 0.232 |
| Forward credit: known suffix five | 1.110 | 0.998 |
| Terrain acknowledgement and parent reactivation | 1.632 | 2.016 |

The last three calls do not include every stage of their transaction. Their short durations cannot establish an end-to-end transition bound. In particular, the 64- and 256-cell admissions exceed the unchanged 8 ms Main pump budget. Checking a budget between calls does not preempt an expensive call already executing. Admission slicing and batching remain concrete follow-up work.

## Nested computation diagnostics

This table deliberately uses the **full 180 samples per mixed specimen**, including intervals after native deposition. It reports p50 in **microseconds** and must not be compared as though it used the 110-sample loaded cohort above.

| Platform | Segments | Samples | Native owner tick | World::tick | Rapier step | Native motion | Motion publication |
|---|---:|---:|---:|---:|---:|---:|---:|
| Linux | 1 | 180 | 2,870.070 | 115.836 | 70.000 | 3.646 | 0.551 |
| Linux | 4 | 180 | 2,869.719 | 116.667 | 252.000 | 3.716 | 0.530 |
| Windows | 1 | 180 | 2,194.300 | 97.700 | 95.000 | 3.600 | 0.500 |
| Windows | 4 | 180 | 2,192.800 | 99.300 | 305.000 | 3.900 | 0.500 |

These timers overlap their containing owner scopes. **Do not add parent and child timers, or subtract unrelated medians to infer an unmeasured component.** The evidence separately retains disjoint owner stages, nested diagnostics, publication, and the observer. Full-cohort observer p50 is 0.190/0.198 ms on Linux and 0.249/0.267 ms on Windows for one/four segments; this observation occurs after the measured owner sequence. Complete queue wait, presentation, allocation and process RSS attribution remains unmeasured.

## Memory, workers and comparison limits

At admission, the lane reports storage lower bounds of **362,984 / 364,520 bytes** for 64/256 cells on Linux and **360,960 / 362,496 bytes** on Windows. These include the lane's reserved structures. They are not incremental per-cell allocation costs, total application memory or RSS; World, backend and allocator overhead are excluded.

Population fixtures request one worker for 64 cells, two for 256 and four for repeated release. Their actual worker participation is not measured. Separate bounded controls request one/two/four/six workers and report one participant in their last completed interval. Twenty worker/segment combinations use one parent, with separate four/eight/sixteen-body controls; there is no sixteen-body-by-twenty factorial result.

G and H use different hosted executions without controlled machine matching or repeated performance trials. Lower H observations therefore establish **no controlled G-to-H speedup**. These measurements also do not supersede the donor's isolated 256-body comparison or early-settling 65,536-cell World specimen. Sustained dense destruction, a larger authoritative compact roster and owner-hardware throughput remain separate qualification work.
