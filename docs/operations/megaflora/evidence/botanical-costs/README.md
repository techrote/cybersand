---
title: MEGAFLORA-002 hosted botanical cost evidence
status: Current
document-kind: reference
scope: Source-scoped advisory native growth, rest, scaling and damage observations
last-reviewed: 2026-12-02
---

# Hosted botanical cost evidence

**The first complete campaign failed.** It produced useful measurements at all
six required extents, but the two largest one-worker forests exhausted their
unchanged 600-second native-time budgets. The historical pre-cut sleep
requirement also failed for the successor at both tested worker counts. These
failures remain prominent even though other large worlds matured successfully.

This evidence is separate from the registered Material Renaissance 95% gate.
It neither relaxes that threshold nor replaces its workload, baseline or
disposition. It does not establish physical Windows acceptance.

## Sources and original artifacts

| Run | Exact candidate source | Botanical campaign |
|---|---|---|
| [46806734938](https://github.com/techrote/cybersand/actions/runs/46806734938) | `a7927aad8b0906006a44f928c56a4657d7662f69` | Failed; [full analysis](run46806734938-a7927aad/README.md), 42 raw windows, 37 complete |
| [46809919736](https://github.com/techrote/cybersand/actions/runs/46809919736) | `edb56fd871d10da4a0917e08d587c856fd567101` | Running when this first report was assembled; no completion claim |
| [46812216516](https://github.com/techrote/cybersand/actions/runs/46812216516) | `e098bbf679189432328120f0b064029af3fe7bc0` | Running when this first report was assembled; no completion claim |

The first [complete hosted ZIP](https://github.com/techrote/cybersand/actions/runs/46806734938/artifacts/15573028546)
is 14,153,492 bytes with SHA-256
`937c88daab2cbaa9cdb2799a3c1157bc5fa13c32fbdac9fddcba21d95a3db34c`.
The downloaded bytes match that Actions digest. Original process logs, reports,
per-window summaries, finite seed recipes and continuation receipts are retained
in the source-specific folder. Raw intervals and census streams use verified
lossless gzip. The complete ZIP retains native captures and build products;
large duplicate PPMs and native object files are not copied into this folder.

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
