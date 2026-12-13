---
status: Historical evidence
---

# Current-source owned and legacy throughput

Date: 2026-12-03. Linux headless execution. Draft/HOLD.

The ownership throughput penalty remains. With the current cumulative committed
application and identical pinned native/backend libraries in both routes, the
median owned/legacy semantic throughput ratio is **0.953612** across the original
38 profiles. Eighteen profiles remain below 0.95; the minimum is 0.738612 for
one-worker active Sand. This does not demonstrate elimination of the previously
reported approximately 0.962 penalty, or legacy-equivalent interactive capacity.

All 304 processes pass the unchanged physical predicates and complete naturally.
An independent readback verifies 250,584 reported checks, 54,720 measured native
ticks, 73,920 total native ticks/mechanical steps, and exact original observation
arrays across both routes and all four repetitions. Five synthetic reader
corruption controls are detected. These are separate evidence-integrity controls,
not additional actual-engine physical cases.

The [measurement receipt](../../../tools/rapier_mechanical_consumers/evidence/owned-legacy-pinned-linux-20261203.json)
contains the independent readback, all 38 paired profiles, per-process p50/p95/p99/
worst phase latencies, ratios, process durations and source/runtime identities.

## Matched boundary

Application source is `19df326225d0df857be8db62b0039d379b28b145`; apparatus source is
`dd83432bc268008682589eee58c2d16a66027110`. The target checkout is an isolated
committed snapshot, separate from the principal's ongoing edits. Both routes use
the same application snapshot, Godot 4.7, selected Rapier addon 0.35.2/core 0.35.1
and pinned native candidate:

| Component | SHA-256 |
| --- | --- |
| Godot executable | `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75` |
| Selected repaired Rapier | `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e` |
| Pinned native | `0123a1665f2311ce84cb9010aca1dc1c13151aafaab132280c5092bef2131cc0` |

All compiled native/backend inputs match the measured application. The original
nineteen-profile production workload is unchanged, with native workers one/four
and four interleaved ABBA repetitions. This retains empty and free populations,
cold and settled fragments, Sand, articulation, vehicle and breakup proxies,
terrain removal and the wide-world case. The zero-body historical control
intentionally steps an empty real space without admitting either bridge.

The original transaction timer includes command delivery, solver/owner work,
native packing/preparation, native evolution and native-result application.
Its sampled observation consumer remains outside that timer, exactly as in the
historical apparatus. Consequently this comparison cannot establish inclusive
consumer cost, new segmented-route performance or graphical Workbench FPS. The
separate interval campaign measures inclusive segment coordination and demand.

## Results and adverse profiles

| Original profile | Owned/legacy, one native worker | Owned/legacy, four native workers |
| --- | ---: | ---: |
| population_0 | 1.109876 | 1.074590 |
| population_1 | 0.955435 | 0.804816 |
| population_3 | 0.771749 | 0.826016 |
| population_6 | 0.799645 | 0.946113 |
| population_12 | 0.802987 | 1.274987 |
| population_32 | 1.707961 | 1.022248 |
| population_64 | 0.989801 | 0.944936 |
| population_128 | 0.831939 | 0.980795 |
| population_256 | 0.889514 | 1.080665 |
| cold_6 | 0.860744 | 1.057598 |
| sand_cold | 0.954970 | 1.030557 |
| sand_active | 0.738612 | 1.115065 |
| fragments_cold | 0.827367 | 0.894952 |
| fragments_settled | 0.994171 | 0.914876 |
| articulated | 0.988692 | 0.952255 |
| vehicle | 0.899856 | 1.028775 |
| breakup | 0.972567 | 1.001786 |
| terrain_removal | 0.834875 | 0.990229 |
| wide_world | 0.910098 | 0.936459 |

Ratios divide the median of four owned-process throughputs by the median of four
legacy-process throughputs. Repeat-paired ratios are also retained. Shared-host
contention was not controlled; load average changed from 1.62 to 2.70. The large
positive 32-body result and adverse profiles both remain in the record. Neither
direction is silently filtered to obtain a favourable aggregate.

| One-worker profile | Legacy → owned bridge p50, µs | Owned publication p50, µs | Legacy → owned transaction p50, µs |
| --- | ---: | ---: | ---: |
| Active Sand, 32 bodies | 222.75 → 278.25 | 20.50 | 2,579.75 → 2,616.00 |
| Settled fragments, 64 bodies | 142.25 → 202.25 | 24.00 | 883.00 → 939.25 |
| Free population, 256 bodies | 880.00 → 1,064.00 | 88.50 | 5,133.00 → 5,370.50 |

These are medians of the four per-process medians, not pooled percentiles.
Active Sand's severe throughput ratio is accompanied by similar median native
tick cost (1,943 → 1,922.5 µs) but substantially different transaction tails:
median process p99 is 6,836.7 → 25,030.4 µs and worst is 66,494 → 130,070 µs.
The entire aggregate slowdown therefore cannot be attributed to a measured
deterministic owner instruction cost. The bridge/publication excess is a concrete
target for a separate invariant-preserving implementation experiment.

The historical completion run retained an owned/repaired-legacy ratio of
0.958056 on Linux and 0.942160 on Windows, with 17/38 and 21/38 adverse profiles,
respectively. See the original
[completion comparison](../../../tools/rapier_production/completion-five-way-46973099518.json).
Those runtimes, hosts and sources differ from this run. The new result establishes
remaining current overhead; it does not establish a causal historical speedup or
slowdown. Windows current-source results require their own hosted execution.

## Custody and independent readback

The external `owned-legacy-pinned-linux-20261203.zip` preserves 1,524 original
files plus an immutable member inventory, including every original process
receipt, configuration, stdout/stderr, result, timing sample and independent
readback. Size is 3,219,630 bytes; SHA-256 is
`ef9feb2985adeb90a27e41ab222c1472ad833c70fef0b89d95da9b349d5d45d6`.
The archive remains outside repository source for CI artifact custody; durable
publication is pending at this checkpoint. The apparatus checkpoint is also
recoverable from the external source bundle recorded with the
[interval receipt](interval-numerics-and-populations.md).

After extraction, the independent reader checks original receipts, counters,
complete populations, literal observation arrays, immutable hashes and all
latency/ratio recomputations. It requires explicit source, apparatus, summary
and runtime identities rather than trusting the campaign's success flag:

```sh
python tools/rapier_mechanical_consumers/inspect_owned_legacy.py \
  --campaign EXTRACTED/owned-legacy-pinned-01 \
  --expected-source 19df326225d0df857be8db62b0039d379b28b145 \
  --expected-apparatus dd83432bc268008682589eee58c2d16a66027110 \
  --expected-summary-sha256 49b38f39cbfbaaedd911c380c74c76df2d73fd19a8aad86aaf105922e6090b74 \
  --expected-native-sha256 0123a1665f2311ce84cb9010aca1dc1c13151aafaab132280c5092bef2131cc0 \
  --expected-backend-sha256 e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e \
  --output NEW_READBACK_JSON
```
