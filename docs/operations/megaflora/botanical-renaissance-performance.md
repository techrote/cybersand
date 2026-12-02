---
title: Botanical Renaissance performance evidence
status: Current
document-kind: evidence
scope: MEGAFLORA-002 registered material gates and separately scoped botanical costs
canonical-for: [megaflora002-performance]
last-reviewed: 2026-12-02
related-documents: [botanical-renaissance-mission.md, botanical-renaissance-atlas.md, botanical-renaissance-owner.md]
---

# Botanical Renaissance performance evidence

## Disposition

**Draft/HOLD.** The registered campaign for source `e098bbf6` passes its
unchanged numerical and identity gates, including its tail-review limits.
This is a source- and runner-specific result. The preceding campaign for
`edb56fd8` fails one active-liquid threshold despite using the same candidate
benchmark binary. All three reports and their lossless raw intervals are
retained below. The historical **94.3084% sparse-rest result remains a failed
observation against the unchanged 95% criterion**; a later passing campaign
does not rewrite that record.

These registered tests compare the accepted Material Renaissance checkpoint
`2e8d81dd9510657e537e52a6e9e493e9576bf89c`, not the MEGAFLORA-001 checkpoint.
The separate botanical cost campaign compares `19f98ffb` and records changed
morphology, population and resources explicitly. Its results must not be
substituted for the registered material gate.

## Registered campaigns, including negative results

