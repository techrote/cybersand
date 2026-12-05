# Third hosted Windows campaign: independent complete-population review

Experimental / Draft / HOLD. **PASS for raw numeric, execution-population and sampled-custody consistency.** The performance objectives have separate outcomes, and hosted Windows execution is not physical owner-machine acceptance.

## Exact evidence and independent method

Baseline implementation: `caee385d5dc09e1f193d3db97b12d32a08be118b`, tree `a710810202326a855600dac39127351d6a0c9d41`. Candidate: `82dfc8009af095d5d09113c3a1151e326d770773`, tree `9c4c1528d63973a8c09197038d3e5ffb569f558d`. These timings precede the stored-payload accessor and bounded synchronization snapshots. Later implementations inherit no timing result.

The independently executed reader is `15e5949119279cf111d6ddbd6a90bb181c590b09`, SHA256 `cffde7ed1af8e40f753c46e5e06e31a1701c56bd0069b40b80ca41e661f4086b`. It preserves the principal's source/apparatus/runtime-metadata and raw-error guards. It reads all 168 raw process logs and 84 matched pairs, recomputes quantiles directly, and binds published per-operation bridge quantiles, work outside those calls, longest measured bridge call, preparation and shutdown durations to raw execution. The latter five fields contribute 840 additional exact comparisons per OS. Six focused unit tests reject 29 corrupted-value controls; these unit fixtures are not actual-engine evidence.

All 84 registered sampled trace pairs are exactly equal. The [machine-readable complete review](third-hosted-windows-independent-performance-review.json) retains every input and raw-log digest, every ratio range and regressed-repeat count, all admission decomposition, runtime metadata and all 28 strata. The [Linux companion review](third-hosted-linux-independent-performance-review.md) is independently reduced from its own actual processes. Taken together the two reductions cover 336 processes and 168 matched pairs at this candidate.

Percentages are medians of three **paired candidate/baseline quantile ratios**, not pooled sample quantiles. A positive value means slower or larger. All repetitions and the original no-warmup-discard rule remain included. Actual binary build provenance is recorded by the separate source-bound execution campaign; this review cross-checks the supplied metadata and raw measurements.

## Whole-owner outcomes and unresolved objectives

Every whole-owner and loaded-owner median p50 improved. Dense 4,096-claim loaded p50 improved by 23.41–25.38%, and p99 by 20.99–21.58%, across configured workers 1, 2, 4 and 6. These do not meet the 30% objectives. Mixed coherent/compact/native loaded p50 improved by 29.31–30.47%, and p99 by 28.99–30.81%; several strata remain below the objective.

Two whole-owner p99 stratum medians regress: empty/6 workers is +2.23%, and single-cut/4 workers is +9.45%. The latter is also a +9.45% loaded-owner p99 and +10.85% loaded-owner maximum regression. Neither is omitted because other workloads improve.

The global largest whole admission fell from 104.691 ms to 58.790 ms, a 43.84% reduction, below the 50% objective. Largest admission within three strata became slightly slower: mixed/4 workers (9.810 → 9.819 ms), multi-parent/2 workers (8.146 → 8.376 ms) and multi-parent/6 workers (8.306 → 8.411 ms). The longest measured bridge call was 13.433 ms versus 13.289 ms in the baseline. Thus even this instrumented subset exceeds 8 ms; complete indivisible-operation and scheduling qualification is still outstanding.

