# Inclusive observation cost: completed desktop evidence

Both desktop campaigns completed **768 measured processes, 138,240 semantic ticks and 96 profiles**, plus eight apparatus controls per platform. Independent readback reopened all original configurations, receipts, outputs and timing samples, recomputed every comparison, and additionally checked exact final body states. All checks passed.

The comparison isolates `d95db7c36ece51126450d808ea800e7fa751ff2f` against observation-only successor `d40027c191358c13080caf7b11c3943c4d307a88`, using identical exact `8ff43e35fb03c53ec469dced2e7cd9b66a006e41` native/backend runtime inputs. The apparatus source is `0f92123fa23fa7a3f73bb128d5f37263ecbf2bd8`. This is a source-paired publication experiment, not final cumulative/mainline qualification.

## Inclusive result

Ratios are candidate/reference throughput, so values above one favor the candidate. Each value below is the median of 32 matched profile ratios, not a pooled latency statistic. All actual `observe()` work, including lazy flattening and detached result construction, is inside the inclusive clock.

| Observer demand | Linux inclusive median | Windows inclusive median | Linux profiles below 0.95 | Windows profiles below 0.95 |
| --- | ---: | ---: | ---: | ---: |
| No full observer | 1.010539 | 1.018260 | 0 / 32 | 2 / 32 |
| Once every 30 steps | 1.014377 | 1.018925 | 3 / 32 | 0 / 32 |
| Every step | 0.996568 | 0.994001 | 0 / 32 | 3 / 32 |

For every-step observers, the original transaction clock alone would report median ratios of **1.013715 on Linux and 1.018569 on Windows**. Including consumer work changes those to **0.996568 and 0.994001**. The isolated lazy publication correction therefore benefits sparse demand modestly on these workloads; it does not establish a universal throughput win.

At 256 active bodies and one native worker on Windows, every-step publication dropped from **152 to 64.5 microseconds**, while the measured consumer median rose from **10.5 to 116.5 microseconds**. Inclusive throughput changed from **195.183 to 186.604 semantic ticks/s** (ratio **0.956045**). The median of repeat p95 transaction latencies increased from **5,760.875 to 5,990.650 microseconds**, p99 from **5,936.355 to 6,356.660 microseconds**; the worst retained sample increased from **7,185 to 7,795 microseconds**. These are headless transaction measurements, never graphical FPS.

At the same Windows population with sleeping bodies and no full observer, inclusive throughput changed from **254.117 to 269.638 semantic ticks/s** (ratio **1.061078**), and publication dropped from **158.5 to 71.5 microseconds**. Both positive and adverse observations remain in the same retained matrix.

## Physical and measurement controls

Four independently launched repetitions alternate source order in ABBA sequence. Worker counts are 1, 2, 4 and 6; populations are 16, 64, 128 and 256; phases are free translation and sleeping. The three observer demands do not change the original sampled physical trace or final completed body states. Exactness does not extend to every internal solver step, and these isolated workloads do not establish collision, mutation or articulated-workload performance.

Deliberately omitted observations, stale observations and excluded consumer costs were detected against both sources. A known two-millisecond consumer delay appeared inside the clock. No failed control, missing invocation or unexecuted profile is counted as passing. The independent reader preserves original transaction phases and all full raw latencies.

## Original evidence and continuation

| Platform | Hosted original artifact | ZIP SHA-256 |
| --- | --- | --- |
| Linux | [15653697172](https://github.com/techrote/cybersand/actions/runs/46965942922/artifacts/15653697172) | `9871b4409d2f03e1b99117eef6f9556d951ef653942ad356ef0e22825ac46efc` |
| Windows | [15654057686](https://github.com/techrote/cybersand/actions/runs/46965942922/artifacts/15654057686) | `120b5e8d7a7fc4d29d1b4b0ba08dcf0742a8430a663a7f0aab91a19369b51a1b` |

The companion `completion-observation-cost-46965942922.json` retains all 96 per-platform comparisons, each repeat ratio, source/artifact identities, publication costs and p50/p95/p99/worst latency summaries. Original archives retain every raw timing row and process receipt.

The local batch-transform reconnaissance retained 186 of 192 requested processes before its process ended without a final completion seal. It remains **incomplete**, and shared-host timing was highly variable. It is not used to select the batching experiment. A separate clean hosted request compares cumulative source `0f92123fa23fa7a3f73bb128d5f37263ecbf2bd8` with isolated batch-transform source `aef3d52754a73673a754662e26eda14c81bce71a`, retaining the same runtime controls and inclusive clock. Final cumulative performance, including the selected contact-World backend correction and mechanical property fences, remains a separate requirement.

PR #863 remains Draft/HOLD. Hosted results do not constitute physical Windows owner acceptance.
