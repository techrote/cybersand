# Windows Micro and Laboratory: compact numerical handover

**Disposition: HOLD — PERFORMANCE QUALIFICATION.** All 16 enabled primary arms satisfy their mean observer budget; adverse callback tails and the Laboratory actor p50 interval crossing 5% remain.

This table reduces the authenticated original [run 47004034640](https://github.com/techrote/cybersand/actions/runs/47004034640) summaries for source `2ea6f12fd5fd6b80a9a3a36192e53ddaedcc09c7`, tree `58440adbcb5d52c6c2b6c471b1c88d2d0ac48726`. The [complete original evidence](https://github.com/techrote/cybersand/blob/c48550b2f9abdcb74a261fcaf636953484b13500/docs/audits/workbench-production-completion-002/netgraph-windows-successor-qualification.json) and adjacent `netgraph-windows-results-table.json` retain all pair values and exact precision. This reduction adds no engine execution and makes no new raw archive replay claim.

## Primary matched results

There are **32 primary arms: 16 Off and 16 enabled**, arranged as four balanced pairs per row. The **two separate 2 Hz cadence controls** are outside these means, paired effects and primary-budget counts. Brackets below are the original descriptive 95% bootstrap intervals; p95 and p99 columns show the medians of paired effects.

| Mode / workload | Enabled observer mean range (ms/callback) | p50 effect % [descriptive 95% interval] | p95 effect % | p99 effect % | Native throughput loss % [descriptive 95% interval] | Enabled per-arm worst callback interval range (ms) |
|---|---:|---:|---:|---:|---:|---:|
| Micro / ordinary | 0.077009–0.081500 | -0.667 [-1.264, +0.354] | +29.615 | +7.042 | +1.419 [-0.367, +2.257] | 198.233–201.865 |
| Micro / actors | 0.084972–0.089629 | -0.601 [-1.555, +0.572] | +2.856 | +0.998 | -1.032 [-2.061, +0.781] | 319.126–488.667 |
| Laboratory / ordinary | 0.360432–0.374011 | -0.135 [-1.097, +1.713] | +43.650 | +10.119 | -2.528 [-5.815, +4.909] | 268.885–368.978 |
| Laboratory / actors | 0.414537–0.466259 | +2.728 [-0.452, +7.324] | -7.709 | -8.342 | -3.689 [-7.471, +0.563] | 241.233–601.585 |

The observer budget is 0.10 ms/callback for Micro and 0.75 ms/callback for Laboratory. Observer means are scheduled processing plus draw-submission elapsed-wall counters divided by actual measured callbacks, including callbacks with no observer work. Acquisition/model/sampling are nested subtotals and are not added twice. These observations are elapsed wall time, not OS CPU consumption.

## Individual tail effects remain visible

A favorable median does not erase an adverse individual pair. Each range below contains all four paired effects; no callback populations are pooled.

| Mode / workload | Paired p95 effect range (%) | Paired p99 effect range (%) |
|---|---:|---:|
| Micro / ordinary | -0.108 to +62.953 | -4.281 to +75.513 |
| Micro / actors | -2.098 to +31.998 | -3.276 to +1.893 |
| Laboratory / ordinary | +16.221 to +65.038 | +2.422 to +38.054 |
| Laboratory / actors | -34.665 to +22.504 | -37.376 to +63.421 |

Ordinary Laboratory p95 and p99 are adverse in all four pairs. Laboratory actors have a p50 median of +2.728% with a descriptive interval of [−0.452%, +7.324%], crossing the 5% primary target. Their native-throughput-loss interval is [−7.471%, +0.563%] and does **not** cross 5%. Negative loss means greater observed throughput in a pair; it does not establish a causal speedup.

## Scope and history population

The original reader's “frame intervals” are monotonic elapsed wall time between consecutive awaited Godot `process_frame` signals. The worst column is the minimum–maximum of the four enabled arms' maximum intervals. It is neither physical display cadence nor a pooled percentile, and it does not attribute the whole interval to NetGraph.

| Enabled population | Measured callbacks per arm | Callback history at start | Callback history at end |
|---|---:|---:|---:|
| Micro ordinary |110–113|512|512|
| Micro actors |70–72|337–349|409–421|
| Laboratory ordinary |86–88|425–429|512|
| Laboratory actors |54|272–276|326–330|

Callback history capacity is 512; actor rings remain unsaturated throughout these matched measurements. All enabled owner histories contain 96 observations at both endpoints. Laboratory ordinary reaches a full callback ring only by the endpoint. The separate contemporary 1200 s continuous-use campaign demonstrates its own saturated histories and normal completion; it is not substituted for this matched scope.

Each matched arm used 60 s warmup and a requested 12 s observation window. Ordinary Worlds were 512×512 without actors; actor Worlds were 1024×512 with six actors and 24 bodies. Matched settings requested two native workers and 60 Hz frame/native/physics/material pacing, with Blueprint off. The actual hosted renderer was Godot 4.7 `opengl3_angle`, Microsoft Basic Render Driver, at 1280×800. These observations do not certify the owner's physical Windows 11, Ryzen 5600X and TITAN RTX configuration.

The two cadence controls have observer means 0.055056338 ms/callback (Micro) and 0.276713043 ms/callback (Laboratory). Their native 2 Hz cadence and deliberate 80 ms stall make them controls rather than primary performance arms.

## Arithmetic and custody

The derivation verified 158 numerical comparisons with zero differences at 1e−12 relative/absolute tolerance: all 34 observer means, every original paired effect, all 16 four-pair medians and exhaustive 256-resample descriptive intervals, and the four observer ranges/medians. The JSON stores exact original artifact identities, original summary hashes, source identity, per-arm callback maxima and histories. Original untouched-summary replay remains recorded in the full evidence; no historical result is replaced.

| Mode | Original artifact | Bytes | SHA256 |
|---|---:|---:|---|
|micro|15671534560|2486654|`1c6ca4125c7f86bec61d8c14bd4af78cfe580e4a42749a40481f876826c2baff`|
|laboratory|15676350595|2736295|`a3ec26908e5ad2eb52d4f72c66df67c235deb35ae5d97da4dfefe74a67e6ce3d`|

Compact and Expanded historical failures, adverse Blueprint tails, and the historical non-executed 20-minute attempt remain in the earlier evidence. No default activation, primary Workbench integration or performance admission follows from this table.
