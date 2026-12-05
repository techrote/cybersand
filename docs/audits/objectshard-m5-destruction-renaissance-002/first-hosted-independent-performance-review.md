# First hosted matched performance: independent review

**Checkpoint:** 8b4a2730f444bef6f3445887ddebfe23565e005e / tree 7341af2b257ccb241a9921e18c593cd83441e284. This is the first hosted candidate, before the later receipt and frontier optimizations.

All168 raw Godot/process-memory terminals were independently parsed. Percentiles were recomputed from original samples, every published ratio was checked, and all84 baseline/candidate trace pairs were compared directly. The data reduction passes; performance targets remain separate.

## Findings

The strongest result is reduced admission cost. Across all repeats and profiles, the worst admission drops from76.219ms to41.119ms, a46.1% reduction. The dense4096 worker4 stratum improves its worst observed admission by50.5%; the other dense worker strata improve46.0–48.6%. The8ms target remains unmet.

Continuing loaded-native medians improve only3.2–4.5% for dense4096. Some ordinary and single-cut workloads regress: single_cut at4/6 workers has loaded medians4.5/4.8% higher and whole-owner p99 values11.4/7.4% higher. These adverse results are retained below.

All exact full material counts, native admission/retirement totals and sampled native/physical hashes match. This covers the supplemental benchmark samples; it does not complete the original405 trajectories or establish general representation equivalence.

## All28 worker/profile strata

Each value below is the median of three paired candidate/baseline quantile changes. **Positive is slower or higher.** Worst admission compares the largest observed admission from each source across the three repeats. Dashes indicate no active-native/admission population. Full ranges and repeat-level regressions remain in the JSON review.

| Profile | Workers | Owner p50 Δ | Owner p99 Δ | Loaded native p50 Δ | Worst admission Δ | Peak RSS Δ | Native workers observed |
|---|---:|---:|---:|---:|---:|---:|---|
| dense4096 | 1 | -3.4% | -4.8% | -3.2% | -46.0% | -0.2% | 1 |
| dense4096 | 2 | -4.7% | -3.8% | -4.4% | -48.6% | +0.0% | 1,2 |
| dense4096 | 4 | -3.7% | -4.0% | -3.5% | -50.5% | -1.8% | 1,2,3,4 |
| dense4096 | 6 | -5.0% | -2.1% | -4.5% | -46.3% | -0.2% | 1,2,3,4 |
| empty | 1 | -1.6% | -6.2% | — | — | +0.1% | 0,1 |
| empty | 2 | +0.0% | +4.0% | — | — | +0.0% | 0,2 |
| empty | 4 | -1.7% | +2.5% | — | — | -0.3% | 0,3,4 |
| empty | 6 | -0.4% | -4.6% | — | — | -0.3% | 0,3,4 |
| intact16 | 1 | +0.8% | -1.7% | — | — | +2.1% | 1 |
| intact16 | 2 | -1.5% | -3.2% | — | — | -0.0% | 1,2 |
| intact16 | 4 | -2.6% | -3.5% | — | — | +0.3% | 1,2,3,4 |
| intact16 | 6 | -1.5% | +1.2% | — | — | -0.3% | 1,2,3,4 |
| mixed_compact_native | 1 | +0.4% | -2.7% | -0.6% | -11.8% | +1.6% | 1 |
| mixed_compact_native | 2 | -2.0% | -3.7% | -0.4% | -11.7% | -0.3% | 1,2 |
| mixed_compact_native | 4 | +2.4% | -1.9% | -0.7% | -9.9% | -0.6% | 1,2,3,4 |
| mixed_compact_native | 6 | -1.2% | -0.9% | -0.9% | -11.3% | +0.2% | 1,2,3,4 |
| multiple_parents | 1 | -0.2% | +1.8% | -1.4% | -12.4% | +1.5% | 1 |
| multiple_parents | 2 | -1.3% | +1.2% | -2.3% | -13.2% | -0.1% | 1,2 |
| multiple_parents | 4 | -1.5% | -1.3% | -3.7% | -10.8% | -0.1% | 1,2,3,4 |
| multiple_parents | 6 | -1.3% | -0.4% | +0.0% | -12.0% | -0.1% | 1,2,3,4 |
| same_parent | 1 | +2.4% | +0.4% | +0.9% | -33.2% | +1.2% | 1 |
| same_parent | 2 | -0.3% | -3.3% | +0.1% | -32.3% | -0.2% | 1,2 |
| same_parent | 4 | +0.2% | -0.1% | +1.2% | -31.9% | -0.1% | 1,2,3,4 |
| same_parent | 6 | -2.2% | -2.9% | -1.6% | -35.5% | +0.4% | 1,2,3,4 |
| single_cut | 1 | +0.8% | -0.9% | +0.6% | -11.4% | +0.4% | 1 |
| single_cut | 2 | -1.3% | +0.4% | -0.6% | -10.8% | -0.2% | 1,2 |
| single_cut | 4 | +2.7% | +11.4% | +4.5% | -10.3% | -0.3% | 1,2,3 |
| single_cut | 6 | +1.5% | +7.4% | +4.8% | -11.5% | -0.3% | 1,2,3,4 |

## Interpretation and limits

Configured6 workers never show more than4 participating native wave workers here. Empty native-wave observations include0 when there is no participating work; that does not mean the overall application or Rapier performed no work. Peak RSS measures the complete Godot process lifetime, including setup and diagnostics.

The benchmark uses headless hosted execution. It does not measure rendered1920×1080 responsiveness, physical owner-machine FPS, or the maximum indivisible authoritative operation. Full-status timing remains a separate diagnostic observer cost. No sampled semantic differences were found, but environment-specific workloads and the original405-case corpus remain outside this campaign.

The independent reader is tools/objectshard_m5/synthesis_qualification/review_hosted_performance.py at the original publication checkpoint a390e94b. It reads comparison.json plus all168 sibling raw logs, without importing the campaign reducer. The original artifact comparison SHA256 is b0b4d1a8b592ac8c26616c6e5f3f17febedcd14e8fd72b520865b663f24335d1. Later reader versions require the additional published decomposition and preparation fields introduced in the second campaign; reproduce this historical review with its original reader rather than inventing missing first-campaign measurements.
