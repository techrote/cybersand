---
title: Material Renaissance 002 performance investigation
status: Current
document-kind: evidence
scope: Retained #813 attribution, controlled diagnostics and source-matched MR002 performance with unresolved tail review
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [../material-renaissance/performance-results.md, ../material-renaissance/performance-registration.md]
---

# Material Renaissance 002 performance investigation

**Disposition: HOLD remains.** The failed #813 result is substantially better
localized, and a separately owned engine optimization has a useful measured
interaction. The diagnostic investigation does not replace the registered campaign, dismiss
its failure as noise or change its 95% threshold. Both source-matched
MR002 campaigns below pass all 12 median/identity gates and retain their separate
**HOLD_FOR_TAIL_REVIEW** dispositions.

## Protected source and original observation

Live intake on 30 November 2026 verified accepted main
`2e8d81dd9510657e537e52a6e9e493e9576bf89c` and open Draft
[PR #813](https://github.com/techrote/cybersand/pull/813), head
`b9f3e0f579a63b286a9cbf77968578debb0988c0`. Its qualified runtime source remains
`41da04299612101cebc5df9787a697329177d653`; the closing documentation commit did
not change its execution inputs. This performance investigation adds no native
hot-path optimization. Separately audited catalogue/capability and fallback
corrections are recorded in [catalogue closure](catalogue-closure.md).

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


## First corrected-source registered campaign

The complete unchanged registered matrix was executed for
`f0b331c7a04dcf0cb62b1583ffb54f3e61e5f0e4` against accepted main
`2e8d81dd9510657e537e52a6e9e493e9576bf89c`, in
[run 46547506225](https://github.com/techrote/cybersand/actions/runs/46547506225),
attempt 1, job 142302029895. It contains **108 processes and 156,672 measured
semantic ticks**, with all original rows and intervals retained. Execution ran
2026-12-01 00:47:38.669498–01:03:33.310953 UTC. The runner reported Intel Xeon
6975P-C, four logical CPUs, Linux 7.0.0-1018-aws and GCC 13/O2.

**All 12 median-throughput and physical-tuple identity gates pass. The original
overall disposition remains HOLD_FOR_TAIL_REVIEW.** A successful Actions job
therefore does not imply unqualified performance acceptance.

Each distribution below is the minimum, median and maximum of all three original
process throughputs. Full-precision values, repeat order, per-process latencies,
resource counts and actual worker topology remain in the independent review.

| Workload | Side | Requested workers | Baseline min / median / max (ticks/s) | Candidate min / median / max (ticks/s) | Retention |
|---|---:|---:|---:|---:|---:|
| sparse_rest | 512 | 1 | 1047333.01 / 1058025.57 / 1062718.28 | 1035934.22 / 1045018.72 / 1048535.74 | 98.770649% |
| sparse_rest | 512 | 4 | 694679.88 / 997273.32 / 1020929.30 | 972497.04 / 977227.68 / 979727.58 | 97.989955% |
| sparse_rest | 1024 | 1 | 254089.56 / 256811.36 / 257861.53 | 253998.60 / 256421.86 / 258149.77 | 99.848332% |
| sparse_rest | 1024 | 4 | 242483.83 / 242893.54 / 246501.54 | 240788.83 / 240940.01 / 242340.52 | 99.195727% |
| sparse_rest | 2048 | 1 | 54896.43 / 57210.35 / 58198.02 | 55618.17 / 56118.82 / 57751.97 | 98.092077% |
| sparse_rest | 2048 | 4 | 53857.83 / 54617.59 / 54723.64 | 55425.82 / 55671.15 / 55759.72 | 101.928960% |
| active_liquids | 512 | 1 | 121.78597 / 122.38860 / 122.53938 | 121.30423 / 121.92923 / 122.39567 | 99.624667% |
| active_liquids | 512 | 4 | 239.39874 / 248.01269 / 248.85477 | 246.01760 / 248.99905 / 249.49149 | 100.397705% |
| active_liquids | 1024 | 1 | 30.37975 / 30.50132 / 30.55922 | 30.41085 / 30.50283 / 30.51564 | 100.004982% |
| active_liquids | 1024 | 4 | 65.67655 / 65.69473 / 65.73088 | 64.77746 / 65.14294 / 65.22501 | 99.160076% |
| active_liquids | 2048 | 1 | 7.48406 / 7.51454 / 7.60692 | 7.53187 / 7.53281 / 7.62565 | 100.243056% |
| active_liquids | 2048 | 4 | 16.37545 / 16.39585 / 16.52518 | 16.29191 / 16.32927 / 16.37617 | 99.593901% |

The former 2048²/four-requested-worker row retains **101.928960%** on this source.
Every sparse-rest process observes zero material workers, zero visited cells,
zero scheduled cores and 4,096 zero-work ticks. Every active-liquid process
observes its requested one or four workers, with identical visited counts and
final physical tuples. All 24 group reductions and 12 candidate worker-parity
comparisons reproduce from the original raw rows.

The raised tail flag is the **1024² sparse-rest/four-requested-worker p99**
comparison. Original process p99 values are 2.830, 2.832 and 3.614 microseconds
for baseline, and 3.109, 3.925 and 3.870 microseconds for candidate. The ratio of
medians is **1.3665254237**, above the unchanged 1.10 review threshold; the absolute
difference is **1.038 microseconds**. These six processes all perform zero
material work. A secondary epoch-reset/ordinary-interval partition is retained,
but every original interval remains in the registered gate. No significance,
causal engine regression, or noise-only explanation is inferred from three
repeats per role. The tail flag is not waived.

The baseline binary SHA256 remains
`2815612f2ae26a5efe6fdd7aafa924c27603fb2dac691929eb674b7330b17404`;
the candidate SHA256 is
`11f731a29a95ad21c112243f89cb2432268bf08737c414ddaf1d5ea4c50c499b`.
The unchanged apparatus LF SHA256 is
`48d2030ae7fc59c85044c38077bad2a6323c85cd3f7c20269f95d92e489692e3`.
Executable identities are original campaign metadata; the independent artifact
reviewer did not read or execute executable payloads.

Original `performance.json` and `performance.runs.jsonl` are preserved
byte-for-byte in [hosted f0b evidence](evidence/hosted-f0b331c7/campaign-manifest.json).
The 272,887-byte original ZIP, artifact 15439792818, has SHA256
`11393eb4dac2564161e73cea304a683940c8cbc0e250d0b43f7e414f2bbb2d53`.
The [independent review](evidence/f0b331c7-performance-independent-review.json)
validates ZIP identity, exact process coverage, every raw interval and native
percentile, unchanged reduction, all state identities and original disposition.

The separate 36-process authored-gallery campaign is recorded in
[gallery costs](gallery-costs.md). All 24 early/later final tuples, complete
material-count arrays and Water totals equal the retained original local
summary after the capability correction. Different hosts/compiler versions
prevent interpreting their timing differences as a controlled speedup.

The follow-up Capillary Orchard change is an **authored geometry revision**:
it uses 486 edits and removes 816 Fibre cells from the initial composition.
It leaves native laws and the registered apparatus unchanged, but receives a
new full source-matched campaign for evaluator custody. This f0b campaign remains
separate and must not be relabelled or substituted for that later source.


## Current authored-geometry registered campaign

The source-matched campaign for `76d8433f4cb49c8ea0702c97638c51df51d185d1`
ran in [run 46552888724](https://github.com/techrote/cybersand/actions/runs/46552888724),
attempt 1, job 142320530989, from 2026-12-01 01:25:37.238850 to
01:50:47.551196 UTC. Its **108 processes and 156,672 measured ticks** are
complete. Every original median/identity gate passes again, and the original
overall disposition again remains **HOLD_FOR_TAIL_REVIEW**.

This runner reports an AMD EPYC 9V74 80-Core Processor with four logical CPUs
and Linux 7.0.0-1020-azure. The earlier f0b campaign used Intel Xeon/AWS.
**Both baseline and candidate executable hashes are exactly the same in the two
campaigns.** The compiler/apparatus and complete registered matrix remain
unchanged. The gallery geometry revision does not alter these registered scenes.

| Workload | Side | Requested workers | Baseline min / median / max (ticks/s) | Candidate min / median / max (ticks/s) | Retention |
|---|---:|---:|---:|---:|---:|
| sparse_rest | 512 | 1 | 977519.91 / 980241.53 / 982090.99 | 885365.49 / 968522.77 / 988453.96 | 98.804503% |
| sparse_rest | 512 | 4 | 802530.64 / 942939.93 / 949117.70 | 925750.97 / 937767.80 / 944779.31 | 99.451488% |
| sparse_rest | 1024 | 1 | 256931.65 / 257740.67 / 258274.95 | 256488.68 / 256726.76 / 258348.83 | 99.606618% |
| sparse_rest | 1024 | 4 | 254792.98 / 254811.29 / 255394.48 | 253545.18 / 254779.72 / 255087.79 | 99.987609% |
| sparse_rest | 2048 | 1 | 53260.00 / 54686.37 / 55070.22 | 53417.72 / 54210.04 / 54509.16 | 99.128973% |
| sparse_rest | 2048 | 4 | 53794.51 / 54166.96 / 55065.74 | 53775.12 / 54093.87 / 54175.29 | 99.865056% |
| active_liquids | 512 | 1 | 69.21717 / 75.14673 / 75.88217 | 73.95195 / 74.24411 / 74.57312 | 98.798850% |
| active_liquids | 512 | 4 | 151.51500 / 151.86530 / 154.14565 | 153.65549 / 156.01576 / 157.67838 | 102.732984% |
| active_liquids | 1024 | 1 | 16.91770 / 16.92957 / 18.47144 | 18.39984 / 18.42516 / 18.45466 | 108.834174% |
| active_liquids | 1024 | 4 | 40.58978 / 40.77765 / 40.81688 | 40.35927 / 40.47132 / 40.47503 | 99.248795% |
| active_liquids | 2048 | 1 | 4.42279 / 4.57756 / 4.79804 | 4.36878 / 4.69957 / 4.71673 | 102.665553% |
| active_liquids | 2048 | 4 | 10.09392 / 10.10816 / 10.11164 | 9.96051 / 9.98906 / 9.99490 | 98.821796% |

The original 2048²/four-requested-worker blocker row retains **99.865056%**.
All sparse processes still report zero material workers, visits and scheduled
cores throughout their 4,096 measured ticks. Active-liquid processes observe
exactly one or four workers as requested. All 24 group reductions, deterministic
repeat identities and 12 candidate worker-parity comparisons reproduce.

The two new tail flags are:

| Sparse workload | Baseline process p99 values (microseconds) | Candidate process p99 values (microseconds) | Ratio of medians | Absolute median increase |
|---|---|---|---:|---:|
| 512², one requested worker | 0.791 / 0.791 / 0.792 | 3.325 / 1.302 / 0.782 | **1.646018** | 0.511 microseconds |
| 512², four requested workers | 0.811 / 0.791 / 1.543 | 1.292 / 0.791 / 1.162 | **1.432799** | 0.351 microseconds |

The earlier 1024²/four-worker flag is not raised in this run (p99 ratio 1.067705),
but its original 1.366525 observation remains retained and is not retrospectively
waived. The new small absolute increases likewise do not justify changing the
registered 1.10 review policy. Both original reports retain their HOLD disposition.

The same executable bytes produce different row/tail outcomes on different
hosted hardware. This supports context dependence and preserves the practical
uncertainty already identified; it does not establish statistical significance,
a noise-only explanation, or a production engine optimization. No row or campaign
was chosen to clear another result.

The original 201,632-byte registered ZIP is artifact 15442334059, SHA256
`2f839a134c458cd3da81e8bd37ccaf7ca506ce4a6059b839a3b67d0b66071cf7`.
Its complete original `performance.json` and `performance.runs.jsonl` are
preserved under `evidence/hosted-76d8433f/registered/`.
The [source-specific independent review](evidence/76d8433f-performance-independent-review.json)
retains full-precision distributions, original latency/resource counts, binary
comparison, every observed topology, exact identities and both campaigns' flags.
The [custody manifest](evidence/hosted-76d8433f/campaign-manifest.json) also binds
the separate 36-process current-gallery measurements. No executable payload was
read or run by this independent review.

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

The original local executor was lost. Its `/tmp/mr002-performance` ZIP copies,
six executables, build logs, assembly, diagnostic patch and complete local tick
files are **no longer available**. The checked-in registration, source identities,
summaries and every process partition remain; hashes do not reconstruct missing
raw intervals. Historical hosted artifacts listed above retain their own original
intervals while available. The local diagnostic alone grants no publication claim.

For both source-matched hosted campaigns, original registered and gallery
JSON/JSONL files are stored byte-for-byte in Git under `evidence/hosted-f0b331c7/`
and `evidence/hosted-76d8433f/`, alongside original identities and custody manifests. This durable record does not
depend on the transient executor or 90-day Actions artifact lifetime. No missing
historical raw data has been fabricated or silently replaced.

**Remaining uncertainty:** no hardware-counter attribution was obtained; exact
host/cache/allocator contribution and the possible 32-byte `World` layout effect
remain unisolated. The observed O3 ordinary-tick difference remains unresolved.
There is no exact-source shipped-extension throughput, Windows/GPU or physical
owner result in this lane. Source clarity and a practical convergence direction
improved; the production performance HOLD remains honest.
