# Final provider observations

This evidence branch records results for frozen implementation commit `ef21476c230d19fe900cec103e13ecbc981e5f1a`, tree `872a12562e6bbe7749a3e180b9ad407815046397`. It does not change or extend the qualification of that implementation source.

Collection checkpoint: 2026-12-03 02:38:23 UTC. GDExtension run 47014910818 completed successfully at this source: 79 job records, 77 executed successes and two expected skips. The separate source-acquisition experiment uses source `aa9ef41c36789be791ac81c47a0d11c667d22af3` and is not part of the frozen implementation.

## Captured originals and derived measurements

Each run directory contains the decoded JSON body returned by the GitHub connector for the exact attempt endpoint, its complete paginated job inventory (one page where the provider total is below 100), and its complete artifact metadata inventory. A final newline is appended for repository storage. These are captured provider responses; they are not replacements for the original ZIPs, raw process logs, runtime manifests or coverage reducers.

The separate metrics file is an independent readback of those same captured values. It checks complete inventories, unique job IDs, completed execution envelopes and valid timestamps. Runner-seconds sum the non-skipped job intervals. Skipped jobs have no execution credit. Peak simultaneous jobs uses half-open intervals, with completions before starts at the same timestamp. Event-to-final-job time runs from provider workflow creation to the last executed job's completion. Provider timestamps have one-second resolution. Created-to-start includes both queueing and provisioning; these inputs cannot separate them.

The local executor became unavailable during final archive inspection. These particular derived summaries were calculated in the connector orchestration environment, not by pretending to rerun the frozen Python measurement tool. The frozen source already contains `ci_run_metrics.py`, `ci_retry_metrics.py` and their completed controls. Final outcome reporting must preserve this methodological distinction.

## Source and qualification limits

All completed frozen-source workflows in this checkpoint have API head `ef21476c230d19fe900cec103e13ecbc981e5f1a`. The synthetic pull-request fixture actually checked out merge commit `3ca6ed716c3ab3c25e6c7e13e0a13c340eddb2a7`; its Git tree is identical to the frozen tree, and both parents were independently authenticated. Do not relabel its execution commit as the API event head. Its default successful first attempt does not demonstrate an actual deliberately failed-job rerun.

Documentation run 47009385062 is the full push qualification, including materialized runtime provenance. Draft documentation and skipped Draft Native, GDExtension and Palette checks are not substituted for full execution.

Palette's required suite-v3 passed. The retained older v2 finished-image diagnostic failed and remains negative evidence. Hosted readback validated the six original cohorts; the large cohort ZIPs were not all independently downloaded locally. Art's four outer ZIPs passed recorded size/digest/CRC readback before the executor outage; the subsequent local inner-package inspection was incomplete. Hosted package extraction and shipped-command execution remain their original producer evidence.

The first provider event for the frozen candidate was 2026-12-03T01:10:17Z. Full Documentation was launched at 01:10:53Z, Native at 01:32:12Z, Palette at 01:32:14Z and GDExtension at 01:50:52Z. The 40m35s interval from the first event to GDExtension launch includes deliberate capacity-aware staggering. It is not provider queue time. Commit metadata time is not an authenticated publication instant.

## Comparison discipline

Native's final observation is 1,375 seconds and 4,240 runner-seconds, versus the recovered accepted-main observation of 1,372 seconds and 5,071 runner-seconds. Native command and compilation contracts were unchanged; the 831 runner-second difference is not attributed to a new Native optimisation. Documentation's final 689-second event envelope includes 117 seconds before its job started. The source-acquisition workflow's 617 runner-seconds measure the experiment itself, not prospective production savings.

The separately matched extension and Linux dependency experiments establish component effects, including increased child CPU time. Whole-workflow before/after records are uncontrolled observations. The final report must not add component gains, historical accepted gains and observed runner variability into an invented overall speedup.

Disposition remains Draft/HOLD. Metadata-only green states cannot establish owner acceptance or authorise merge, publication or feature promotion.

## Completed GDExtension observation

Run 47014910818 attempt 1 completed its last job at 2026-12-03T02:18:53Z: 1,681 seconds from its own event, 17,276 unweighted runner-seconds, and peak 17 actual simultaneous jobs. Linux and Windows source-bound reducers passed 565/36 and 533/34 case/shard populations. The first frozen-source CI event to that last job is 4,116 seconds (68m36s), including the separately registered 2,435-second dispatch stagger. This is not a 68-minute provider queue.

Compared with the recovered accepted-main record, GDExtension used 143 fewer runner-seconds than the original failed attempt (0.82%) and 571 fewer than original plus retry attempts (3.20%). The latter includes the absence of that historical retry. Linux/Windows shard runner-seconds changed from 7,314/9,106 to 7,318/8,958. These uncontrolled observations do not establish a causal whole-workflow saving or a production planner performance benefit.
