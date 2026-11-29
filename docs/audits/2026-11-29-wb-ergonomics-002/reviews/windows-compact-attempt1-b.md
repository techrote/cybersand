# Final 421 Windows Compact — original attempt 1

**Recommendation: REPAIR; keep admission on Draft/HOLD.** Ordinary Workbench observer means meet the unchanged 0.25 ms limit, but all four actor-workshop observer means exceed it. Ordinary frame-time tails worsen in every pair and ordinary native throughput remains inconclusive. This is the original cohort, preserved separately from the prospectively registered coverage replication.

Application `421376abe3ce60b33368c9822f6b25c3d3765edd`, tree `4577e81c4f70967a423200d4f50436da92fb6b4d`; original [run 46286482159](https://github.com/techrote/cybersand/actions/runs/46286482159), attempt 1.

## Primary results

The unchanged protocol uses four balanced fresh-process Off/On pairs per workload, 60-second warmup, actual complete 96-entry observer-history witnesses and 12-second measurement windows. A seventeenth, separate cadence-control arm is retained. Observer units below are elapsed wall milliseconds per callback, not measured OS CPU consumption.

| Workload | Observer mean range, enabled arms | Observer median | Frame p50 effect median [actual pair range] | Native loss median [actual pair range] |
| --- | ---: | ---: | ---: | ---: |
| ordinary | 0.174872–0.194279 ms | 0.186674 ms | +0.027% [-3.148, +1.287] | -0.569% [-2.922, +5.030] |
| actors | 0.263500–0.297019 ms | 0.292815 ms | +0.515% [-0.315, +1.561] | -3.371% [-3.937, +1.463] |

All four actor observer means fail the **0.25 ms** budget: the range is **0.263500–0.297019 ms**. Paired median-frame and native-throughput sample intervals are within 5% for actors, but that does not override the observer failure.

Ordinary native-throughput loss has an actual paired range and four-pair descriptive bootstrap interval of **−2.921993% to +5.029971%**. It crosses the unchanged 5% target and remains inconclusive despite the negative median. The four-pair intervals are descriptive; neither a within-sample classification nor a negative median establishes equivalence.

| Workload | p95 effect median [actual pair range] | p99 effect median [actual pair range] | Largest frame, Off → On |
| --- | ---: | ---: | ---: |
| ordinary | +63.591% [+20.798, +68.099] | +12.441% [+10.237, +49.169] | 267.874 → 284.849 ms |
| actors | -6.137% [-24.689, +64.210] | +3.450% [-0.419, +39.740] | 431.508 → 583.321 ms |

Ordinary p95 and p99 effects are adverse in **every pair**. The actor tail effects are mixed and include substantial adverse pairs. Largest-frame values are the maxima across each workload's four Off or On arms; they are not a paired-effect estimate.

## Remaining measured cost

The four actor arms show recurring mean observer cost. Processing averages **213.5–238.1 µs per callback**, including sampling at **104.7–110.5 µs** and presentation preparation at **98.6–116.6 µs** per callback. Draw submission adds **50.0–62.2 µs** per callback. Sampling and presentation are nested inside processing and must not be added twice.

Actual actor callbacks are **4.41–4.47 per second**; actual owner-observation samples are **4.31–4.43 per second**; presentation is **0.828–0.915 updates per second**. Those observations are consistent with the final fixed 1 Hz Compact display ceiling and unchanged 5 Hz sampling ceiling. Every enabled measured boundary retains all 96 genuine timestamped owner observations; all Off absolute work counters and measured deltas remain zero.

These four Compact failures do not require the large cumulative draw outlier seen in the separate Micro actor cohort. Their cumulative draw time is 2,700–3,358 µs per arm, across 10 or 11 submissions. The earlier Micro observation of 330,430 µs across 11 submissions remains a different, source-specific observation with no per-draw causal localization.

The result does not justify lowering the registered budget, discarding history or choosing a more favorable cohort. Differences from earlier source campaigns are not isolated causal estimates: they used other fresh hosted processes and workers. The actual Windows adapter is Microsoft Basic Render Driver through ANGLE; these are not physical NVIDIA/TITAN RTX measurements.

## Archival replay and custody

The original combined artifact is `15322889703`, **9,419,269 bytes**, SHA256 `7abab4a4d957a382fc6c01a0821a296764d1b93da5a1315e16690fab025ee4af`. Its Compact root is `wb-windows-benchmark`.

The local execution environment was unavailable, so [read-only relay run 46294685631](https://github.com/techrote/cybersand/actions/runs/46294685631), job `141445866987`, performed authenticated safe extraction and invoked the original readers from a separate exact-421 checkout. Relay code/commit identities are distinct from the application: tool blob `2944686b55798975a21e213631dc58273e597d1c`, relay commit `66764c2611370e636ba3d340bcad8b6e168f48f4`.

The hosted replay checked all 560 committed application inputs, 119 native/Rapier source inputs, recorded engine identity, native provenance and committed LFS identities, original receipt/data/log hashes, history continuity and stored numerical reductions. It did not execute an engine or create a new observation window. It also did not freshly download the native/engine binaries; their original producer acquisition and execution remain the runtime evidence.

Specialist B independently reassembled **51 original arrays** in JavaScript and recomputed all **17 arms**, including frame percentiles, observer means, native/material rates and each paired range/bootstrap reduction. There were zero discrepancies. Specialist A and the principal agent independently checked all 51 canonical array hashes from the original numeric token spans and repeated the decisive reductions.

The exact connector-decoded relay log has 5,806,131 characters / 5,806,137 UTF-8 bytes, including its original framing BOMs. Its independently checked SHA256 is `56e2d52fd926d9eeaacd4cb0984ad752def1df83936ffe89d0795fa635a9e7e5`. The relay evidence artifact is `15323820777`, 54,353,094 bytes, SHA256 `e39db4d708c21b11669417138af9ba45f1d538da1d877486765d5a7cddb3f3ae`.

Complete B report: Git blob `ed33ebff89e45fdff9b347c9987d0438bafd0309`. Compact closure: `e7fe952d6012d08836d8a62cf0ae0d84a4349487`. Principal-agent independent review: `a3c18bbf7823216cdf7ff319fe585acc089aada9` (SHA256 `4aa6566e582781c8329cf6e9d64736eb8503c99f4f644d4bc5eea1eaaea368ca`). These are remotely retained evidence records; no new local-file availability is claimed.

## First-attempt gaps and finite replication

Original Windows Blueprint observation, package staging/build/upload and independent extracted-package execution were **skipped** after the original graphical cohort failed 1 of 25 cases. No attempt-1 Blueprint numerical result or final-source evaluator exists. The original graphical failure occurred at the deferred-paint fixture's unchanged initial Workbench readiness gate; its six deferred-operation terminal paths did not execute. The inherited fixture does not identify the missing component or establish that the changed application is uninvolved.

The principal agent registered one finite unchanged-source Windows coverage replication before reading this Compact result. The repeated complete Compact cohort must remain separate, regardless of whether it looks better or worse. It must not replace this original adverse cohort, be selected as a best result or be pooled into a new eight-pair acceptance claim. No successful additional-mode campaign was rerun because of its numerical failures.
