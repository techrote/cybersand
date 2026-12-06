---
title: CI Renaissance runner scheduling evidence and bounded models
status: Historical evidence
document-kind: audit
scope: Original fan-out recovery, shared-capacity scenarios and provisional planning changes
last-reviewed: 2026-12-02
---

# Runner scheduling

**Retain production Linux/Windows caps 8/8 and Native cap 6.** The historical
higher-cap experiments are informative but do not establish a contemporary
account-wide performance gain. The actual current planner candidate improves
long-case placement while retaining the minimum 36 Linux/34 Windows shard
population. Its admission remains **PERFORMANCE HOLD** pending prospective
exact-source hosted execution and both independent coverage reducers.

## Recovered historical fan-out

The [historical register](historical-experiment-register.json) retains complete
original job inventories, observed phase boundaries, actual simultaneous peaks,
source and tested-merge identities, original failed jobs, runner costs and
SHA-256-verified plan/timing/coverage artifact IDs. All five campaigns contained
338 Linux and 315 Windows cases in 24/23 shards. Current main contains 565/533
cases in 36/34 shards, so the historical population is not a modern baseline.

| Original run | Literal caps L/W | Observed shard span L/W | Actual peak L/W | Workflow interval | Latest-attempt runner-min |
|---|---:|---:|---:|---:|---:|
| [44967549040](https://github.com/techrote/cybersand/actions/runs/44967549040) | 8/8 | 10m17s / 13m23s | 8/8 | 21m13s retry execution; 37m03s event→updated | 175.850 |
| [44974802645](https://github.com/techrote/cybersand/actions/runs/44974802645) | 12/12 | 7m31s / 10m05s | 12/12 | 16m50s | 169.533 |
| [44977849960](https://github.com/techrote/cybersand/actions/runs/44977849960) | 16/16 before policy repair | 6m36s / 9m28s | 16/16 | 15m04s | 169.550 |
| [44984940287](https://github.com/techrote/cybersand/actions/runs/44984940287) | 16/16 corrected | 11m15s / 15m16s | 9/16 | 20m22s | 166.750 |
| [44989006830](https://github.com/techrote/cybersand/actions/runs/44989006830) | 14/18 | 6m38s / 8m10s | 14/18 | 23m20s | 178.067 |

Workflow intervals use original creation/update timestamps, except the clearly
labelled successful-retry execution interval in the first row. Job durations
exclude skipped metadata. They are unweighted measured runner time, not billed
minutes. The baseline's original failed execution consumed another 1,183
seconds: its complete two-attempt cost is 11,734 seconds, or 195.567 minutes.
The failed planner, Windows coverage job and Linux aggregate job are
retained. Reporting only the successful retry would hide those costs.

The often-cited 15m04s 16/16 observation predates the policy repair. The original
[12/12 documentation job](https://github.com/techrote/cybersand/actions/runs/44974802604)
and [pre-repair 16/16 job](https://github.com/techrote/cybersand/actions/runs/44977850017)
both failed the workflow inventory/scheduling audit; the
[corrected 16/16 documentation job](https://github.com/techrote/cybersand/actions/runs/44984940236)
passed. Corrected policy does not imply the earlier timing applies to its run.

Actual corrected Linux concurrency reached nine despite a cap of sixteen.
The asymmetric experiment shortened the shard spans, but its Linux build took
639 seconds and its final-shard-to-Linux-coverage tail took 357 seconds. Its
whole workflow consequently took longer. In the 12/12 run the Windows coverage
tail was 183 seconds. More matrix admission cannot remove those dependencies.

The asymmetric head's Documentation/provenance job also passed. Its
[co-triggered Native workflow](https://github.com/techrote/cybersand/actions/runs/44989006707)
completed in 2,008 seconds (33m28s), later than GDExtension's 1,400 seconds, and
used 5,432 runner-seconds across eight executed jobs. The co-triggered Palette
and Documentation workflows completed in 450 and 531 seconds. These are
original metadata observations on the same API PR head; they do not independently
authenticate those other workflows' tested merge sources or behavioural
artifacts. The higher GDExtension fanout therefore does not demonstrate earlier
completion of all ordinary results for that historical head.

PRs #731, #735 and #739 remain open and unmerged in recovered metadata; the
accepted current workflow retains 8/8. CPU models, dispatch, source/workflow
changes, experimental gate failures and the retry baseline differ. The table
supports targeted investigation, not a causal speedup or a blanket cap increase.

## The offline model

`tools/ci/ci_schedule_model.py` consumes original attempt metadata, complete
paginated jobs and a two-platform source-derived plan. Optional case telemetry
must cover every expected case exactly once with successful natural completion.
The tool rejects missing/duplicate shard IDs, wrong run/attempt/API source,
changed platform source/tree, incomplete execution, failed shards, invalid
clocks and retained jobs that predate the claimed original producer attempt.

It reschedules unchanged complete jobs under explicit literal per-platform
caps, shared slots, fixed background occupancy and dispatch-order assumptions.
It preserves measured build/plan readiness. Completion frees a slot before a
same-instant dispatch. It reports occupancy, per-platform waiting/finish skew,
constant runner work and optional fixed reducer-tail projections. It never
dispatches jobs, sets production policy or grants qualification.

Input hashes describe the same byte snapshots that are parsed. Independent
review exposed a collector replacement window in the first implementation;
the corrected tool reads each input once. The deterministic control replaces
a 30-second Linux job inventory with a 29-second version on a second read.
The corrected result reads once, models 30 seconds and binds the original hash.

Example, after collecting complete originals and the exact plan:

```bash
python3 tools/ci/ci_schedule_model.py \
  --run original-attempt.json --job-pages jobs-page-1.json jobs-page-2.json \
  --plan execution-plan.json --telemetry current.jsonl --attempt 1 \
  --caps 8:8 --caps 12:12 --caps 16:16 --caps 14:18 \
  --slots 40 --reserved 6 --order observed --output schedule-model.json
```

The existing `ci_run_metrics.py` supplies shared timestamp, grouping and
occupancy semantics. Its current-name Windows correction is a dependency of
the cumulative candidate. No duplicate independent definition of hosted cost
has been introduced.

## Shared-capacity sensitivity

The same-source clean accepted-#845
[run 46763740858](https://github.com/techrote/cybersand/actions/runs/46763740858)
provides complete successful original job durations. Its tested merge source
is `27f017d05ac48d8a915bb1ae66a6d3f4ba9aef9a`. Actual shard spans were 2,017 seconds
Linux and 2,024 seconds Windows. Median job creation-to-start was 920.5 and
987.5 seconds. Those API intervals combine matrix admission, provider dispatch
and other contention; they do not identify account-wide capacity causation.

The following are **modelled final-shard times from attempt start**, with
observed job durations/order and readiness fixed. They exclude provider delay,
modelled reducer contention and other required workflow gates.

| Assumed occupied slots out of 40 | Available to this regression model | 8/8 | 12/12 | 16/16 | 14/18 |
|---|---:|---:|---:|---:|---:|
| 6 | 34 | 1696 s | 1463 s | 1344 s | 1372 s |
| 14 | 26 | 1696 s | 1463 s | 1391 s | 1409 s |
| 24 | 16 | 1696 s | 1613 s | 1541 s | 1541 s |
| 28 | 12 | 1998 s | 1886 s | 1886 s | 1886 s |
| 32 | 8 | 2547 s | 2547 s | 2547 s | 2547 s |

Each scenario executes the same 16,371 regression runner-seconds. Modelled
runner-minute change is exactly zero by construction. The 8/8 model's 1,696
seconds is already much shorter than the observed last shard at 2,738 seconds;
that difference is omitted real-world waiting, not an engineering saving.

The six-slot scenario conservatively holds a possible six-family Native
population throughout; it is neither an actual reservation nor a prediction
that all six families overlap every regression shard. Existing 8+8+6 allows
22 routine regression/native jobs for one source, before builds, documentation,
palette and reducers. Two concurrent sources can request 44 such slots before
other repositories. The reported 40-slot owner capacity is shared. It is not
a repository guarantee or a limit of 22. Raising 16/16 while reserving six
would request 38 routine slots for one source and leave little shared slack.

## Candidate and prospective admission

The [registered planner correction](regression-sharding.md) uses six frozen
long-case hints and a source-derived indivisible-unit planning target. It keeps
all cases, flags, dependencies, full watchdogs, sixteen-case capacity and both
independent reducers. Offline assignment results include an adverse sensitivity
case; no hosted improvement is claimed. Main was inspected before hint freeze
and is explicitly not a blind holdout.

Select any hosted cap comparison centrally after checking active programmes.
Run one bounded candidate/control sequence, with frozen source/workload and
complete original artifacts. Record actual simultaneous jobs, build readiness,
platform tails, original failures, retry cost, queue/provisioning ambiguity and
full required gates. Leave caps unchanged until benefit and shared-capacity
effects justify a narrow named-job policy change. Reversal of this lane's
planner is its single implementation commit; the offline tool can remain as
read-only diagnostic infrastructure.