| Workload | Configured workers | Owner p50 change | Owner p99 change | Loaded p50 change | Loaded p99 change | Largest whole admission, baseline → candidate (ms) | Median peak RSS change |
|---|---:|---:|---:|---:|---:|---:|---:|
| dense4096 | 1 | -25.47% | -22.55% | -25.36% | -21.58% | 104.257 → 58.508 | +0.08% |
| dense4096 | 2 | -25.75% | -21.41% | -25.38% | -21.48% | 104.648 → 57.001 | -0.16% |
| dense4096 | 4 | -24.00% | -21.72% | -24.06% | -21.42% | 102.083 → 58.790 | +0.16% |
| dense4096 | 6 | -23.50% | -22.06% | -23.41% | -20.99% | 104.691 → 55.931 | -0.08% |
| empty | 1 | -13.62% | -22.10% | — | — | — | -0.08% |
| empty | 2 | -13.24% | -15.96% | — | — | — | +0.24% |
| empty | 4 | -13.65% | -21.62% | — | — | — | -0.16% |
| empty | 6 | -14.04% | +2.23% | — | — | — | +0.00% |
| intact16 | 1 | -31.92% | -24.44% | — | — | — | +0.16% |
| intact16 | 2 | -31.75% | -29.28% | — | — | — | -0.16% |
| intact16 | 4 | -31.58% | -28.33% | — | — | — | +0.00% |
| intact16 | 6 | -31.72% | -28.51% | — | — | — | +0.16% |
| mixed_compact_native | 1 | -31.79% | -29.18% | -30.47% | -29.18% | 9.527 → 8.786 | -0.08% |
| mixed_compact_native | 2 | -32.73% | -29.84% | -29.60% | -29.84% | 9.476 → 8.641 | +0.08% |
| mixed_compact_native | 4 | -30.90% | -28.99% | -29.31% | -28.99% | 9.810 → 9.819 | -0.32% |
| mixed_compact_native | 6 | -33.01% | -31.03% | -30.40% | -30.81% | 9.456 → 8.355 | -0.32% |
| multiple_parents | 1 | -31.53% | -30.51% | -31.04% | -30.51% | 11.412 → 7.494 | +0.00% |
| multiple_parents | 2 | -29.98% | -29.19% | -30.16% | -29.19% | 8.146 → 8.376 | +0.16% |
| multiple_parents | 4 | -31.25% | -28.41% | -30.67% | -28.41% | 8.300 → 7.521 | +0.08% |
| multiple_parents | 6 | -31.10% | -29.70% | -30.66% | -29.70% | 8.306 → 8.411 | -0.08% |
| same_parent | 1 | -31.33% | -29.25% | -31.00% | -29.25% | 25.099 → 14.827 | -0.16% |
| same_parent | 2 | -31.27% | -29.76% | -31.26% | -29.76% | 22.001 → 15.424 | +0.00% |
| same_parent | 4 | -31.35% | -26.97% | -30.80% | -26.97% | 22.309 → 14.559 | +0.16% |
| same_parent | 6 | -30.87% | -30.36% | -30.39% | -30.36% | 21.544 → 14.576 | +0.16% |
| single_cut | 1 | -11.95% | -10.56% | -12.31% | -10.07% | 5.790 → 5.085 | -0.08% |
| single_cut | 2 | -13.00% | -0.92% | -12.78% | -0.92% | 5.706 → 4.942 | -0.08% |
| single_cut | 4 | -14.40% | +9.45% | -13.40% | +9.45% | 5.632 → 4.939 | -0.16% |
| single_cut | 6 | -12.89% | -23.53% | -11.79% | -23.53% | 5.541 → 4.840 | +0.08% |

## All positive component-median changes

Overall owner-call savings coexist with slower component timings. Single-cut/4-worker native-tick p99 worsened by 55.80%, consistent with the whole-owner tail regression in that stratum. Dense full-status maxima worsened in all four configured-worker strata. Dense last-mechanical-segment p99 also regressed for configured workers 1, 2 and 6. A small absolute publication or diagnostic timing can have a large percentage change; absolute ranges are retained below.

The table includes every positive stratum-median p50 or p99 among the separately measured component fields. It does not filter slower repetitions from other strata. All maxima, repeat ranges and slower-repeat counts remain in the JSON, including mixed/1-worker publication maximum +368.18% and several mechanical-tail outliers. Full diagnostic status is measured separately from the ordinary UI's bounded presentation path.

