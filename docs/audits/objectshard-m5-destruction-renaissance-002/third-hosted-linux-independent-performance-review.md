# Third hosted Linux campaign: independent complete-population review

Experimental / Draft / HOLD. **PASS for raw numeric, execution-population and sampled-custody consistency.** This is a source-specific performance review, not general physical qualification or owner acceptance.

## Exact evidence and independent method

Baseline implementation: `caee385d5dc09e1f193d3db97b12d32a08be118b`, original tree `a710810202326a855600dac39127351d6a0c9d41`. Candidate: `82dfc8009af095d5d09113c3a1151e326d770773`, tree `9c4c1528d63973a8c09197038d3e5ffb569f558d`. This candidate predates the stored-payload single-lookup accessor and bounded synchronization snapshots. Their later local measurements are separate evidence.

The independently executed reader is `15e5949119279cf111d6ddbd6a90bb181c590b09`, SHA256 `cffde7ed1af8e40f753c46e5e06e31a1701c56bd0069b40b80ca41e661f4086b`, preserving the principal source/apparatus/runtime-metadata and raw-error guards. The additional exact bridge, outside-bridge, longest-call, preparation and shutdown bindings contribute 840 checks across this Linux corpus; six unit tests reject 29 corrupted-value controls. It checked all 168 raw process logs, all 84 matched process pairs, all 28 workload/worker strata, the source and tree identities, identical benchmark apparatus, supplied runtime input metadata, engine and Rapier parity, raw error diagnostics, exact original assertion counts, material census, claim/deposition counts, process memory and every originally reduced quantile. It does not import the campaign reducer or use its successful verdict as its oracle.

All 84 registered sampled trace pairs are exactly equal. This does not establish unsampled continuous trajectory equality or general equivalence across representations. The historical original 405-case trajectory population remains outside this performance campaign.

The adjacent [complete machine-readable review](third-hosted-linux-independent-performance-review.json) preserves every raw log digest, full per-repeat ratio ranges, regressed-repeat counts, admission decomposition and input/runtime hashes. All percentages below are the median of three **paired candidate/baseline quantile ratios**, with positive values meaning slower or larger. They are not pooled sample quantiles. All three repetitions and the registered no-warmup-discard policy remain included.

## Whole-owner results and remaining targets

Every stratum's median paired whole-owner p50 and p99 improved. Dense 4,096-claim loaded p50 improved by 23.10–25.13% and loaded p99 by 20.13–21.32% across configured workers 1, 2, 4 and 6. These do not meet the 30% objective. Mixed coherent/compact/native loaded p50 improved by 29.16–30.66%; its p99 improved by 27.46–29.17%, so a universal 30% result is also not established.

The largest whole admission in the complete process population fell from 73.646 ms to 39.602 ms, a 46.23% reduction. The 50% worst-admission objective remains unmet. The largest instrumented bridge call was 7.426 ms in the candidate versus 7.569 ms in the baseline. These timestamps cover particular bridge calls; they do not measure every indivisible operation or owner scheduling delay. They cannot establish the original 8 ms indivisible-operation target.

