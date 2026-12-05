# Contemporary critical paths and measurement limits

The [machine baseline](current-baseline.json) authenticates accepted main
`7b991938a2b66e3d82e062873eac654eada02282`, complete API job pages and twelve
independently downloaded original artifact archives. This is one complete
campaign, not a statistical three-run baseline or a controlled speedup estimate.

| Route | Observed wall interval | Actual unweighted runner-minutes | Interpretation |
|---|---:|---:|---|
| Native, run 46772438057 | 22m52s | 84.5167 | All six families and aggregate passed |
| Documentation, run 46772438073 | 8m57s | 8.8833 | Full accepted-main run passed |
| GDExtension, run 46772438207 | 39m19s to registered required metadata; 40m06s through timing collection | 297.4500 | Includes original failed attempt and actual retry executions |
| Palette, run 46756720380 | 14m11s | 22.7833 | Older main source `164d5867`; excluded from same-source totals |

Native, Documentation and GDExtension together consumed **390.85 observed
runner-minutes**, with a combined peak of 23 simultaneous jobs. This describes
these recovered workflows only. It is not account occupancy, billable minutes,
an account-specific price or proof that all programme/physical gates passed.

## Retry cost and actionable failure

GDExtension attempt 1 executed 77 jobs for 17,419 seconds. Attempt 2 represented
79 jobs but actually reran only three: Windows shard 6, Windows coverage and
timing collection, adding 428 seconds. Its 74 retained executions account for
17,034 seconds of apparent duplicate work in a naive sum. The
[complete-history reduction](accepted-main-retry-cost.json) preserves both
original failures and counts each actual execution once.

The first observed failed step completed 568 seconds after the original event.
That observation is not inferred from the eventual green retry. Original Windows
shard 6 and the failed coverage reducer remain separate negative evidence.

Original process logs permit an earlier and more specific observation: the
case's 86-assertion, zero-failure footer was followed by process exit
`3221225477` (`0xC0000005`). The explicit failure reached the job log
**353.889 seconds** after the event. The shard completed at 573 seconds and the
original workflow failed at 1,668 seconds. These are different observability
boundaries; none proves the native fault's instruction or root cause. The fresh
retry's exit zero cannot relabel the original process as successful. See the
[original Windows failure review](windows-original-failure-review.md).

## Compilation attribution

| Original hosted producer | godot-cpp | Extension | Complete job |
|---|---:|---:|---:|
| Linux | 254.812s | 75.303s | 375s |
| Windows cross-build on Linux | 183.758s | 53.667s | 272s |

Subphase observations come from original timed-command receipts and verified log
hashes. Remaining job time includes preparation, checks, staging and artifacts.
Existing resource counters describe the wrapper only; their small RSS is not
compiler-tree peak memory. New experiments sample descendant RSS and host memory.

Serial extension compilation is a real opportunity, but only about 23% of the
combined dependency/extension phase. Halving it cannot halve a full workflow.
The larger pinned godot-cpp phase was measured independently: the fresh Linux
two/four/four/two population reduced mean compilation from 344.512 to 265.221
seconds (23.0153%) with equal complete archive/object/generated-input inventories.
Waited-child CPU rose 43.8309%. Conditional four-worker admission now requires
complete actual hosted CPU, memory, inherited cgroup and clean-source observations.
Unknown environments retain two; Windows remains two. This separate component
experiment cannot be added to extension measurements from other workers to claim
an observed whole-workflow saving.

Worldgen is the contemporary Native tail at 1,281 job-seconds, followed by TSan
at 1,200. Soliding reuse and independent worldgen showcases are already accepted.
Original #718 adds runner work and worsens first useful feedback for little wall
improvement. #721's approximately 1% local scheduling result is insufficient for
production adoption. The compilation dossier retains the original comparisons.

## Regression execution and preparation

The complete current population is **565 Linux cases in 36 shards and 533
Windows cases in 34 shards**. Both platform inventories are derived from source
and authenticated independently. Original historical scheduling campaigns used
653 total cases; their durations cannot be treated as a modern matched baseline.

| Accepted-main attempt 1 observation | Linux | Windows |
|---|---:|---:|
| First shard start to final shard completion | 1,102s | 1,316s |
| Aggregate shard runner-seconds | 7,314s | 9,106s |
| Original case execution seconds | 5,495.225s | 6,776.050s |
| Original import seconds | 334.696s | 518.312s |
| Time outside the timed regression wrapper | 1,395s | 1,621s |
| Checkout step sum | 893s | 1,119s |
| API queue/provisioning interval median | 386s | 439.5s |
| API queue/provisioning interval p95 | 828s | 976s |

The API does not expose an exact VM-provisioning boundary. Its job-created to
job-start interval includes scheduling and provisioning and must not be reported
as pure account queue time. Platform shard spans overlap and must not be added.
Windows finished 111 seconds after Linux in attempt 1. The Linux reducer then
took 57 seconds; the successful Windows retry reducer took 59 seconds. Waiting
between the final retry shard and completed Windows coverage was about 200
seconds, including 141 seconds before that reducer started.

The [runner-cost observations](runner-cost-observations.json) retain per-job and
per-case attribution. Original shard-zero checkout logs show Linux fetch at
17.163 seconds versus working-tree materialization at 2.545 seconds, and Windows
fetch at 19.170 seconds versus materialization at 5.243 seconds. Sparse working
tree materialization therefore cannot be assumed to eliminate checkout cost.
The separate checkout experiment preserves complete Git objects and source
ancestry; it excludes only a fixed historical archive inventory from the work
tree and measures acquisition and materialization independently.

## Selection and sensitivity

The bounded extension compiler has same-worker, counterbalanced observations on
both target platforms. Linux extension means were 87.087 seconds serial and
47.649 seconds with two drivers; Windows means were 72.844 and 43.724 seconds.
These are **45.286% and 39.976% build-stage wall reductions**, not whole-workflow
speedups. Full runtime bytes match across all four arms on each successful
worker. Child CPU increased by 16.109% and 37.246%; this is an explicit throughput
versus CPU tradeoff, with observed aggregate compiler-tree RSS below 1.4 GB.

The initial Windows population failed byte equality because random temporary
output suffixes appeared in PE metadata. Its failure remains original evidence.
The corrected proof uses the routine DLL basename in a private temporary
directory and publishes the complete result atomically. It neither normalizes
different runtime bytes nor relaxes the equality gate.

The scheduling model uses actual case observations and the existing 8/8 caps.
Its fixed-order scenario changes modeled finish from 1,696 to 1,617.199 seconds
(4.65%), with no modeled reduction in runner work. Dispatch-order sensitivity
shrinks that estimate to 0.85%, and the accepted-main trace was inspected during
discovery. It is not a blind holdout. Full prospective coverage and timing are
required before a performance admission; the model cannot establish one.

Higher matrix caps, seven Native families, cross-run compiled caches and RAM-first
execution remain outside the production candidate. Recovered RAM-first trials
showed no consistent execution improvement. Dependency parallelism has its own
fresh-source two/four-job experiment and is not inferred from extension results.

No account-wide quota or billing price was independently available. The owner's
reported 40 shared standard-hosted slots guide conservative central scheduling;
repository-local running-job snapshots are lower bounds on account demand.