| Workload | Configured workers | Measured component/quantile | Median paired change | Baseline range across repeats (µs) | Candidate range across repeats (µs) | Slower repeats |
|---|---:|---|---:|---:|---:|---:|
| dense4096 | 1 | status_usec/p50 | +0.54% | 7357.000–7494.000 | 7366.000–7537.000 | 2/3 |
| dense4096 | 1 | last_mechanical_segment_usec/p99 | +8.51% | 188.000–200.000 | 188.000–223.000 | 2/3 |
| dense4096 | 2 | status_usec/p99 | +0.97% | 10498.000–10834.000 | 10600.000–10751.000 | 2/3 |
| dense4096 | 2 | native_publication_usec/p99 | +3.13% | 284.400–292.700 | 293.300–306.800 | 3/3 |
| dense4096 | 2 | last_mechanical_segment_usec/p99 | +8.02% | 187.000–221.000 | 196.000–213.000 | 2/3 |
| dense4096 | 4 | native_publication_usec/p50 | +3.31% | 120.700–126.900 | 124.700–130.000 | 3/3 |
| dense4096 | 4 | native_publication_usec/p99 | +2.48% | 305.600–330.200 | 313.200–338.400 | 2/3 |
| dense4096 | 6 | native_publication_usec/p50 | +6.32% | 116.300–126.500 | 125.100–134.500 | 3/3 |
| dense4096 | 6 | last_mechanical_segment_usec/p99 | +17.83% | 202.000–295.000 | 219.000–271.000 | 2/3 |
| empty | 1 | status_usec/p99 | +45.00% | 13.000–21.000 | 13.000–29.000 | 2/3 |
| empty | 2 | status_usec/p50 | +12.50% | 8.000–9.000 | 9.000–9.000 | 2/3 |
| empty | 2 | status_usec/p99 | +45.45% | 14.000–25.000 | 13.000–32.000 | 2/3 |
| empty | 2 | native_tick_usec/p99 | +6.16% | 221.800–230.600 | 234.500–244.800 | 3/3 |
| empty | 2 | last_mechanical_segment_usec/p99 | +12.05% | 83.000–90.000 | 86.000–104.000 | 2/3 |
| empty | 6 | last_mechanical_segment_usec/p99 | +15.79% | 75.000–85.000 | 79.000–113.000 | 2/3 |
| intact16 | 1 | status_usec/p99 | +17.24% | 26.000–29.000 | 30.000–36.000 | 3/3 |
| intact16 | 1 | last_mechanical_segment_usec/p99 | +4.07% | 100.000–135.000 | 101.000–147.000 | 3/3 |
| intact16 | 2 | last_mechanical_segment_usec/p99 | +22.73% | 110.000–138.000 | 100.000–192.000 | 2/3 |
| mixed_compact_native | 1 | status_usec/p99 | +0.57% | 529.000–595.000 | 532.000–616.000 | 2/3 |
| mixed_compact_native | 1 | native_tick_usec/p50 | +1.25% | 1724.700–1736.000 | 1741.200–1771.400 | 3/3 |
| mixed_compact_native | 1 | native_publication_usec/p99 | +4.76% | 2.100–2.700 | 2.200–8.600 | 2/3 |
| mixed_compact_native | 1 | cut_api_usec/p99 | +2.26% | 604.000–636.000 | 607.000–634.000 | 2/3 |
| mixed_compact_native | 2 | native_tick_usec/p99 | +0.36% | 2645.100–2691.600 | 2654.000–2701.400 | 3/3 |
| mixed_compact_native | 2 | native_motion_usec/p99 | +8.29% | 19.700–21.700 | 18.100–23.500 | 2/3 |
| mixed_compact_native | 2 | cut_api_usec/p99 | +8.97% | 579.000–602.000 | 601.000–656.000 | 3/3 |
| mixed_compact_native | 4 | native_tick_usec/p99 | +0.05% | 2681.100–2692.500 | 2681.800–2727.700 | 2/3 |
| mixed_compact_native | 6 | cut_api_usec/p99 | +1.35% | 594.000–652.000 | 602.000–627.000 | 2/3 |
| multiple_parents | 1 | native_tick_usec/p50 | +1.08% | 846.400–873.200 | 837.200–882.600 | 2/3 |
| multiple_parents | 1 | native_tick_usec/p99 | +1.27% | 1020.400–1189.200 | 1033.400–1264.600 | 2/3 |
| multiple_parents | 1 | last_mechanical_segment_usec/p99 | +2.74% | 128.000–146.000 | 140.000–150.000 | 2/3 |
| multiple_parents | 1 | cut_api_usec/p99 | +0.68% | 585.000–625.000 | 586.000–626.000 | 2/3 |
| multiple_parents | 2 | native_tick_usec/p50 | +1.03% | 916.700–958.300 | 939.100–956.800 | 2/3 |
| multiple_parents | 2 | native_publication_usec/p99 | +24.66% | 6.100–7.300 | 6.000–9.100 | 2/3 |
| multiple_parents | 2 | last_mechanical_segment_usec/p99 | +8.70% | 138.000–178.000 | 150.000–195.000 | 3/3 |
| multiple_parents | 2 | cut_api_usec/p99 | +6.16% | 575.000–601.000 | 609.000–794.000 | 3/3 |
| multiple_parents | 4 | native_tick_usec/p99 | +2.38% | 1199.500–1269.700 | 1165.000–1461.400 | 2/3 |
| multiple_parents | 4 | last_mechanical_segment_usec/p99 | +4.96% | 141.000–141.000 | 146.000–157.000 | 3/3 |
| multiple_parents | 4 | cut_api_usec/p99 | +3.79% | 581.000–608.000 | 601.000–642.000 | 2/3 |
| multiple_parents | 6 | cut_api_usec/p99 | +1.66% | 593.000–604.000 | 602.000–719.000 | 3/3 |
| same_parent | 1 | status_usec/p99 | +7.64% | 1250.000–1361.000 | 1231.000–1717.000 | 2/3 |
| same_parent | 1 | native_tick_usec/p50 | +0.50% | 905.500–927.200 | 892.200–944.900 | 2/3 |
| same_parent | 1 | native_tick_usec/p99 | +2.22% | 1063.400–1150.400 | 1080.300–1685.900 | 2/3 |
| same_parent | 1 | native_motion_usec/p99 | +1.21% | 115.100–131.700 | 114.900–133.300 | 2/3 |
| same_parent | 2 | native_motion_usec/p99 | +5.02% | 103.600–131.500 | 105.700–130.900 | 2/3 |
| same_parent | 2 | native_publication_usec/p99 | +2.96% | 13.100–19.400 | 12.900–22.200 | 2/3 |
| same_parent | 4 | native_tick_usec/p99 | +4.02% | 1240.300–1274.900 | 1237.700–1358.400 | 2/3 |
| same_parent | 4 | native_motion_usec/p99 | +4.79% | 114.800–125.200 | 114.300–121.800 | 2/3 |
| same_parent | 4 | native_publication_usec/p99 | +8.78% | 14.800–19.200 | 15.800–17.400 | 2/3 |
| single_cut | 1 | status_usec/p99 | +7.29% | 329.000–377.000 | 353.000–379.000 | 2/3 |
| single_cut | 1 | native_tick_usec/p50 | +2.29% | 704.000–712.800 | 720.100–729.100 | 3/3 |
| single_cut | 1 | native_tick_usec/p99 | +2.88% | 808.100–1340.000 | 808.400–1417.000 | 2/3 |
| single_cut | 1 | native_motion_usec/p50 | +4.35% | 4.600–5.000 | 4.600–5.000 | 2/3 |
| single_cut | 1 | native_publication_usec/p99 | +5.26% | 1.800–2.200 | 1.600–2.000 | 2/3 |
| single_cut | 1 | last_mechanical_segment_usec/p50 | +1.69% | 59.000–62.000 | 59.000–60.000 | 2/3 |
| single_cut | 1 | cut_api_usec/p50 | +4.49% | 245.000–276.000 | 245.000–297.000 | 2/3 |
| single_cut | 1 | cut_api_usec/p99 | +4.49% | 245.000–276.000 | 245.000–297.000 | 2/3 |
| single_cut | 2 | native_tick_usec/p50 | +3.69% | 680.000–697.800 | 713.700–725.500 | 3/3 |
| single_cut | 2 | native_tick_usec/p99 | +1.09% | 842.600–923.700 | 851.800–1027.700 | 2/3 |
| single_cut | 2 | last_mechanical_segment_usec/p99 | +8.74% | 90.000–103.000 | 99.000–117.000 | 2/3 |
| single_cut | 2 | cut_api_usec/p50 | +2.97% | 236.000–238.000 | 240.000–282.000 | 3/3 |
| single_cut | 2 | cut_api_usec/p99 | +2.97% | 236.000–238.000 | 240.000–282.000 | 3/3 |
| single_cut | 4 | status_usec/p99 | +5.59% | 328.000–422.000 | 339.000–367.000 | 2/3 |
| single_cut | 4 | native_tick_usec/p99 | +55.80% | 866.200–1377.800 | 869.400–1370.500 | 2/3 |
| single_cut | 4 | native_motion_usec/p99 | +37.04% | 10.800–20.200 | 14.800–21.300 | 3/3 |
| single_cut | 4 | cut_api_usec/p50 | +6.69% | 239.000–246.000 | 245.000–272.000 | 3/3 |
| single_cut | 4 | cut_api_usec/p99 | +6.69% | 239.000–246.000 | 245.000–272.000 | 3/3 |
| single_cut | 6 | native_tick_usec/p50 | +0.14% | 708.600–713.100 | 693.100–729.700 | 2/3 |
| single_cut | 6 | native_motion_usec/p50 | +2.13% | 4.700–4.800 | 4.800–4.800 | 2/3 |
| single_cut | 6 | native_motion_usec/p99 | +31.97% | 13.900–14.700 | 12.500–20.900 | 2/3 |

