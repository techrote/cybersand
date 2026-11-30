---
title: Material Renaissance 002 performance investigation
status: Current
document-kind: evidence
scope: Retained #813 sparse-rest attribution and separate controlled diagnostics; no runtime promotion
canonical-for: []
last-reviewed: 2026-11-30
related-documents: [../material-renaissance/performance-results.md, ../material-renaissance/performance-registration.md]
---

# Material Renaissance 002 performance investigation

**Disposition: HOLD remains.** The failed #813 result is substantially better
localized, and a separately owned engine optimization has a useful measured
interaction. This investigation does not replace the registered campaign, dismiss
its failure as noise, change its 95% threshold, or qualify new material source.

## Protected source and original observation

Live intake on 30 November 2026 verified accepted main
`2e8d81dd9510657e537e52a6e9e493e9576bf89c` and open Draft
[PR #813](https://github.com/techrote/cybersand/pull/813), head
`b9f3e0f579a63b286a9cbf77968578debb0988c0`. Its qualified runtime source remains
`41da04299612101cebc5df9787a697329177d653`; the closing documentation commit did
not change its execution inputs. This lane changes no native production source.

The retained campaign 7 comparison has baseline/candidate medians
52,946.3013854 / 49,932.8223119 semantic ticks/s, or **94.30842382820159%**.
The unchanged gate requires at least 95%. All its original 108 processes and
156,672 measured ticks remain evidence, including the failed row. Earlier local
O3 failures and hosted campaign 4 tail flags remain in the
[predecessor record](../material-renaissance/performance-results.md).

The original artifacts were downloaded and SHA256 verified:

| Campaign | Original artifact | ZIP SHA256 |
| --- | --- | --- |
| 3 | [15404742682](https://github.com/techrote/cybersand/actions/runs/46471121778/artifacts/15404742682) | `a5257baf95ed6a254ebbcf5f0f9e84796e60850489a23a73d320b1d6d3ead729` |
| 4 | [15405498461](https://github.com/techrote/cybersand/actions/runs/46475835140/artifacts/15405498461) | `67566cef2043f7f3a154f97b00767e1ea7c54cf7bcda116b43e27011e64fe9a6` |
| 5 | [15408649588](https://github.com/techrote/cybersand/actions/runs/46481541522/artifacts/15408649588) | `875e9f38fdca8e957f8319c15eb94962de0b9bdf5ab6885566b1c4d829d4214b` |
| 6 | [15410538485](https://github.com/techrote/cybersand/actions/runs/46484050943/artifacts/15410538485) | `094bdd77d196a82ed3bedf2e16715dba4eae418127e4bd395fde79d82f68d975` |
| 7 | [15412869458](https://github.com/techrote/cybersand/actions/runs/46491451278/artifacts/15412869458) | `eb6606ea62ab239abeac06448690164dbdaf766d352a3b0f732d2a4a96f35af5` |

## Where the failed time occurs

The byte update epoch wraps on absolute semantic ticks **256, 511, 766, ...**.
`World::begin_tick` then clears the epoch bits of every resident cell before
material dispatch. This is substantial owner-thread work even when all material
blocks sleep and the observed material-worker count is zero.

The original 4,096-tick measurement contains exactly 16 such ticks, only 0.390625%
of samples. Their cost can dominate aggregate throughput without dominating p95
or p99. The reducer classifies ticks by their absolute semantic index, not by
selecting large intervals. Every original interval remains in the throughput
denominator. It selects the same whole median process as the original gate.

For the failed 2048/four-requested-worker row:

| Original median process | All 4,096 intervals | 16 epoch-reset intervals | Other 4,080 intervals |
| --- | ---: | ---: | ---: |
| Baseline, repeat 2 | 77.36140 ms | 29.02028 ms | 48.34112 ms |
| Candidate, repeat 0 | 82.03021 ms | 34.00079 ms | 48.02942 ms |
| Candidate minus baseline | **+4.66881 ms** | **+4.98051 ms** | **−0.31170 ms** |

The aggregate deficit in this original row is entirely concentrated in
epoch-reset ticks; ordinary idle ticks slightly offset it. Across its three
processes, baseline reset totals range from 28.913 to 43.018 ms, and candidate
totals range from 28.958 to 40.184 ms. This identifies the location of the recorded
cost, but does not identify which hardware, scheduling or layout effect made
those reset ticks slower.

Independent source extraction found byte-identical bodies for `begin_tick`,
`finish_tick`, `gather_active_cores`, `tick_phased` and `tick` between accepted
main and #813. Hashes are retained in [idle-function-identity.json](idle-function-identity.json).
In the local GCC 14/O2 probes, the 102-byte machine-code slice implementing the
serial reset traversal is also identical; its absolute function address differs.
The [code identity record](epoch-loop-code-identity.json) retains both addresses,
slice bounds, bytes and hashes. This does not prove every instruction or runtime
memory address is identical, nor eliminate cache/data-layout sensitivity.

There is no evidence here of new material kernels executing on the failing
workload. Optimizing their chemistry would not address the observed location.

## Repeated historical binaries

All five retained hosted campaigns use the exact same baseline binary SHA256
`2815612f2ae26a5efe6fdd7aafa924c27603fb2dac691929eb674b7330b17404`
and candidate SHA256
`9545dd19bda193dfcc6e59d1915a2bfb2746568facde0e90f706ab15de139400`.
Their 2048/four-worker observations are:

| Campaign | Retention | Original row result |
| --- | ---: | --- |
| 3 | 98.7340% | PASS |
| 4 | 103.4733% | Median PASS; other original tail flags remain |
| 5 | 96.1308% | PASS |
| 6 | 104.9377% | PASS |
| 7 | 94.3084% | **FAIL** |

The [complete retained attribution](retained-performance-localization.json)
includes every original sparse process from these campaigns, all six sparse
groups per campaign, the original raw JSONL hashes, median selection and the
unmodified 95% decision. The reducer validates all **540 original processes and
783,360 measured ticks**, including active rows, before extracting sparse
attribution. No cross-campaign pooled mean or selected earlier pass clears
campaign 7.

This is direct evidence that the result varies with unchanged executable bytes.
It does not show that the material expansion has zero performance impact in all
builds or eliminate a smaller systematic regression.

## New controlled diagnostic

A separate [prospective registration](sparse-diagnostic-001-registration.json)
was written at 22:44:39.998261 UTC, before the first timed process. Execution ran
22:44:40.016968–22:47:07.923356 UTC. All **216 planned processes and 884,736 ticks**
completed. Every baseline/candidate setup and final physical tuple matched within
each group. The original registered matrix was not changed or represented as rerun.

This host is Linux x86_64, AMD EPYC 7763, GCC 14.2.0, with nine available logical
CPUs. Each process was pinned to the verified allowed set 5–8. Other mission
lanes paused compilation and simulation during the approximately 148-second
measurement window. This controls this team's concurrent work and CPU migration;
it does not establish exclusive host, NUMA, cache, memory-bandwidth or frequency
control. It is not the original hosted Xeon/GCC 13 machine or the owner's Windows
hardware.

The original apparatus was compiled identically for each role, separately under
`-O2` and `-O3 -DNDEBUG`, with common `-std=c++20 -pthread`. Every process uses
2048², 32 warmup ticks, 4,096 measured ticks and seed 807. Each comparison has nine
repeats, with baseline/candidate execution order alternating by repeat. No paired
processes run concurrently. Binary hashes, source hashes, command order and all
per-process partitions are retained in the [summary](sparse-diagnostic-001-summary.json)
and [source-input record](sparse-diagnostic-source-inputs.json).

| Comparison | Optimization | Requested workers | Median retention | Meaning |
| --- | --- | ---: | ---: | --- |
| Accepted main → #813 | O2 | 1 | 95.388% | Narrow descriptive comparison |
| Accepted main → #813 | O2 | 4 | **93.770%** | Shortfall reproduced in this environment |
| Accepted main → #813 | O3 | 1 | 106.766% | Different optimizer result |
| Accepted main → #813 | O3 | 4 | **85.672%** | Larger unresolved difference |
| #813 → identical #813 binary | O2 | 1 | 98.564% | Negative control |
| #813 → identical #813 binary | O2 | 4 | 101.951% | Negative control |
| #813 → identical #813 binary | O3 | 1 | 102.646% | Negative control |
| #813 → identical #813 binary | O3 | 4 | **94.599%** | Same bytes can cross the 95% comparison |
| #813 → isolated EP1v2 | O2 | 1 | 99.470% | Serial fallback |
| #813 → isolated EP1v2 | O2 | 4 | 144.903% | Parallel epoch-clear diagnostic |
| #813 → isolated EP1v2 | O3 | 1 | 104.111% | Serial fallback |
| #813 → isolated EP1v2 | O3 | 4 | 122.889% | Parallel epoch-clear diagnostic |

The same-binary negative control establishes sensitivity at the threshold's
scale in this environment. It is evidence about the apparatus/environment,
not proof that the original failed comparison was entirely noise. No statistical
significance or confidence level is claimed.

The O3/four-worker accepted/#813 result must also be retained: its selected
candidate process spends 64.406 ms on ordinary intervals versus 50.953 ms for
baseline, alongside 37.588 versus 36.427 ms at resets. That new observation is
not explained solely by reset cost. It prevents overgeneralizing the precise
campaign 7 localization to every compiler and every process.

## Production convergence boundary

The independent production-performance mission owns EP1v2 in
[PR #815](https://github.com/techrote/cybersand/pull/815), donor source
`06807a3a484738f612015458c3f61bd2a154814a`. This lane extracted **only** its
`World::begin_tick` epoch-reset hunk into an isolated diagnostic copy of #813.
No other #815 source, material dispatcher, catalogue, scheduler optimization or
production file was imported.

That implementation uses a bounded set of 16 worker tasks to clear sufficiently
large resident directories, then clears sparse outliers on the owner. The
serial fallback remains for small directories and absent worker pools. All clears
complete before material work. In the four-worker diagnostic, reset totals fall
40.078→15.295 ms under O2 and 32.186→17.284 ms under O3. This is a coherent reason
to evaluate the existing peer change during later convergence, rather than
inventing a competing epoch implementation in this materials mission.

The probe's `observed_workers` field counts **material dispatch**, not EP1v2's
maintenance tasks. It correctly remains zero in these sparse-rest processes;
it must not be used to claim the diagnostic's epoch clear ran without workers.

No EP1v2 production admission is implied here. Its owner retains responsibility
for wrap/alias verification, sparse/out-of-directory cases, masks, continuation,
Windows execution and its own complete gate. A future combined material source
still needs the original full registered matrix, source-sensitive regressions
and physical owner evaluation. This lane does not request a threshold change.

## Reproduction and retained gaps

The attribution tool is
[`performance_analysis.py`](../../../tools/material_renaissance_002/performance_analysis.py).
Download the original artifacts above and point `--runs` at each extracted
`performance.runs.jsonl`, followed by a fresh `--output` path. Five focused tests
exercise absolute wrap boundaries, non-largest spike attribution, complete
semantic coverage, false aggregates and whole-process median preservation:

```sh
python3 -m unittest discover -s tools/material_renaissance_002 -p 'test_performance_analysis.py' -v
```

The separate diagnostic runner is
[`sparse_diagnostic.py`](../../../tools/material_renaissance_002/sparse_diagnostic.py).
It expects six prebuilt binaries named `accepted-o2`, `accepted-o3`,
`predecessor-o2`, `predecessor-o3`, `ep1v2-o2`, and `ep1v2-o3`, and refuses an
existing output directory. Build the exact registered apparatus against
`world.cpp`, `material_rules.cpp`, `scheduler_geometry.cpp` and
`settled_world_discovery.cpp` from each recorded source, with the flags above.
EP1v2 means the one explicitly identified donor hunk, not the whole donor commit.

The session retains original ZIPs/raw JSONL, six executables, build logs, assembly
and the diagnostic patch under `/tmp/mr002-performance`; these local paths are
not public download URLs. The checked-in summaries bind those raw measurements
by hash and retain all process partitions, but do not contain every individual
local tick interval. The original hosted artifacts above provide every retained
historical interval. Full local raw evidence must accompany any later publication
claim that depends on this diagnostic; the diagnostic alone grants none.

**Remaining uncertainty:** no hardware-counter attribution was obtained; exact
host/cache/allocator contribution and the possible 32-byte `World` layout effect
remain unisolated. The observed O3 ordinary-tick difference remains unresolved.
There is no exact-source shipped-extension throughput, Windows/GPU or physical
owner result in this lane. Source clarity and a practical convergence direction
improved; the production performance HOLD remains honest.
