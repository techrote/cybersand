---
title: Exact-source WASM core, worker and compiler evidence at 7aa12f43
status: Current
document-kind: evidence
scope: Cloud Node WASM core measurements, original-artifact validation, no product promotion
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [native-lane.md, dry-column-experiment.md, ../../operations/web-performance-lab.md]
---

# WASM core evidence at 7aa12f43

The compatibility and pthread core campaigns both passed at source
`7aa12f4393c093304c96c2404069780439c3de67`. This gives a current-source worker
envelope and compiler comparison, with the simulation separated from the browser
and renderer. It supports a practical two-to-four-worker test envelope for these
cloud core workloads; it does not establish a universal browser worker default.
The laboratory and dry-column macros remain disabled in the ordinary control.

These are **standalone WASM core measurements in Node, not browser FPS**.
There is no Godot process callback, Rapier step, texture upload, draw or browser
event loop in this harness. Hosted cloud evidence is not owner
Windows/Firefox/TITAN RTX performance.

## Evidence identity and verification boundary

[Workflow run 46559615117](https://github.com/techrote/cybersand/actions/runs/46559615117)
built both profiles from the pinned source, using Emscripten 4.0.20
(`6913738ec5371a88c4af5a80db0ab42bad3de681`) and Node v22.23.5 on the
Ubuntu 24.04 runner image. The profiles ran in separate jobs: compatibility
reported Linux7.0.0-1018-aws and pthreads Linux7.0.0-1020-azure, both with four
logical CPUs and affinity 0–3. They are distinct host environments.

| Profile | Job | Artifact | Artifact ZIP SHA-256 |
|---|---|---|---|
| Compatibility | [142343411136](https://github.com/techrote/cybersand/actions/runs/46559615117/job/142343411136) | 15445712990 | `c96eca4ce29d5d0c711eb40d32fb9665740245d48103161c6b0f730027007ec1` |
| Pthreads | [142343411502](https://github.com/techrote/cybersand/actions/runs/46559615117/job/142343411502) | 15445388829 | `03852a97f13bcd5c861ab06b4f09ff65918a1ad3c03c7d33e8a649cbfbfd658e` |

The jobs reported 312 accepted receipts across seven campaigns: 120 compatibility
receipts (ordinary O3, instrumented O3, O2, LTO and SIMD), plus 192 pthread
receipts (ordinary and instrumented O3, each at one, two, four and six workers).
Every fixture/worker/variant has two fresh-process receipts. Four compatibility
comparisons each passed all 12 fixture groups; the pthread instrumentation
comparison passed all 48 fixture/worker groups. The reducer reported zero
rejected rows and no repeat/worker terminal-state mismatch.

[wasm-core-7aa-results.json](wasm-core-7aa-results.json) retains every compact
summary row printed by those jobs, compiler argv, output binary hashes, successful
comparison records, fixture horizons and derived ratios. The full original
campaigns, build receipts, stdout/stderr and binaries remain in the identified
artifacts. An initial log extraction was followed by full validation after the
executor recovered: both ZIP digests, all 14 core JS/WASM outputs, build receipts,
90 source inputs against the pinned Git commit, all 312 original stdout payloads
and strict row checks passed. Recomputing the 156 complete reducer groups from
the original campaigns reproduced their archived contents exactly. Recomputed
comparisons passed, and all 12 fixtures also have identical complete terminal
hash tuples across compatibility and pthread controls.

Both original `phase-summary/index.json` files confirm the compiler mapping:
`wasm`, `wasm-LTO`, `wasm-O2`, `wasm-SIMD`, `wasm-control`. The JSON records the
original file hashes and individual receipt hashes.
[wasm-core-7aa-distributions.json.gz](wasm-core-7aa-distributions.json.gz) contains
all 156 complete groups, including cold/warmup/measured phase quantiles, pool
counters, activity, memory estimates, throughput and terminal-state witnesses.
Its compressed and decoded SHA-256 hashes are recorded in the summary JSON.

## Measurement meaning

Tick p50, p95, p99 and maximum are nearest-rank quantiles of **all measured
native tick samples pooled across the two receipts**. Cold and warmup samples
are excluded. Most workloads measure 120 ticks after 100 warmup ticks;
sparse2048 measures 60; dense2048 measures 16 after four warmup ticks;
resting1024 warms up for 200 ticks. Each also records a separate cold tick.

The throughput column is the nearest-rank p50 over two complete measurement
window rates, measured native ticks divided by harness wall time. With two
receipts, that statistic is the lower of the two rates. It is **not** the
reciprocal of the pooled tick median. The harness includes admission and
observation in its measurement window, and excludes setup and terminal state
hashing. It runs unpaced; a nominal fixed 1/60 progression rate cannot demonstrate
actual browser game progression.

Dense2048 has only 32 pooled measured samples at each worker request. Its p99 is
the observed maximum, not a reliable estimate of a rare production tail.
Nanosecond fields are units, not a claim of nanosecond clock resolution.

## Compatibility core envelope

Ordinary O3, no laboratory phase or pool clocks:

| Fixture | Tick p50 ms | p95 ms | p99 ms | Max ms | Native ticks/s, receipt p50 |
|---|---:|---:|---:|---:|---:|
| active-front512 | 12.246 | 12.679 | 13.125 | 13.666 | 81.16 |
| current-mixed1024 | 10.011 | 10.404 | 10.531 | 10.760 | 98.71 |
| dense2048 | 254.847 | 258.558 | 260.048 | 260.048 | 3.89 |
| empty512 | 0.006 | 0.012 | 0.015 | 0.023 | 72609.43 |
| masked-wave512 | 11.507 | 11.719 | 11.794 | 12.883 | 86.11 |
| near-empty512 | 1.220 | 1.942 | 1.974 | 1.984 | 733.18 |
| representative1024 | 59.667 | 62.905 | 64.080 | 64.322 | 16.66 |
| resting1024 | 0.008 | 0.021 | 0.047 | 1.086 | 44101.16 |
| sparse1024 | 2.256 | 2.611 | 2.727 | 3.906 | 423.74 |
| sparse2048 | 2.314 | 2.644 | 3.989 | 4.217 | 411.48 |
| sparse512 | 2.245 | 2.620 | 3.380 | 3.764 | 425.91 |
| wave512 | 7.102 | 7.231 | 7.353 | 8.284 | 141.24 |

The sparse fixtures contain the same enclosed active island. At one compatibility
worker, 512, 1024 and 2048 cost about 2.25, 2.26 and 2.31 ms per typical tick while
world area increases sixteenfold. They all report two active chunks and 768
generic material visits. This shows substantial activity-sensitive scaling in
the settled measurement window; it does not remove allocation, first activation
or epoch-reset costs.

The sleeping 1024 fixture reaches a 7.6 microsecond typical tick with no active
chunks or generic material visits. Its 1.086 ms observed maximum must remain
visible alongside that median. The dedicated native epoch-rollover campaign
describes a separate periodic area-dependent cost; the compact logs here do not
provide a phase attribution for this particular peak.

## Pthread worker envelope

Ordinary O3 tick p50 in milliseconds, same workload and horizon within each row:

| Fixture | 1 worker | 2 workers | 4 workers | 6 workers |
|---|---:|---:|---:|---:|
| empty512 | 0.011 | 0.010 | 0.010 | 0.010 |
| near-empty512 | 1.514 | 1.161 | 1.399 | 1.510 |
| wave512 | 9.631 | 5.996 | 5.465 | 5.908 |
| representative1024 | 74.046 | 41.612 | 34.501 | 35.642 |
| current-mixed1024 | 14.475 | 8.004 | 7.504 | 7.665 |
| sparse512 | 2.788 | 1.897 | 2.103 | 2.170 |
| sparse1024 | 2.813 | 1.900 | 2.073 | 2.217 |
| sparse2048 | 2.925 | 2.042 | 2.176 | 2.331 |
| dense2048 | 322.502 | 172.207 | 146.660 | 147.482 |
| active-front512 | 15.984 | 9.673 | 8.471 | 9.130 |
| resting1024 | 0.012 | 0.013 | 0.013 | 0.012 |
| masked-wave512 | 14.660 | 8.920 | 7.921 | 8.629 |

Four workers reduce typical heavy-workload core cost by about 1.76 times for
Wave512, 2.15 times for representative1024, 2.20 times for dense2048 and 1.93 times
for Current1024 relative to one worker. Six workers do not improve those typical
tick times. Near-empty and sparse workloads have their lowest observed p50 at
two workers. These are requested native worker counts; the Emscripten pthread
pool was preallocated at eight.

Tail behavior and sustained throughput also matter. Sparse2048's p50 favors two
workers (2.042 versus 2.176 ms at four), while its p95 favors four (2.406 versus
2.781 ms), and the two-receipt throughput statistic is almost equal
(450.18 versus 449.62 ticks/s). A single p50 winner is insufficient to select a
product policy.

The source harness uses `parallel_job_threshold=2`; the production default is
eight. This deliberately exposes dispatch behavior during the worker sweep.
The fixed worker sweep and campaign order were not interleaved, so host drift
can affect marginal rankings. These separate jobs also do not support a clean
compatibility-versus-pthreads overhead percentage. In particular, a slower
one-worker pthread result cannot be attributed solely to pthread machinery.

The restored originals provide detailed worker task spans, owner dispatch/wait
and completion-tail counters. These are elapsed-time observations, not sampled
CPU utilization or idle CPU time. Their interpretation is below.

## Cold activation and warm operation

The ordinary compatibility control separates World construction/fixture setup
from the first native tick. Each range below gives the two observed setup or
cold values; the warm column is the pooled measured-tick p50. Module download,
Node/WASM startup and browser startup are outside these World timers.

| Fixture | Setup range ms | First native tick range ms | Warm tick p50 ms |
|---|---:|---:|---:|
| empty512 | 20.890–21.668 | 14.393–17.933 | 0.006170 |
| Wave512 | 34.095–36.076 | 28.062–31.120 | 7.102 |
| sparse512 | 23.950–24.115 | 23.245–25.233 | 2.245 |
| sparse1024 | 30.505–32.546 | 51.098–56.360 | 2.256 |
| sparse2048 | 57.882–61.418 | 132.882–135.041 | 2.314 |
| dense2048 | 269.445–275.649 | 306.828–311.401 | 254.847 |
| resting1024 | 40.353–43.818 | 52.785–57.357 | 0.007605 |

Sparse warm cost changes little with area, while its first tick becomes much
more expensive. Sleeping is also a state reached after real work: the resting
1024 cold tick costs about53–57 ms before reaching microsecond typical ticks.
The complete warmup distributions remain retained, rather than being folded
into the settled rate. Threaded cold/warm distributions are preserved for every
worker count as well; cross-profile startup comparisons still involve different
hosts.

## Pool waiting and task granularity

The following values are measured-window p50s from the instrumented pthread
campaign. Counts and time fields are per-tick totals over all pool dispatches.
The first-task delay is time from dispatch start to its first task start;
completion tail is time from the final task finish to owner wake/completion.
These columns overlap the native tick and each other, so they are not additive.

| Fixture | Workers | Dispatches / tasks | Owner wait ms | First-task delays ms | Completion tails ms | Sum of task spans ms |
|---|---:|---:|---:|---:|---:|---:|
| near-empty512 | 2 | 6 / 24 | 1.037 | 0.101 | 0.081 | 1.537 |
| near-empty512 | 4 | 6 / 24 | 1.289 | 0.113 | 0.085 | 2.409 |
| near-empty512 | 6 | 6 / 24 | 1.353 | 0.119 | 0.151 | 2.182 |
| Wave512 | 2 | 10 / 68 | 6.524 | 0.177 | 0.147 | 11.588 |
| Wave512 | 4 | 10 / 68 | 5.164 | 0.169 | 0.149 | 17.081 |
| Wave512 | 6 | 10 / 68 | 5.570 | 0.201 | 0.276 | 16.681 |
| dense2048 | 4 | 10 / 544 | 145.045 | 0.225 | 0.258 | 568.736 |
| dense2048 | 6 | 10 / 544 | 147.809 | 0.266 | 0.268 | 779.523 |

More workers increase elapsed task overlap without guaranteeing a shorter tick.
For dense2048, six workers accumulate more task-span time than four while the
owner waits slightly longer. On a host exposing four CPUs this is consistent
with oversubscription/preemption, but the counters do not measure CPU execution
or prove a particular scheduling cause. Sparse and near-empty tasks expose
more scheduling cost relative to useful work than the dense workload.

`maximum_open_task_spans_cumulative` and `maximum_task_ns_cumulative` are
**lifetime maxima**, including cold and warmup work. They must not be described
as independent per-tick occupancy or warm maximum task duration. First-task and
completion-tail p95/p99/max distributions remain in the compressed receipt.

## Causal phase and observer findings

The instrumented one-worker pthread campaign assigns about 95.0% of Wave512
World time to Wave, 88.2% for representative1024, 84.2% for dense2048 and 93.6%
for the near-empty zero-Water scene. Current1024 instead assigns 95.7% to
material dispatch. Compatibility shows the same causal division: roughly
94.8%, 88.7%, 86.7% and 94.4% Wave respectively, and 95.3% material dispatch
for Current. These are ratios of summed stage time to summed World time, not
ratios of independently selected medians.

The generic `visited_cells` counter does not include Wave traversal.
Wave512 reports zero generic visited cells while its Wave solver dominates
the measured tick. Do not label that counter total active simulation work.
The material fixtures and native body-mask fixture also do not execute Rapier.

Instrumentation is not free. In compatibility, empty512 pooled p50 increases
from 6.170 to 10.821 microseconds, about 75%; resting1024 increases from 7.605
to 11.207 microseconds, about 47%. At the same time, the instrumented dense
campaign is about 3.1% faster than the ordinary campaign in this sequential
run. That negative apparent overhead is evidence of measurement variability,
not a claim that reading clocks accelerates the solver. Use ordinary controls
for throughput and separate instrumented runs for causal decomposition.

That separation is needed across the worker sweep too: instrumented Wave512 at
two workers has a pooled p50 about14% above its ordinary counterpart in this
sequential campaign. This is an observed difference, not an isolated clock-cost
estimate. All worker/fixture observer ratios remain retained, including negative
ones; the heavy one-worker examples do not establish negligible overhead
everywhere.

## Compiler variants and memory

These are descriptive changes in pooled tick p50 against the ordinary O3
compatibility control. Positive means slower. All listed variant comparisons
passed the bounded corpus's physical, state and content hash gates.

| Fixture | O2 | LTO | SIMD |
|---|---:|---:|---:|
| current-mixed1024 | +11.5% | -1.7% | -0.5% |
| dense2048 | -3.4% | -2.6% | -1.7% |
| near-empty512 | -8.0% | +1.6% | +1.1% |
| representative1024 | -1.1% | -2.4% | -0.5% |
| sparse2048 | -5.7% | +0.7% | +1.5% |
| wave512 | -0.9% | +1.3% | +1.6% |

O2 helps the near-empty and sparse scenes in this run but slows Current1024 by
11.5%. LTO and SIMD do not produce a uniform win. These two-repeat sequential
campaigns justify retaining the results, not changing a product compiler
default. Their ratios are intentionally identified as pooled-p50 ratios; the
separate comparison files use their own per-repeat statistic.

Linear memory capacity is 134,217,728 bytes for the listed 512/1024 controls,
and 193,331,200 bytes for the compatibility 2048 controls. Pthread sparse2048 at
six workers reaches 231,997,440 bytes versus 193,331,200 bytes at one, two and
four workers. Those are observed WASM linear-memory capacities. They are not
live allocator usage, physical process commitment, or evidence of a leak.
Every corpus receipt starts a new process; repeated-world memory behavior is
measured by the separate browser memory campaign.

The native ownership counters also distinguish cell/activity capacity from the
broader Current-side storage estimate and Wave-owned capacity. In the 2048
one-worker controls those report 33,619,968, 103,126,736 and 55,860,408 bytes,
respectively. Cell/activity capacity is already part of the broader estimate;
these columns must not all be added together. The estimate and vector capacities
do not supply a live allocator census or browser RSS. WASM process RSS is absent
in these receipts and remains explicitly unavailable.

## Consumption and remaining checks

WEB-RENAISSANCE-002 can consume the benchmark apparatus, strict receipt
validation and phase instrumentation independently. This evidence suggests
testing two and four workers under the actual browser workload, retaining a
serious compatibility profile, and treating Wave columns and Current material
dispatch as separate optimisation targets. No material law, save contract,
scheduler ownership, compiler default or worker policy changes here.

The restored artifacts and compressed distribution receipt now preserve cold
activation, full pool distributions and exact terminal hash strings, with the
compiler index mapping verified. Combine those with the separately identified app/browser
receipts for callback wait, fixed physics steps, Workbench processing,
presentation, GPU, memory replacement and event latency. The original dry-column
candidate's dense regression remains recorded in
[dry-column-experiment.md](dry-column-experiment.md); these ordinary controls do
not promote that candidate or its later short-circuit revision.
