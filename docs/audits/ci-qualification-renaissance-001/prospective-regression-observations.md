---
title: CI Renaissance prospective regression observations
status: Historical evidence
document-kind: audit
scope: Frozen-candidate original provider observations with explicit failure and staggering boundaries
last-reviewed: 2026-12-03
---

# Prospective regression observations

**Performance admission remains HOLD.** The frozen candidate `ef21476c230d19fe900cec103e13ecbc981e5f1a`, tree `872a12562e6bbe7749a3e180b9ad407815046397`, completed [GDExtension run 47014910818](https://github.com/techrote/cybersand/actions/runs/47014910818) successfully on its original attempt. All 70 regression jobs succeeded. The original Linux and Windows reducers reported the complete 565/533 case populations in 36/34 shards. The original execution-plan and timing packets were independently authenticated and replayed in run 47024063165, described below. Runtime and coverage artifact custody remains a distinct recorded gate; timing analysis cannot substitute for it.

The six scheduling hints and indivisible-unit rule were frozen before this campaign. Production matrix caps remained 8/8, the case capacity remained sixteen, and complete case commands, display requirements, dependencies and watchdogs were preserved by the preceding source review and focused controls. Main was inspected before hint selection and is not a blind holdout. No hint has been retuned from the prospective observations.

## Original observed intervals

The comparison is against [main run 46772438207](https://github.com/techrote/cybersand/actions/runs/46772438207) at `7b991938a2b66e3d82e062873eac654eada02282`. Its original Windows shard 6 and coverage reducer failed; its later retry is retained separately.

| Quantity | Main original attempt 1 | Prospective attempt 1 |
|---|---:|---:|
| Linux cases / shards | 565 / 36 | 565 / 36 |
| Windows cases / shards | 533 / 34 | 533 / 34 |
| Linux actual shard peak | 8 | 8 |
| Windows actual shard peak | 8 | 8 |
| Plan complete after event | 78 s | 72 s |
| Linux build complete after event | 378 s | 356 s |
| Windows build complete after event | 275 s | 298 s |
| Linux first-to-last shard span | 1102 s | 997 s |
| Windows first-to-last shard span | 1316 s | 1282 s |
| Longest Linux job | 567 s | 523 s |
| Longest Windows job | 796 s | 602 s |
| Linux coverage complete after event | 1546 s, passed | 1398 s, passed |
| Windows coverage complete after event | 1617 s, **failed** | 1631 s, passed |
| Event to final job completion | 1667 s, failed attempt | 1681 s, successful attempt |

The Linux shard span was 105 seconds shorter (9.53%); Windows was 34 seconds shorter (2.58%). Individual longest jobs also shortened, but the full original-attempt interval increased by fourteen seconds. Windows build readiness moved 23 seconds later and its final-shard-to-coverage interval increased from 23 to 48 seconds. The successful Linux result arrived 148 seconds earlier. Platform coverage completion skew was 233 seconds, compared with 71 seconds in the original failed baseline attempt.

These are observed differences. Different hosted workers, source commits, concurrent demand and several cumulative CI corrections prevent attribution to the planner alone. A failed baseline required result cannot be treated as successful qualification for a turnaround comparison.

## Actual work and setup

| Unweighted runner work | Main original attempt 1 | Prospective attempt 1 |
|---|---:|---:|
| Linux shards | 7314 s | 7318 s |
| Windows shards | 9106 s | 8958 s |
| All regression shards | 16420 s | 16276 s |
| Whole GDExtension workflow | 17419 s | 17276 s |
| Checkout across 70 regression jobs | 2012 s | 2640 s |
| Main regression execution steps | 13404 s | 12688 s |

Whole-workflow measured consumption decreased 143 seconds (0.82%) against the original attempt. Including the baseline's three actual retry jobs, its complete cost was 17847 seconds (297.45 minutes); the prospective cost was 17276 seconds (287.9333 minutes), a difference of 571 seconds (9.5167 minutes, 3.20%). The additional 428 baseline retry seconds and 17034 seconds of retained API aliases are explicitly distinguished. The latter are not counted as new execution in this accounting. Avoiding a particular failed execution is not demonstrated optimization savings.

Checkout increased 628 aggregate runner-seconds while the main regression execution steps decreased 716 seconds. These step intervals include import, apparatus and execution; they are not pure case time. The original source-bound telemetry packets were retained and independently replayed; their case totals are described below. Neither caches nor historical success replace any fresh test.

The current workflow had 77 executed jobs, two expected scope skips, actual simultaneous peak 17 and 82 original artifacts totaling 233136277 provider ZIP bytes. These are repository workflow observations, not account-wide capacity or billing claims. No Linux/Windows monetary weight is assumed.

## Independent original timing replay

[Readback run 47024063165](https://github.com/techrote/cybersand/actions/runs/47024063165) completed successfully at apparatus source `90a853e9b4387c4f005709a20b17fe24c643b033`, tree `c203229f4905c6d75df5c332048ebec133d6bd8e`. Its single job `143972554266` passed sixteen collector controls, ten scheduling-reader control groups and thirty build-reader adverse subcontrols before authenticating eleven registered original archives. The collector checked the fixed original run, attempt, source, producer, artifact ID, uploaded ZIP digest, size and member integrity. The preserved original archives total 3,442,691 compressed bytes; 47,716,649 bytes were expanded for independent readback. This was analysis of original evidence, with no fresh game execution or new source-acquisition trials.

The scheduling reader validated the two exact source-derived plans, complete 565/533 case populations, 36/34 shards, sixteen-case capacity, command flags, display requirements, full watchdogs and execution policy. It read the original baseline, retained retry and prospective timing packets separately. All 1,098 retained attempt aliases were recognized as earlier observations. Exactly sixteen fresh successful retry cases matched the original Windows shard 6 population. The original failed `test_liquid_desktop_default_host` observation remains negative; a later pass does not erase it.

| Original case observations | Main attempt 1 | Prospective attempt 1 |
|---|---:|---:|
| Linux case time, summed | 5495.225 s | 5280.934 s |
| Windows case time, summed | 6776.050 s | 6362.208 s |
| Largest Linux shard case load | 526.499 s | 478.321 s |
| Largest Windows shard case load | 727.006 s | 544.939 s |
| Failed or incomplete Linux cases | 0 | 0 |
| Failed or incomplete Windows cases | 1 | 0 |

The baseline Windows total includes the original 14.178-second failed case. Its successful-only case total was 6761.872 seconds over 532 cases; it cannot be compared with the prospective 533-case successful total as a matched population. Named successful-case ratios exclude original negative observations. These sums are original measured case durations, separate from setup, runner consumption and queue time. They do not establish causal planner benefit. For example, the longest water-composition case varied substantially across the different workers, so a smaller tail does not isolate assignment quality.

The frozen advisory model also executed successfully on the complete prospective input, with the registered observed dispatch order, a scenario assumption of forty shared slots, six reserved slots, and 8/8, 12/12, 16/16 and 14/18 candidate caps. Its output status is `modelled-not-qualification`; those scenarios were not new hosted cap experiments. The detailed report is retained as `retained/prospective-schedule-model.json`. The provider log prints only the model status, so this audit does not invent numeric outputs from the unprinted report or attribute savings to higher caps. The complete case and phase report is `retained/replay-scheduling.json`.

The independent readback itself consumed 139 unweighted runner-seconds, 142 seconds from event to final job and peak concurrency one. Its original artifact `15680651914` contains 10,005,068 bytes, with ZIP SHA-256 `4dcb96ecf291ddeec4c48d20b00d4631576800d33dfe0df416ed35f0ff324edd`, retained until 3 March 2027. This additional evidence cost is reported separately from the original qualification workflow.

## Dispatch and provider-clock boundaries

The first verified CI event at the frozen candidate occurred at 01:10:17 UTC on 3 December 2026. GDExtension was deliberately staggered to its event at 01:50:52, a 2435-second (40m35s) delay for shared-capacity coordination. Its final job completed at 02:18:53. The interval from the first frozen-source CI event to that final result was therefore 4116 seconds (68m36s); the GDExtension event-to-final-job interval was 1681 seconds (28m01s). The commit's author/committer timestamp is not a measured publication instant.

Both platforms began their first shard three seconds after their runtime build completed. Median job-created-to-start intervals were 487 seconds Linux and 546.5 seconds Windows. Those measurements combine bounded matrix admission, provider queue and provisioning; the provider timestamps do not separate those causes. The aggregate run-level API temporarily said queued while many shards were actively running, so that status was not used as a queue-duration measurement.

## Admission boundary and evidence

These results support continued independent qualification of the bounded planner, with no broad performance-GO claim. The completed timing replay retains every original failed record and source/tree/run/attempt identity, and its collector authenticates the exact producer and artifact. Actual full-source runtime and coverage readback remains a separate gate. The observed smaller platform spans coexist with a slightly longer original-attempt workflow interval, increased setup cost and greater finish imbalance.

The machine-readable companion retains complete phase calculations, original failed-job identity, the exact raw provider Git-blob identities and the retry accounting. This calculation was an independent JavaScript readback after the local executor interruption; it is not a claimed re-execution of the frozen Python metrics commands. All provider job clocks have one-second precision. Higher caps, source-only acquisition and RAM-backed execution remain separate proposals or experiments and were not inserted into this ordinary qualification run.