| Workload | Configured workers | Owner p50 change | Owner p99 change | Loaded p50 change | Loaded p99 change | Largest whole admission, baseline → candidate (ms) | Median peak RSS change |
|---|---:|---:|---:|---:|---:|---:|---:|
| dense4096 | 1 | -25.56% | -20.21% | -25.13% | -21.32% | 69.707 → 38.529 | +0.15% |
| dense4096 | 2 | -24.57% | -19.95% | -24.77% | -20.13% | 73.646 → 38.027 | -0.16% |
| dense4096 | 4 | -23.71% | -20.04% | -23.10% | -20.28% | 67.996 → 35.452 | -0.14% |
| dense4096 | 6 | -24.50% | -20.74% | -24.21% | -20.32% | 67.876 → 39.602 | -0.23% |
| empty | 1 | -11.14% | -6.78% | — | — | — | +0.19% |
| empty | 2 | -14.13% | -10.47% | — | — | — | +0.15% |
| empty | 4 | -12.98% | -14.78% | — | — | — | +1.87% |
| empty | 6 | -13.96% | -10.64% | — | — | — | -0.05% |
| intact16 | 1 | -32.13% | -30.76% | — | — | — | -0.15% |
| intact16 | 2 | -30.87% | -29.27% | — | — | — | -0.19% |
| intact16 | 4 | -34.66% | -31.44% | — | — | — | -0.29% |
| intact16 | 6 | -32.27% | -28.60% | — | — | — | -0.11% |
| mixed_compact_native | 1 | -30.81% | -27.53% | -30.07% | -27.46% | 7.847 → 6.950 | -0.15% |
| mixed_compact_native | 2 | -31.01% | -29.17% | -30.00% | -29.17% | 8.486 → 7.048 | -0.38% |
| mixed_compact_native | 4 | -29.98% | -29.05% | -30.66% | -29.05% | 7.816 → 6.937 | -0.24% |
| mixed_compact_native | 6 | -29.39% | -28.02% | -29.16% | -28.02% | 7.806 → 6.892 | -0.16% |
| multiple_parents | 1 | -32.21% | -27.61% | -30.30% | -27.61% | 7.096 → 6.185 | -0.06% |
| multiple_parents | 2 | -30.93% | -22.40% | -29.78% | -22.40% | 7.052 → 6.312 | +1.56% |
| multiple_parents | 4 | -31.27% | -27.58% | -30.17% | -27.58% | 7.070 → 6.111 | -0.31% |
| multiple_parents | 6 | -31.57% | -28.35% | -30.92% | -28.35% | 7.181 → 6.104 | +1.38% |
| same_parent | 1 | -33.54% | -28.53% | -31.96% | -28.53% | 16.308 → 10.723 | +2.35% |
| same_parent | 2 | -31.47% | -30.30% | -29.67% | -30.30% | 16.636 → 10.794 | -0.35% |
| same_parent | 4 | -32.55% | -27.14% | -30.35% | -27.14% | 16.235 → 10.645 | -0.52% |
| same_parent | 6 | -31.94% | -27.12% | -29.73% | -27.12% | 16.444 → 10.742 | +1.61% |
| single_cut | 1 | -12.45% | -6.49% | -12.28% | -6.49% | 4.498 → 3.775 | +1.70% |
| single_cut | 2 | -12.79% | -18.12% | -12.99% | -18.12% | 4.426 → 3.919 | +0.03% |
| single_cut | 4 | -11.43% | -13.64% | -11.68% | -13.64% | 4.459 → 3.759 | +1.65% |
| single_cut | 6 | -15.05% | -15.86% | -17.26% | -15.86% | 4.384 → 3.931 | -0.46% |

The complete raw population retains individual regressions even when the stratum median improves: empty/1 worker has one p99 repeat at +23.87%; single-cut/1 worker has one whole-owner maximum at +7.32%. Every loaded-owner p99 repeat in this campaign improved, but loaded maxima include single-cut outliers (+7.32% at one worker and +0.87% at four workers). These outcomes have not been filtered.

## Costs that still regressed

Whole-owner improvement does not mean every constituent operation improved. Full diagnostic status remains expensive: dense/1-worker full-status p99 changed from 5.948–6.766 ms to 6.582–7.009 ms across repetitions, a median paired +6.28%. Dense full-status maximum worsened in every configured-worker stratum. Multi-parent full-status p50/p99 worsened at every configured worker count. Full status is deliberately retained for evidence; the ordinary UI's bounded presentation path is a distinct call and is not measured by this status column.

Other retained adverse results include multi-parent/2-worker native-tick p99 +28.43% (all three repeats slower), multi-parent/4-worker publication p99 +116.43% (the absolute candidate range is 5.219–17.120 microseconds), and empty/1-worker last-mechanical-segment p50 +128.57% (candidate 32 microseconds in all three repeats). Ratios with small denominators should be read alongside the absolute measurements. The following table lists **every positive stratum-median p50 or p99** among the separately measured component fields; all maxima and individual-repeat tails remain in the JSON.

