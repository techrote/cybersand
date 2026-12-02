---
title: MEGAFLORA-002 hosted botanical cost evidence
status: Current
document-kind: reference
scope: Source-scoped advisory native growth, rest, scaling and damage observations
last-reviewed: 2026-12-02
---

# Hosted botanical cost evidence

**All three hosted botanical cost campaigns failed, including the current
`e098bbf6` source.** The current run completed 38 of 42 runtime windows and 16
of 18 required one-worker extent/family windows. Its two largest one-worker
forests exhausted their unchanged 600-second native-time budgets; the
historical pre-cut sleep requirement also failed for the successor at both
tested worker counts. These failures remain prominent even though other large
worlds matured successfully.

This evidence is separate from the registered Material Renaissance 95% gate.
It neither relaxes that threshold nor replaces its workload, baseline or
disposition. It does not establish physical Windows acceptance.

## Sources and original artifacts

| Run | Exact candidate source | Botanical campaign |
|---|---|---|
| [46806734938](https://github.com/techrote/cybersand/actions/runs/46806734938) | `a7927aad8b0906006a44f928c56a4657d7662f69` | Failed; [full analysis](run46806734938-a7927aad/README.md), 42 raw windows, 37 complete |
| [46809919736](https://github.com/techrote/cybersand/actions/runs/46809919736) | `edb56fd871d10da4a0917e08d587c856fd567101` | Failed; [full analysis](run46809919736-edb56fd8/README.md), 42 raw windows, 38 complete |
| [46812216516](https://github.com/techrote/cybersand/actions/runs/46812216516) | `e098bbf679189432328120f0b064029af3fe7bc0` | Failed; [full analysis](run46812216516-e098bbf6/README.md), 42 raw windows, 38 complete |

The first [complete hosted ZIP](https://github.com/techrote/cybersand/actions/runs/46806734938/artifacts/15573028546)
is 14,153,492 bytes with SHA-256
`937c88daab2cbaa9cdb2799a3c1157bc5fa13c32fbdac9fddcba21d95a3db34c`.
The downloaded bytes match that Actions digest. Original process logs, reports,
per-window summaries, finite seed recipes and continuation receipts are retained
in the source-specific folder. Raw intervals and census streams use verified
lossless gzip. The complete ZIP retains native captures and build products;
large duplicate PPMs and native object files are not copied into this folder.

## Current-source findings and all-three comparison

The current [complete hosted ZIP](https://github.com/techrote/cybersand/actions/runs/46812216516/artifacts/15575013836)
is 14,086,594 bytes with SHA-256
`7ae6ad911528c85f8c8b1b488398c9d8bcb7f05cd049ea785a7feb43fa23e560`.
The second [complete hosted ZIP](https://github.com/techrote/cybersand/actions/runs/46809919736/artifacts/15573794041)
is 14,016,680 bytes with SHA-256
`bbdbc31cccd107b00855350f4a698ad9af12545ba236fff11f6925a8a897f0b1`.
Each downloaded archive, its original process logs, candidate source inputs and
per-window receipts were authenticated against its own source and artifact.

| Source | Complete runtime windows | Required one-worker extent/family windows | 4096 forest, one worker | 8192 forest, one worker | 8192 forest, two workers | 8192 forest, four-worker active ticks/s |
|---|---:|---:|---:|---:|---|---:|
| `a7927aad` | 37/42 | 16/18 | 15,221/32,768; budget | 5,818/32,768; budget | 17,002/32,768; budget | 38.93 |
| `edb56fd8` | 38/42 | 16/18 | 19,020/32,768; budget | 6,302/32,768; budget | Complete | 46.81 |
| `e098bbf6` | 38/42 | 16/18 | 21,168/32,768; budget | 6,730/32,768; budget | Complete | 47.59 |

All three four-worker 8192×1024 forests completed with the same 812,661-cell
content hash and 11,522 consecutive final rest ticks. In the current run, the
four-worker active p95 was 44.342964 ms; rest p95 was 0.013621 ms and the rest
maximum was 3.095618 ms. The two-worker current run also completed, at 39.27
active ticks/s. The incomplete one-worker result still prevents a complete
one/two/four-worker parity or speedup claim for that full 32,768-tick scene.

The current 2048×1024 forest and 8192×1024 fungal colony did complete with
identical content across one, two and four workers. Their four-worker active
speedups over one worker were 2.096× and 2.146×. Current one-worker 8192
monumental and fungal windows reached 57,866 and 274,880 botanical cells,
with 8,801 and 4,942 consecutive final rest ticks respectively. All six
monumental and all six fungal extent windows completed.

Under the unchanged predecessor wide-forest recipe and 2,048-tick window,
current active throughput was 23.27→25.75 ticks/s with one worker and
56.56→62.26 with four, approximately 10.64% and 10.08% higher. The successor
contained 335,278 cells versus 365,599 in the predecessor. This is an
equivalent-start comparison with less resulting tissue, not an equal-work
kernel speedup. The current grove instead grew from 31,356 to 80,611 cells
and slowed from 317.40 to 90.16 active ticks/s with one worker.

Both historical pre-cut refusals recur in every campaign. The current longer
damage fixture achieved 128 quiet pre-cut ticks, removed 2,670 cells before
tick 32,768, recorded 8,764,763 visits over the next 128 ticks, and returned
to 15,694 consecutive final rest ticks. The instrumented twin recorded 50
direct edit block wakes and equal final content. This demonstrates local
wakeup, processing and return to rest; those counts alone do not establish
regeneration of the removed tissue.

The [all-three comparison JSON](cross-source-comparison.json) and
[compact CSV](cross-source-comparison.csv) retain input analysis hashes and
source-separated results. Every window complete in both compared runs has
equal recipe, requested/observed window and final content: 37 for the
first/second pair, 37 for first/current, and 38 for second/current. Native
timing varies across separately hosted executions with uncontrolled host
scheduling. No timing is pooled or attributed to a code improvement across
these runs. `compare.py` reproduces these comparisons from the source-specific
analyses without altering their original receipts.

For a narrower historical scaling observation, all worker configurations in
the first and second campaigns reach the same first 4,096 ticks of the 8192
forest, with 536,001 cells and equal recipe/content hashes at that boundary.
The first run measures 10.76 / 21.01 / 25.31 active ticks/s for one / two / four
workers; the second measures 11.78 / 24.82 / 30.69. Their respective
four-worker prefix speedups are 2.35× and 2.61×. The
[first](run46806734938-a7927aad/common-prefix-4096.json) and
[second](run46809919736-edb56fd8/common-prefix-4096.json) receipts label that
scope explicitly; neither replaces the failed complete 32,768-tick window.

## First-source findings

![Source-scoped active growth, mature rest, population and worker scaling chart](run46806734938-a7927aad/costs.png)

This derived chart uses the retained native intervals, not application imagery.
Hollow or hatched forest endpoints are incomplete windows; the chart's source
and input hashes are retained beside it.

At `a7927aad`, 16 of the 18 required one-worker extent/family windows completed.
All six monumental and all six fungal windows completed and finished with
zero-visit rest intervals. The 4096×1024 forest stopped after 15,221 of 32,768
ticks; the 8192×1024 forest stopped after 5,818 ticks. Its two-worker run stopped
after 17,002 ticks. Each budget stop is an incomplete result, including its
observed timing and population.

The four-worker 8192×1024 forest completed 32,768 ticks, producing 812,661
botanical cells and 11,522 consecutive final ticks with no kernel visits or
active blocks. Its active window averaged 38.93 ticks/s with a 54.008 ms p95;
the mature rest p95 was 0.024 ms. The incomplete one- and two-worker windows
prevent a full-window scaling or deterministic parity claim for that scene.

The unchanged historical wide-forest recipe completed for both generations.
Active throughput rose from 19.09 to 20.55 ticks/s with one worker and from
43.82 to 48.49 with four workers. That is approximately 7.7% and 10.6%,
respectively, while final population fell from 365,599 to 335,278. These are
equivalent-start measurements, not equal-work kernel improvements. Other
equivalent starts became substantially more expensive: the successor grove
produced 80,611 cells versus 31,356, and its one-worker active throughput fell
from 258.23 to 74.95 ticks/s.

Complete content hashes agree across one, two and four workers for the
2048×1024 botanical forest and the 8192×1024 fungal colony. Their four-worker
active speedups are 2.05× and 2.08×. Configured workers and observed participation
are recorded separately; the first runner exposed four CPUs.

The historical successor rested-cut fixture correctly refused immediately
before tick 8,192 because the world was still active. The separate longer
fixture achieved 128 quiet pre-cut ticks, removed 2,670 cells at tick 32,768,
then recorded 8,764,763 visits over the next 128 ticks and returned to 15,694
consecutive final rest ticks. Its instrumented twin recorded 50 direct edit
block wakes and identical final content. This proves wakeup and subsequent
processing, including structural retirement; it does not by itself prove
replacement of the lost tissue.

## Tails, memory and interpretation

Rest medians and p95 values are very small, but the maximum is material. The
8192×1024 one-worker fungal colony had a rest p95 of 0.024847 ms and a maximum
of 7.552356 ms. All 20 rest ticks above 1 ms occurred on the source-visible
255-tick epoch-reset boundary; those ticks accounted for 55.7% of its total
rest native time. The completed four-worker forest had 45 such boundary ticks
and a 6.829887 ms maximum. This timing correlation identifies an inherited
periodic housekeeping cost. It is not a botanical wake count, and no runtime
change was made by this analysis. Exact observations are in
[comparability-checks.json](run46806734938-a7927aad/comparability-checks.json).

Owned storage estimates range from roughly 86 MiB for small worlds to roughly
148 MiB for 8192×1024 worlds. Fixed reserves for 2,048 chunks and 8,192 scheduling
cores dominate the small cases. Resident-cell bytes, pre-growth owned storage
and final owned storage are separately tabulated. These are storage estimates,
not measured process RSS; wake instrumentation has additional memory cost.

Every active/rest classification is recomputed from raw CSV, with rest
requiring both zero visits and zero remaining active blocks. Historical
summaries omit active/rest fields, so the same CSV rule is used for both
generations. All 95 retained predecessor source files match checkpoint
`19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d`; its executable hash and both
apparatus hashes were verified. Recorded predecessor compiler flags and
compiler identity match the candidate. The current wrapper additionally
enforces those relationships before execution; that later enforcement is
not retrospectively attributed to the older run.

`analyze.py` reproduces the derived JSON/CSV from the immutable artifact and
its supplied SHA-256. `report.py` renders the compact tables. No benchmark,
runtime or workflow is changed by these evidence utilities.
