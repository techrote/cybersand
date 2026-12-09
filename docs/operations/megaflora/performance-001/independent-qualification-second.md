# Independent qualification: completed large-forest and original-cost observations

**Draft/HOLD.** The completed 2048×1024 matched forest confirms an equal-work active-throughput improvement of **1.590–1.611×** across one/two/four/six configured workers. The original full botanical cost campaign still **fails**: 39 of 42 requested native windows complete, two historical pre-cut-rest specimens refuse, and the largest one-worker forest exceeds its unchanged 600-native-second budget. Both findings belong to the original first hosted execution source `85fcad8363c90688d9049eb90000575bf8e6ecbc`, before frontier-cache adoption.

This is an additive update to the [first independent report](independent-qualification.md). It preserves the original checkpoint and its pictures unchanged. The [hosted run](https://github.com/techrote/cybersand/actions/runs/46837479025) uses botanical control `867b31fcb3bee9a7b092e74641e30053fe1bb27a`. A later documentation, apparatus or native change cannot inherit these observations under its own execution identity.

## Matched 2048×1024 forest

The complete original artifact `15587765110` was independently downloaded and SHA-256 checked (`4e1045338de09d6efbb132b4f72cbb3068aff32bee42b62eea02d2d914456ab5`). All 16 native windows complete their unchanged 32,768 ticks. C independently verifies committed source trees and every native input, unchanged scale apparatus, compiler/flags, process arguments, ABBA order, every raw tick and image inventory, and all intermediate census/scheduling-work parity. All four worker groups have identical biological work and final 230,498 botanical cells, with final consecutive rest beginning at tick 20,312.

GCC 13.3/O2 runs on a single Intel Xeon 6975P-C host with four available logical CPUs. The p99 columns show the median of the two observed per-run p99 values. “Native active” includes all ticks with nonzero scheduled visitation or remaining activity; it is not wall time from application presentation.

| Workers | Native-active throughput | All-rest throughput | Active p99 control → candidate (ms) | Worst rest control → candidate (ms) | Candidate active ticks/s |
|---|---:|---:|---:|---:|---:|
| 1 | 1.611× | 1.916× | 36.9274 → 23.0222 | 2.03826 → 0.02742 | 83.257 |
| 2 | 1.602× | 1.993× | 19.4376 → 12.0007 | 1.77931 → 0.08322 | 152.120 |
| 4 | 1.590× | 1.794× | 16.9510 → 10.4761 | 1.80962 → 0.02594 | 165.999 |
| 6 | 1.609× | 1.982× | 16.8129 → 10.3929 | 1.71179 → 0.03033 | 170.238 |

Four workers provide about 1.994× the candidate's one-worker active throughput on this host; two provide 1.827×. Six configured workers add only about 2.6% beyond four and are oversubscribed on the four available CPUs. Actual worker participation is retained for every tick: in the first four-worker candidate observation, 12,990 of 20,311 active ticks involve all four workers, 6,316 involve three, 1 involves two and 1,004 involve one. These counters count workers participating within a tick, not simultaneous physical execution or per-worker load balance. They establish real participation without claiming ideal scaling.

The [full original matched receipts](evidence/independent-second/matched-forest2048/report.json), [independent re-read](evidence/independent-second/independent-timing-review-forest2048.json.gz) and [additional atlas](atlas-independent-second/README.md) preserve all workers, latency distributions and original captures. This adds four groups to the first twenty; it does not replace the unfinished 8192×1024 ABBA shard.

## Original full botanical cost campaign remains failed

The authenticated full-cost artifact `15587198831` has SHA-256 `b3b0ef3205977d3a7ac58d9a0ce55279cf62a407eaaf23f9c4c3bfc158a51d7d`. Every one of 431 original archive members was independently extracted and hashed. The original script from the exact execution commit was then used to recalculate all 40 available summary windows from their raw CSVs; every summary equals the retained original. All 47 original compiler/link/runtime logs were rehashed, and all native source/build inputs were checked against Git. There are 42 runtime windows, 39 complete windows, one incomplete result and two refusals without a completed summary.

| Original window | Workers | Completed ticks | Native seconds | Final botanical cells | Observation |
|---|---:|---:|---:|---:|---|
| forest2048×1024 | 1 | 32,768/32,768 | 244.735301 | 230,498 | Complete and settled |
| forest4096×1024 | 1 | 32,768/32,768 | 447.492088 | 431,539 | Complete and settled |
| forest8192×1024 | 1 | 11,265/32,768 | 600.001131 | 743,670 | Budget expired; 613 blocks remain active |
| forest8192×1024 | 2 | 32,768/32,768 | 402.852899 | 812,661 | Complete and settled |
| forest8192×1024 | 4 | 32,768/32,768 | 343.453709 | 812,661 | Complete and settled |
| historical short pre-cut specimen | 1 | Refused before cutting | Retained original log | Not a completed cut | No pre-cut rest at semantic tick 8,192 |
| historical short pre-cut specimen | 4 | Refused before cutting | Retained original log | Not a completed cut | Same refusal |

The 4096×1024 single-worker forest now completes this campaign's registered horizon, a useful improvement in the operating envelope. The 8192×1024 one-worker failure remains decisive for complete cost closure. No speed ratio is inferred from comparing this truncated trajectory with another source's truncated 600-second trajectory. The completed 812,661-cell forests preserve the historical scale achievement.

The original report's whole 8192-forest worker-parity entry is false because one worker never completes; it is retained as false. That observation is not evidence of a different completed trajectory. The separate full exact-state matrices, the completed worker groups and the matched complete workloads remain their own evidence. The short successor cutting refusal also remains a real failure; the original long-cut recipe and new one-cell clipping diagnostic have different semantic horizons or geometries and cannot replace it.

The full-cost apparatus records platform/affinity but not CPU family; C does not borrow the Intel identity from the separate matched timing job. Its predecessor comparison also changes biological trajectories, so those equivalent-start results are not equal-work optimization ratios. The original candidate build receipt labels its scope as development execution, and this report does not silently promote it to a release attestation.

The [unaltered original ZIP](evidence/independent-second/original-full-costs/original.zip), [every member's receipt](evidence/independent-second/original-full-costs/independent-download.json), [original execution report](evidence/independent-second/original-full-costs/execution.json) and [independent reanalysis](evidence/independent-second/independent-full-cost-review.json.gz) preserve all successes and failures. Expanded duplicate files were removed only after authenticated archive retention and full readback, conserving space for the owner evaluator.

## Frontier evidence and fresh-source boundary

The [independent frontier evidence](evidence/frontier-independent/README.md) is separately bound to control 85fc and experimental V2/V3 commits. It contains full source/worker byte comparisons, sanitizer scope, 48 interleaved ordinary material observations, all original p99 values and a separate finite-credit one-cell repair case. The V3 local median retention sensitivity passes, but single-worker heavy growth retains 96.819% and one liquid candidate run has p99 = 70.479 ms; tail closure is not claimed. Root's default-frontier adoption requires fresh integrated hosted, MSVC and ordinary Workbench execution. None of those later gains are mixed into the ratios above.

The first report's rested-cut native-active ratio of 1.619× includes its full active history, including development and response. Its isolated damage-response ratio is 1.282× with one worker. Neither is an application FPS ratio or a claim of paid recolonisation into the entire broad cut plane.

Complete source-bound Windows evaluator extraction and physical owner acceptance remain separate requirements. No automatic mainline adoption is authorized by this report.