| Workload | Configured workers | Measured component/quantile | Median paired change | Baseline range across repeats (µs) | Candidate range across repeats (µs) | Slower repeats |
|---|---:|---|---:|---:|---:|---:|
| dense4096 | 1 | status_usec/p99 | +6.28% | 5948.000–6766.000 | 6582.000–7009.000 | 3/3 |
| dense4096 | 1 | native_publication_usec/p99 | +6.75% | 254.174–311.157 | 280.659–305.558 | 2/3 |
| dense4096 | 2 | status_usec/p50 | +3.51% | 4120.000–4481.000 | 4084.000–4649.000 | 2/3 |
| dense4096 | 2 | native_tick_usec/p99 | +0.28% | 2953.424–3266.367 | 2749.163–3275.476 | 2/3 |
| dense4096 | 4 | status_usec/p50 | +0.79% | 4056.000–4151.000 | 4113.000–4184.000 | 2/3 |
| dense4096 | 6 | status_usec/p50 | +0.12% | 4062.000–4281.000 | 4135.000–4286.000 | 2/3 |
| dense4096 | 6 | native_publication_usec/p50 | +0.26% | 110.383–134.907 | 118.671–134.042 | 2/3 |
| dense4096 | 6 | native_publication_usec/p99 | +7.17% | 335.300–398.610 | 358.267–427.187 | 2/3 |
| empty | 1 | status_usec/p99 | +150.00% | 8.000–10.000 | 20.000–21.000 | 3/3 |
| empty | 1 | native_tick_usec/p99 | +0.26% | 135.969–148.180 | 137.990–151.820 | 2/3 |
| empty | 1 | last_mechanical_segment_usec/p50 | +128.57% | 13.000–30.000 | 32.000–32.000 | 3/3 |
| empty | 1 | last_mechanical_segment_usec/p99 | +23.35% | 97.000–227.000 | 48.000–280.000 | 2/3 |
| empty | 2 | status_usec/p99 | +33.33% | 8.000–9.000 | 10.000–20.000 | 3/3 |
| empty | 2 | native_tick_usec/p99 | +1.99% | 152.565–164.739 | 153.423–164.378 | 2/3 |
| empty | 2 | last_mechanical_segment_usec/p99 | +7.54% | 62.000–199.000 | 47.000–214.000 | 2/3 |
| empty | 6 | last_mechanical_segment_usec/p99 | +5.41% | 54.000–296.000 | 49.000–312.000 | 2/3 |
| intact16 | 1 | native_tick_usec/p99 | +2.52% | 273.033–297.045 | 283.147–299.911 | 2/3 |
| intact16 | 2 | last_mechanical_segment_usec/p99 | +25.00% | 190.000–436.000 | 265.000–359.000 | 2/3 |
| mixed_compact_native | 1 | native_tick_usec/p50 | +0.25% | 1617.423–1631.264 | 1617.935–1635.422 | 2/3 |
| mixed_compact_native | 2 | native_tick_usec/p50 | +1.98% | 1705.956–1797.420 | 1706.887–1953.920 | 2/3 |
| mixed_compact_native | 2 | last_mechanical_segment_usec/p50 | +1.89% | 43.000–55.000 | 31.000–54.000 | 2/3 |
| mixed_compact_native | 4 | native_publication_usec/p99 | +39.99% | 3.458–3.943 | 2.604–5.520 | 2/3 |
| mixed_compact_native | 6 | native_tick_usec/p99 | +2.52% | 2809.036–2996.820 | 2802.272–2933.841 | 2/3 |
| mixed_compact_native | 6 | native_publication_usec/p99 | +67.44% | 2.967–5.551 | 4.998–5.100 | 2/3 |
| mixed_compact_native | 6 | last_mechanical_segment_usec/p99 | +11.91% | 235.000–401.000 | 263.000–414.000 | 3/3 |
| mixed_compact_native | 6 | cut_api_usec/p99 | +0.24% | 413.000–483.000 | 410.000–422.000 | 2/3 |
| multiple_parents | 1 | status_usec/p50 | +4.72% | 254.000–255.000 | 266.000–270.000 | 3/3 |
| multiple_parents | 1 | status_usec/p99 | +4.45% | 292.000–302.000 | 305.000–311.000 | 3/3 |
| multiple_parents | 1 | native_motion_usec/p99 | +2.46% | 39.349–48.223 | 34.384–46.623 | 2/3 |
| multiple_parents | 1 | last_mechanical_segment_usec/p99 | +1.59% | 233.000–272.000 | 220.000–283.000 | 2/3 |
| multiple_parents | 2 | status_usec/p50 | +3.91% | 255.000–258.000 | 266.000–268.000 | 3/3 |
| multiple_parents | 2 | status_usec/p99 | +5.70% | 288.000–308.000 | 309.000–336.000 | 3/3 |
| multiple_parents | 2 | native_tick_usec/p99 | +28.43% | 1102.769–1384.204 | 1416.266–1586.742 | 3/3 |
| multiple_parents | 2 | cut_api_usec/p99 | +4.47% | 403.000–419.000 | 416.000–441.000 | 2/3 |
| multiple_parents | 4 | status_usec/p50 | +3.07% | 252.000–261.000 | 267.000–269.000 | 3/3 |
| multiple_parents | 4 | status_usec/p99 | +2.38% | 291.000–308.000 | 301.000–320.000 | 3/3 |
| multiple_parents | 4 | native_motion_usec/p99 | +12.90% | 39.634–49.779 | 48.090–50.096 | 3/3 |
| multiple_parents | 4 | native_publication_usec/p99 | +116.43% | 5.131–6.770 | 5.219–17.120 | 2/3 |
| multiple_parents | 4 | last_mechanical_segment_usec/p50 | +4.17% | 35.000–54.000 | 41.000–52.000 | 2/3 |
| multiple_parents | 4 | last_mechanical_segment_usec/p99 | +6.82% | 224.000–284.000 | 242.000–282.000 | 2/3 |
| multiple_parents | 4 | cut_api_usec/p99 | +3.42% | 409.000–426.000 | 423.000–444.000 | 3/3 |
| multiple_parents | 6 | status_usec/p50 | +5.16% | 252.000–256.000 | 265.000–269.000 | 3/3 |
| multiple_parents | 6 | status_usec/p99 | +4.10% | 293.000–295.000 | 305.000–307.000 | 3/3 |
| multiple_parents | 6 | native_tick_usec/p99 | +6.87% | 1243.453–1530.095 | 1270.382–1396.614 | 2/3 |
| multiple_parents | 6 | cut_api_usec/p99 | +2.74% | 401.000–530.000 | 402.000–417.000 | 2/3 |
| same_parent | 1 | native_publication_usec/p50 | +6.33% | 4.957–5.309 | 5.140–5.420 | 2/3 |
| same_parent | 1 | last_mechanical_segment_usec/p99 | +2.55% | 237.000–299.000 | 281.000–370.000 | 2/3 |
| same_parent | 4 | native_tick_usec/p99 | +1.47% | 1342.232–1378.359 | 1308.914–1564.798 | 2/3 |
| same_parent | 4 | native_publication_usec/p50 | +2.29% | 5.626–6.017 | 5.755–6.170 | 3/3 |
| same_parent | 4 | native_publication_usec/p99 | +35.18% | 10.800–22.306 | 16.279–30.632 | 3/3 |
| same_parent | 6 | native_publication_usec/p50 | +7.86% | 5.926–6.123 | 6.180–6.904 | 3/3 |
| same_parent | 6 | last_mechanical_segment_usec/p99 | +10.51% | 274.000–314.000 | 263.000–386.000 | 2/3 |
| single_cut | 1 | last_mechanical_segment_usec/p99 | +8.80% | 167.000–330.000 | 113.000–273.000 | 2/3 |
| single_cut | 2 | native_tick_usec/p99 | +0.09% | 946.062–1048.013 | 965.415–989.930 | 2/3 |
| single_cut | 2 | native_publication_usec/p99 | +14.71% | 1.929–2.230 | 1.799–2.911 | 2/3 |
| single_cut | 2 | cut_api_usec/p50 | +2.20% | 181.000–183.000 | 182.000–215.000 | 2/3 |
| single_cut | 2 | cut_api_usec/p99 | +2.20% | 181.000–183.000 | 182.000–215.000 | 2/3 |
| single_cut | 4 | status_usec/p99 | +0.46% | 219.000–223.000 | 220.000–227.000 | 2/3 |
| single_cut | 4 | native_publication_usec/p99 | +2.71% | 1.847–3.418 | 1.897–2.079 | 2/3 |
| single_cut | 4 | cut_api_usec/p50 | +1.07% | 181.000–195.000 | 182.000–202.000 | 2/3 |
| single_cut | 4 | cut_api_usec/p99 | +1.07% | 181.000–195.000 | 182.000–202.000 | 2/3 |
| single_cut | 6 | status_usec/p99 | +2.27% | 220.000–229.000 | 224.000–256.000 | 2/3 |
| single_cut | 6 | native_tick_usec/p99 | +10.36% | 930.494–1002.495 | 1002.248–1058.036 | 2/3 |

