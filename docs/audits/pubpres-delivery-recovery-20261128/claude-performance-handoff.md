---
title: Claude handoff for Workbench performance after PR 767
status: Current
document-kind: evidence
scope: Post-merge performance investigation on the ordinary Windows Workbench
canonical-for: []
last-reviewed: 2026-11-29
related-documents: [actor-workshop-integration-custody.md, owner-evaluation-and-promotion.md]
---

# Claude handoff for Workbench performance

[PR #767](https://github.com/techrote/cybersand/pull/767) merged as `ac17b84c269614e161a387eca255b3d8d199de12`. Its tree `3148aa4c04de81dfc383781abdcf7bedbf22e0ac` matches the qualified application `a57e0c6cfbcba149b37792c2bc4e36eab6bda925`. Start from that merge. The accepted-main comparison reference is `50e3bcb839211eac2abe1e065750cbcba4d36f8c`. The previously owner-evaluated PUBPRES reference is `9f2127256a555d177536cbb5fad2be7dcb322c8e`. The published native build source is `b7c79f072d8d389fb3cc0e3ae0e933e9bc5a9d34`, published by `427c0ea3b6326f3ebda71fbbff7e40564757de2b`. [Qualified evaluator](https://github.com/techrote/cybersand/actions/runs/46206996960/artifacts/15290075045) · [Complete independent extraction](https://github.com/techrote/cybersand/actions/runs/46206996960/job/141182227243) · [Source-input equivalence](a57e-native-equivalence.json)

[Source-bound workload registration](https://github.com/techrote/cybersand/blob/a57e0c6cfbcba149b37792c2bc4e36eab6bda925/tools/pubpres_mainline/performance-registration.json) · [Comparison reader and controls](https://github.com/techrote/cybersand/tree/a57e0c6cfbcba149b37792c2bc4e36eab6bda925/tools/pubpres_mainline)

## Existing evidence

| Workload | Observation |
|---|---|
| Primary three-source comparison | The sealed driver `e3e5c0b24f668be3e09d912ae0dce2caa0609431` requested Wave512, Wave1024 and V3 Water2048 on the frozen application, in M/P/C/C/P/M order per scene. The run failed on the Wave1024 candidate arm. [Run and original artifacts](https://github.com/techrote/cybersand/actions/runs/46208441928) |
| Ordinary 90-second piloting | On predecessor `9e8bfa3de`, the Needle remained present on every observed patrol draw. Wave512 had 21.153 Rapier steps/s and p95/max gaps of 154.059/180.958 ms. Mixed2048 had 9.649 steps/s and 200.399/374.920 ms. These separate single-source hosted runs include substantial timing variability. [Originals](https://github.com/techrote/cybersand/actions/runs/46203374223/artifacts/15287204410) |
| Spawn and scene replacement | Counterbalanced P/C controls on `9e8bfa3de` showed Wave512 cold requests falling from 132.7 to 11.9 ms and Mixed2048 from 149.5 to 19.9 ms. Mixed2048 scene replacement still took 5.091 s to a coherent draw. [Originals](https://github.com/techrote/cybersand/actions/runs/46203374223/artifacts/15286933605) |
| Sustained play and contact | Both 300-second ordinary runs on `9e8bfa3de` completed all 79 actions. Mixed2048 had three repeated moving poses in 114 separate contact draws. An earlier CC82 five-minute session halted at physical step 360. Its cause remains open. [Timed observations and adverse history](9e8-workload-observations.json) · [Original halted session](https://github.com/techrote/cybersand/actions/runs/46194007106/artifacts/15283894026) |
| Optional FreeMass2048 | All six original traces qualified and all fifteen body/input pairs matched on `9e8bfa3de`. Neither registered comparison established a repeatable improvement. All six p95 gaps exceeded 100 ms and all maxima exceeded 250 ms. This is a separate stress observation. [Independent review](https://github.com/techrote/cybersand/blob/a6563f08d/docs/audits/pubpres-delivery-recovery-20261128/optional-freemass-9e8-raw-review.md) |

## Open comparison failure

The final hosted run recorded `complete=false`. In `wave_1024_follow_4`, the first candidate arm (zero-based index 2) reported that a native completion was observed after the registered capture ended. The six-arm Wave1024 cohort was incomplete. The original measurement artifact is 44,317,920 bytes with SHA-256 `66343fac26f4990ec0e124e63b76b209d50c2baa83838957e101c6047e697ee5`. Use the per-case records to identify eligible Wave512 and Water2048 observations. A three-workload non-regression claim remains open. [Recorded failure](https://github.com/techrote/cybersand/actions/runs/46208441928/job/141176408504) · [Original traces](https://github.com/techrote/cybersand/actions/runs/46208441928/artifacts/15290235480)

## Prompt for Claude

> Investigate ordinary Workbench performance in `techrote/cybersand`, starting at merged commit `ac17b84c269614e161a387eca255b3d8d199de12`. First read this handoff, the source-bound measurement registration and the original three-case Windows run linked above. Check the actual run, artifact, engine, native, fixture, recording, input and sample identities before interpreting results. For each workload, write down which M/P/C/C/P/M comparisons have all six arms, all fifteen first-144 input/body pairs and matching sampling clocks. Start with the Wave1024 capture endpoint. Check the completion’s origin, execution time and observation clock against the actual registered end. Preserve rejected samples, original input boundaries and one credit per genuine completion. Report any missing observations.
>
> Use the evidence to select **one reproducible user-visible delay** in ordinary play. The largest candidates already observed are Mixed2048 frame gaps and scene-replacement latency to the first coherent draw. Establish whether the delay occurs in request preparation, native admission, Rapier completion, publication or presentation. Use genuine steps/s, semantic native ticks/s, simulated seconds per wall second, physical and draw-gap p50/p95/p99/max, severe-gap chains, accepted input to first consuming step, CPU and peak RSS. Compare accepted main and candidate on the common post-completion hook clock, and previous PUBPRES and candidate on their source-completion clock. The comparative gameplay observer disables detailed presentation recording. Report first visible response or per-draw material/actor age only when a suitable observer actually records them.
>
> If the cause is established, implement and test one narrow change on a separate branch. Repeat the same bounded workload on matched hardware with the same fixture, controls and recording state. Treat the 100 ms p95 and 250 ms maximum as performance objectives. Report improvements, regressions and residual costs in milliseconds and simulated time. Qualify actor continuity and input on the same accepted frame. Keep the physical-owner foreground actors, native World and worker ownership, Stock Safe renderer, two-slot material history, Water behavior, RAMCACHE and Strata working. Keep the original adverse runs and do not modify ObjectShard M4. Distinguish hosted software rendering from physical Windows 11 / Ryzen 5 5600X / TITAN RTX testing. Return the smallest reproducible evidence supporting a change or an explicit unresolved finding.