| Source / hosted run | Host CPU, four logical runner CPUs | Minimum unchanged throughput retention | Minimum sparse-rest retention | Recorded disposition |
| --- | --- | ---: | ---: | --- |
| `a7927aad` / [46806734938](https://github.com/techrote/cybersand/actions/runs/46806734938) | AMD EPYC 9V74 | 96.7815% | 101.8741% | Numeric gates pass; tail review required |
| `edb56fd8` / [46809919736](https://github.com/techrote/cybersand/actions/runs/46809919736) | AMD EPYC 7763 | **93.3524%** | 102.1416% | **Gate failure** |
| `e098bbf6` / [46812216516](https://github.com/techrote/cybersand/actions/runs/46812216516) | Intel Xeon 6975P-C | 97.9918% | 102.3407% | Numeric and identity gates pass; no tail review |

Original reports: [attempt 1](evidence/registered-performance/attempt1/performance.json),
[attempt 2](evidence/registered-performance/attempt2/performance.json), and
[attempt 3](evidence/registered-performance/attempt3/performance.json).
Each adjacent `provenance.json` binds the source, original hosted ZIP digest,
artifact ID, report bytes and decompressed raw-interval digest.

Every campaign uses GCC 13, C++20, `-O2 -pthread`, the same apparatus for its
accepted/candidate pair, three repeats and alternating paired order.
Dimensions are 512², 1024² and 2048², with configured worker counts one and
four. Sparse rest measures 4,096 ticks. The other registered windows measure
128 ticks after 32 warm-up ticks; the separate changed mature-ecology workload
warms up for 1,024 ticks. Twelve unchanged groups are mandatory. Twelve
heavy-growth and mature-ecology groups are advisory because their development
law changed. All three campaigns have complete coverage, deterministic repeat
digests, and all twelve candidate worker-parity comparisons pass.

Attempt 1's tail exception is sparse rest at 1024² / one worker: its p99 ratio
is 1.334949, from 0.002063 to 0.002754 milliseconds. Its p95 ratio is 0.886867.
The 1.10 tail-review rule remains intact despite the small absolute interval.

Attempt 2's failed group is active liquids at 512² / four workers. Retention
is 93.3524%, with p95 and p99 ratios 1.2515 and 1.3022. The same candidate
binary SHA-256, `48e04e457fdca91f977aef094fb2ef7a58c9e5705e82905d2f4294e2d7420763`,
is recorded in attempts 2 and 3. The hosts differ. This observation does not
identify the cause or establish that the failure is harmless noise. Stable
cross-run performance acceptance remains a review item.

## Current registered unchanged workloads

The following table reads directly from attempt 3. Retention is candidate
semantic ticks/second divided by baseline semantic ticks/second. Tail ratios
divide candidate native tick duration by baseline duration; lower is faster.
No dormant ticks are mixed into the active-liquid groups.

| Workload | Cells per side | Configured workers | Throughput retention | p95 duration ratio | p99 duration ratio |
| --- | ---: | ---: | ---: | ---: | ---: |
| Sparse rest | 512 | 1 | 108.2067% | 1.0015 | 0.9872 |
| Sparse rest | 512 | 4 | 106.0599% | 1.0000 | 1.0071 |
| Sparse rest | 1024 | 1 | 102.3407% | 0.9704 | 0.7623 |
| Sparse rest | 1024 | 4 | 102.8765% | 0.9737 | 0.7914 |
| Sparse rest | 2048 | 1 | 104.7579% | 0.9737 | 0.9653 |
| Sparse rest | 2048 | 4 | 109.2583% | 0.9724 | 0.9796 |
| Active liquids | 512 | 1 | 97.9918% | 1.0184 | 1.0208 |
| Active liquids | 512 | 4 | 100.7942% | 1.0118 | 1.0361 |
| Active liquids | 1024 | 1 | 98.3150% | 1.0165 | 1.0276 |
| Active liquids | 1024 | 4 | 98.3792% | 1.0085 | 1.0319 |
| Active liquids | 2048 | 1 | 98.0950% | 1.0159 | 1.0126 |
| Active liquids | 2048 | 4 | 98.6132% | 1.0122 | 1.0233 |

The original reports retain semantic throughput, median/p95/p99 native tick
times, active blocks, actual observed workers, resident chunks, zero-work
ticks, process peak RSS and physical tuple hashes for both sides of every
comparison. Configured four-worker sparse rest may observe zero workers
because the scheduler has no work; that is not four-worker speedup.

## Botanical scale, maturity and memory

The source-bound native campaign exercises 512×512, 1024×512, 1024×1024,
2048×1024, 4096×1024 and 8192×1024 with monumental trees, forests and fungal
colonies. Its apparatus records every native tick and defines a resting tick
strictly as **both zero visited cells and zero active blocks**. Active and
resting windows are summarized independently. A requested window that exceeds
its budget is incomplete and fails; it is not shortened and called mature.

Controlled predecessor comparisons retain exactly matching authored rectangle
streams, resources, requested tick counts, compiler flags and apparatus
identity. The botanical law deliberately differs, so final populations and
heights must accompany timing. Worker comparisons require complete windows
and matching final content hashes. Damage observations require pre-cut rest
and keep wake-observer overhead separate from ordinary timing.

The [morphology atlas](botanical-renaissance-atlas.md) records mature isolated
fixtures. All ten woody captures end with zero visits and active blocks;
all ten fungal fixtures have zero visits over their final 64 ticks. This does
not make every composed landscape dormant. The exact authored
[megatransect and recovery captures](images/megaflora002-principal/README.md)
remain active after 16,384 and 8,192 ticks respectively. The 8192×1024
transect has 354,445 botanical cells, 68,207 last-tick visits and 178 active
blocks; its Water quantity remains 19,702,320 at all seven capture points.

Persistent PrecisionStorage remains eight bytes per cell. The new development
register uses existing state bits and adds no per-cell or per-organism
allocation. The transect probe reports 67,239,936 resident cell bytes and
111,669,680 owned storage bytes, including its fixed-capacity supporting
structures. These are **storage estimates, not process RSS**. Its aggregate
26.869 native ticks/second is concurrent local development evidence and is
not a controlled performance gain. Actual Workbench frame intervals include
software rendering and use a different timing scope.

## Evidence boundaries

No report here establishes physical Windows acceptance, GPU frame rate,
production eligibility or exact live-state continuation with Wave Flow.
The portable evaluator must carry its own source-bound performance status
and may remain available for owner exploration while marked HOLD. No
criterion is waived to produce that candidate.