## Actual worker participation and scope

Configured workers are an input limit, not a claim that every worker participated. The observed Wave worker counts below are the unique values recorded throughout the three raw process repetitions. In particular, six configured workers did not produce six observed participants in these Linux workloads.

| Workload | Configured workers | Baseline observed counts | Candidate observed counts |
|---|---:|---|---|
| dense4096 | 1 | 1 | 1 |
| dense4096 | 2 | 1,2 | 1,2 |
| dense4096 | 4 | 1,2,3,4 | 1,2,3,4 |
| dense4096 | 6 | 1,2,3,4 | 1,2,3,4,5 |
| empty | 1 | 0,1 | 0,1 |
| empty | 2 | 0,2 | 0,2 |
| empty | 4 | 0,3,4 | 0,3 |
| empty | 6 | 0,3,4 | 0,3,4 |
| intact16 | 1 | 1 | 1 |
| intact16 | 2 | 1,2 | 1,2 |
| intact16 | 4 | 1,2,3,4 | 1,2,3,4 |
| intact16 | 6 | 1,2,3,4 | 1,2,3,4 |
| mixed_compact_native | 1 | 1 | 1 |
| mixed_compact_native | 2 | 1,2 | 1,2 |
| mixed_compact_native | 4 | 1,2,3,4 | 1,2,3,4 |
| mixed_compact_native | 6 | 1,2,3,4 | 1,2,3,4 |
| multiple_parents | 1 | 1 | 1 |
| multiple_parents | 2 | 1,2 | 1,2 |
| multiple_parents | 4 | 1,2,3,4 | 1,2,3,4 |
| multiple_parents | 6 | 1,2,3,4 | 1,2,3,4 |
| same_parent | 1 | 1 | 1 |
| same_parent | 2 | 1,2 | 1,2 |
| same_parent | 4 | 1,2,3,4 | 1,2,3,4 |
| same_parent | 6 | 1,2,3,4 | 1,2,3,4 |
| single_cut | 1 | 1 | 1 |
| single_cut | 2 | 1,2 | 1,2 |
| single_cut | 4 | 1,2,3 | 1,2,3 |
| single_cut | 6 | 1,2,3,4 | 1,2,3,4 |

Hosted Linux measurements are not Windows results, graphical FPS, GPU time or physical owner-machine acceptance. The [Windows R3 companion](third-hosted-windows-independent-performance-review.md) now independently covers its own 168 processes, retaining its distinct tail regressions. Actual binary build provenance remains the separate source-bound execution-campaign obligation. Later source descendants inherit neither these measured timings nor their source qualification. The candidate remains experimental and requires the separately tracked functional, environmental, trajectory and owner-evaluation obligations.