## Participation and limits

The observed Wave worker counts below are unique values over all three repetitions. At most four workers were observed participating on this hosted Windows run, even when six were configured. Configuring a worker pool does not establish its participation.

| Workload | Configured workers | Baseline observed counts | Candidate observed counts |
|---|---:|---|---|
| dense4096 | 1 | 1 | 1 |
| dense4096 | 2 | 2 | 2 |
| dense4096 | 4 | 3,4 | 3,4 |
| dense4096 | 6 | 3,4 | 3,4 |
| empty | 1 | 0,1 | 0,1 |
| empty | 2 | 0,2 | 0,2 |
| empty | 4 | 0,4 | 0,4 |
| empty | 6 | 0,4 | 0,3,4 |
| intact16 | 1 | 1 | 1 |
| intact16 | 2 | 2 | 2 |
| intact16 | 4 | 3,4 | 3,4 |
| intact16 | 6 | 3,4 | 3,4 |
| mixed_compact_native | 1 | 1 | 1 |
| mixed_compact_native | 2 | 2 | 2 |
| mixed_compact_native | 4 | 3,4 | 3,4 |
| mixed_compact_native | 6 | 2,3,4 | 3,4 |
| multiple_parents | 1 | 1 | 1 |
| multiple_parents | 2 | 2 | 2 |
| multiple_parents | 4 | 3,4 | 3,4 |
| multiple_parents | 6 | 3,4 | 3,4 |
| same_parent | 1 | 1 | 1 |
| same_parent | 2 | 1,2 | 2 |
| same_parent | 4 | 3,4 | 3,4 |
| same_parent | 6 | 3,4 | 2,3,4 |
| single_cut | 1 | 1 | 1 |
| single_cut | 2 | 1,2 | 1,2 |
| single_cut | 4 | 1,2,4 | 1,2,3,4 |
| single_cut | 6 | 1,2,4 | 1,2,4 |

These are hosted process timings, not TITAN RTX graphical FPS, GPU utilization, the owner's Windows 11 machine, or owner acceptance. The exact material census and sampled trace checks apply only to these registered workloads. They do not establish a general representation-equivalence tolerance, unsampled trajectory equality, or completion of the original 405-case historical matched corpus. Functional, environmental, conservation, capacity, source-artifact and owner-evaluation obligations remain separately tracked.
