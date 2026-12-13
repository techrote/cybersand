# Final-source hosted campaigns and exact original-request dispositions

Status: **Draft/HOLD. Physical owner acceptance remains false.**

Both hosted platforms completed 760 matched coupled processes and all original supplemental requests. Independent readback authenticated the original archives, re-evaluated raw timing and mechanical evidence, and matched all **56 previously unexecuted original scopes**. This closes their execution gap; collision failures, constraint degradation and performance limits remain explicit.

## Exact checkpoints and original archives

- Application and laboratory source: `48f476d0adb7baa91cbc65baed684f116df9f436` (F), tree `0ba436bb11b2c1f6940ace755794cebe5954d153`.
- Coupled/catalogue/service run: `46861192486`; exact cold-request receipts come from application run `46861192456`, at the same F source.
- Accepted-main legacy bridge/control source: `7b991938a2b66e3d82e062873eac654eada02282`. The benchmark is a shared extracted workload, not a claim that the full accepted-main application was executed in every profile.
- Cumulative native and backend build source: `8ff43e35fb03c53ec469dced2e7cd9b66a006e41`. No experimental CCD runtime is included.
- Subsequent F2 changes to Linux recording-manifest selection and its actual-platform assertion do not relabel these F receipts.

| Platform | Original campaign artifact | Bytes | SHA-256 |
| --- | ---: | ---: | --- |
| Linux | 15595221712 | 248,610,200 | `1b37e6afe8a273348c46842955ffb827f88bbe4e72b8023f03bfb4497871229d` |
| Windows | 15595555723 | 151,213,282 | `eb739ad3d9e0241f29cfd931a5b4592063534ec7f8d0b8459f5550001c9c6856` |

The Linux archive has 15,494 members; Windows has 18,638. Every member passed CRC and bounded-path checks. Original ZIP bytes and original API metadata are retained. Selective extraction omitted only reconstructed project copies; all requests, receipts, samples, process logs, hashes and source identities used by the independent readers remain available.

## Matched coupled performance

Each platform has **760/760 valid processes, 136,800 measured semantic ticks and 38 profiles**: 19 workloads at one or four native workers, five explicitly labelled source/runtime configurations and four repetitions. Every admitted profile has exact physical trace agreement. Raw timing distributions remain separate by platform, profile and configuration. Rendering FPS and owner-hardware performance were not measured by this headless extracted-workload campaign.

Ratios below one mean lower semantic throughput for the numerator. These are medians across the 38 independently matched profile ratios.

| Comparison | Linux | Windows |
| --- | ---: | ---: |
| Repaired backend / selected backend, legacy route | 0.998331556 | 0.995532725 |
| Repaired backend / selected backend, owned route | 1.004498053 | 0.998744930 |
| Corrected native / selected native, repaired owned route | 1.002847125 | 0.995902757 |
| Owned / accepted-main legacy bridge, repaired backend | 0.958911908 | 0.945530119 |
| Owned / accepted-main legacy bridge, selected backend | 0.950110535 | 0.945094781 |
| Cumulative owned / accepted-main legacy bridge with selected runtimes | 0.956488791 | 0.936633458 |

The cumulative candidate remains materially slower in these matched workloads. Linux has 15 of 38 profile ratios below 0.95; Windows has 22. The worst cumulative profile is Linux `w4-articulated`, ratio **0.916263520**, and Windows `w1-fragments_cold`, ratio **0.900001017**. There is no performance-equivalence claim.

The previous [42d campaign](HOSTED-DESKTOP-46849176823.md) remains separate: its cumulative medians were Linux 0.965731994 and Windows 0.928131627. The older #856 Windows approximately 1.006 and adverse Linux approximately 0.956 repeats also remain retained. Different fresh hosts and runs cannot establish an optimization effect by comparing those medians. The owned publication change has a separate causal proof of removing one redundant refresh; it does not erase these overall throughput penalties.

At 256 bodies and one native worker, the repaired legacy-to-owned bridge phase rises from 566 to 900 microseconds on Linux, and 558 to 795.5 on Windows. Completed publication accounts for 147 and 113 microseconds respectively inside that owned work. Solver-step medians are 147 to 154 on Linux and 111 to 107 on Windows. Native computation and packet preparation remain distinct recorded phases; this does not attribute the entire ownership penalty to the backend solver.

### Complete cumulative transaction distributions

Each row below aggregates four repetitions of the same profile/configuration (720 measured ticks). Quantiles are microseconds. The complete machine-readable reports also retain every other configuration, setup/retirement distribution, phase distribution and repetition-pair ratio.

#### Linux

| Profile | Cumulative/control rate | Transaction p50 | p95 | p99 | Worst |
| --- | ---: | ---: | ---: | ---: | ---: |
| `w1-articulated` | 0.979066 | 725.0 | 778.0 | 813.8 | 2756.0 |
| `w1-breakup` | 0.968489 | 723.0 | 896.1 | 942.8 | 970.0 |
| `w1-cold_6` | 0.987861 | 750.0 | 842.0 | 1012.3 | 1769.0 |
| `w1-fragments_cold` | 0.949098 | 1358.0 | 1704.1 | 2062.6 | 2453.0 |
| `w1-fragments_settled` | 0.927963 | 1361.5 | 1493.0 | 1655.5 | 2154.0 |
| `w1-population_0` | 1.025287 | 441.0 | 462.0 | 486.5 | 599.0 |
| `w1-population_1` | 0.942678 | 596.0 | 686.0 | 719.8 | 774.0 |
| `w1-population_12` | 0.927442 | 866.0 | 985.0 | 1030.6 | 1087.0 |
| `w1-population_128` | 0.954791 | 2909.0 | 3079.4 | 3509.6 | 3994.0 |
| `w1-population_256` | 0.938945 | 5381.5 | 5794.1 | 6040.8 | 6654.0 |
| `w1-population_3` | 0.949261 | 635.0 | 748.0 | 804.2 | 912.0 |
| `w1-population_32` | 0.988171 | 1430.0 | 1584.3 | 1677.6 | 2102.0 |
| `w1-population_6` | 0.961168 | 717.0 | 827.0 | 865.6 | 931.0 |
| `w1-population_64` | 0.922410 | 1824.5 | 2091.2 | 2253.4 | 3058.0 |
| `w1-sand_active` | 0.946284 | 2681.5 | 2913.2 | 2993.6 | 3908.0 |
| `w1-sand_cold` | 0.974040 | 2873.0 | 3684.3 | 3953.7 | 4235.0 |
| `w1-terrain_removal` | 0.951155 | 580.0 | 693.0 | 831.6 | 1546.0 |
| `w1-vehicle` | 0.925858 | 690.0 | 768.0 | 831.4 | 956.0 |
| `w1-wide_world` | 0.950919 | 2648.0 | 2898.0 | 3050.0 | 3407.0 |
| `w4-articulated` | 0.916264 | 801.0 | 879.0 | 904.0 | 947.0 |
| `w4-breakup` | 0.944086 | 826.0 | 1068.1 | 1124.0 | 1200.0 |
| `w4-cold_6` | 0.918629 | 814.5 | 902.2 | 1008.4 | 1575.0 |
| `w4-fragments_cold` | 0.962209 | 1450.0 | 1778.2 | 2176.1 | 3489.0 |
| `w4-fragments_settled` | 0.940643 | 1459.0 | 1573.1 | 1692.1 | 4293.0 |
| `w4-population_0` | 1.020726 | 452.0 | 496.0 | 529.0 | 557.0 |
| `w4-population_1` | 0.959743 | 570.0 | 628.0 | 735.8 | 1720.0 |
| `w4-population_12` | 0.959066 | 875.0 | 941.0 | 1002.6 | 1172.0 |
| `w4-population_128` | 0.934914 | 2748.5 | 3008.0 | 3070.0 | 3149.0 |
| `w4-population_256` | 0.958187 | 4910.0 | 5205.5 | 5375.8 | 6252.0 |
| `w4-population_3` | 0.971772 | 613.0 | 683.0 | 725.8 | 770.0 |
| `w4-population_32` | 0.987123 | 1263.0 | 1346.0 | 1399.9 | 1919.0 |
| `w4-population_6` | 0.970392 | 740.0 | 802.0 | 836.6 | 1464.0 |
| `w4-population_64` | 0.953107 | 1644.0 | 1733.2 | 1798.0 | 2180.0 |
| `w4-sand_active` | 0.986815 | 2412.0 | 2647.1 | 2724.6 | 3192.0 |
| `w4-sand_cold` | 1.016067 | 2360.0 | 3031.7 | 3298.0 | 3588.0 |
| `w4-terrain_removal` | 0.924483 | 611.0 | 744.1 | 971.3 | 1518.0 |
| `w4-vehicle` | 0.963890 | 766.0 | 868.1 | 915.6 | 1169.0 |
| `w4-wide_world` | 0.972329 | 2749.5 | 3049.3 | 3177.9 | 4360.0 |

#### Windows

| Profile | Cumulative/control rate | Transaction p50 | p95 | p99 | Worst |
| --- | ---: | ---: | ---: | ---: | ---: |
| `w1-articulated` | 0.963821 | 460.5 | 541.0 | 652.0 | 885.0 |
| `w1-breakup` | 0.926784 | 467.5 | 597.0 | 714.0 | 949.0 |
| `w1-cold_6` | 0.946046 | 463.0 | 575.1 | 685.8 | 1011.0 |
| `w1-fragments_cold` | 0.900001 | 883.0 | 1116.3 | 1421.2 | 2045.0 |
| `w1-fragments_settled` | 0.903183 | 876.5 | 961.0 | 1249.8 | 1343.0 |
| `w1-population_0` | 0.984027 | 311.0 | 351.0 | 374.0 | 448.0 |
| `w1-population_1` | 0.936812 | 385.0 | 418.0 | 443.6 | 3568.0 |
| `w1-population_12` | 0.968835 | 548.0 | 596.0 | 638.3 | 1046.0 |
| `w1-population_128` | 0.925659 | 1759.5 | 1977.1 | 2099.6 | 4597.0 |
| `w1-population_256` | 0.918456 | 3257.5 | 3584.1 | 4087.1 | 5529.0 |
| `w1-population_3` | 0.940381 | 414.0 | 444.0 | 456.6 | 532.0 |
| `w1-population_32` | 0.932691 | 838.0 | 891.0 | 988.0 | 1411.0 |
| `w1-population_6` | 0.978252 | 505.0 | 587.0 | 618.0 | 738.0 |
| `w1-population_64` | 0.927883 | 1089.0 | 1210.0 | 1409.5 | 1815.0 |
| `w1-sand_active` | 0.992362 | 1625.0 | 1802.0 | 1890.3 | 2569.0 |
| `w1-sand_cold` | 0.973824 | 1673.0 | 2205.3 | 2504.0 | 2796.0 |
| `w1-terrain_removal` | 0.951612 | 388.0 | 459.0 | 548.4 | 1233.0 |
| `w1-vehicle` | 0.913697 | 456.5 | 500.0 | 525.6 | 593.0 |
| `w1-wide_world` | 0.909436 | 1673.5 | 1951.0 | 2067.5 | 2688.0 |
| `w4-articulated` | 0.983067 | 456.5 | 519.0 | 557.6 | 591.0 |
| `w4-breakup` | 0.936454 | 470.0 | 656.0 | 711.0 | 876.0 |
| `w4-cold_6` | 0.952143 | 505.0 | 560.0 | 604.8 | 1154.0 |
| `w4-fragments_cold` | 0.915334 | 940.0 | 1183.0 | 1462.8 | 1964.0 |
| `w4-fragments_settled` | 0.917768 | 929.0 | 997.3 | 1336.0 | 1416.0 |
| `w4-population_0` | 1.010874 | 309.0 | 331.0 | 344.0 | 367.0 |
| `w4-population_1` | 0.950678 | 386.0 | 429.0 | 483.3 | 601.0 |
| `w4-population_12` | 0.956211 | 600.0 | 633.0 | 671.8 | 738.0 |
| `w4-population_128` | 0.914396 | 1765.0 | 1898.3 | 2086.3 | 2629.0 |
| `w4-population_256` | 0.913241 | 3100.0 | 3443.4 | 3696.6 | 4727.0 |
| `w4-population_3` | 0.915796 | 423.0 | 488.0 | 567.2 | 849.0 |
| `w4-population_32` | 0.929623 | 844.5 | 928.1 | 1065.2 | 1340.0 |
| `w4-population_6` | 0.957274 | 518.5 | 562.0 | 584.6 | 649.0 |
| `w4-population_64` | 0.907593 | 1090.5 | 1183.0 | 1228.8 | 1507.0 |
| `w4-sand_active` | 0.953775 | 1506.0 | 1653.1 | 1761.8 | 2086.0 |
| `w4-sand_cold` | 0.963003 | 1563.0 | 2008.4 | 2304.5 | 3033.0 |
| `w4-terrain_removal` | 0.975338 | 396.0 | 486.1 | 607.3 | 1200.0 |
| `w4-vehicle` | 0.923875 | 465.0 | 536.0 | 567.0 | 633.0 |
| `w4-wide_world` | 0.924232 | 1681.0 | 1940.0 | 2030.6 | 6775.0 |

## Exact original-request closure and retained failures

Across both platforms the full frozen catalogues, original cold requests and supplemental service requests comprise **395 executions**: 264 PASS, 90 CONTROL_DETECTED, 21 DEGRADED, 12 FAIL and eight CONTROL_INVALID. Independent readback recomputed **49,984 motion checks**. All 16 original two-body cold-input failures and all eight original 64-body buoyancy failures have matched new PASS evidence. No original verdict was changed.

The complete original corpus remains 1,542 executions: #835 has 620, #854 full has 790, and #854 cold has 132. Their 200 FAIL/DEGRADED/CONTROL_INVALID rows are retained. Every one of the previously unexecuted 56 rows now matches original platform, adapter, requested population, seed, repetition, duration, fixture bytes, case oracle and engine bytes. Current F evidence matches 164 original rows; the other rows retain the prior ledger's evidence and original verdicts.

| Additive disposition of the original 200 rows | Rows |
| --- | ---: |
| Original failure corrected and freshly qualified at matched scope | 68 |
| Original invalid control now produces its registered negative signature | 36 |
| Reproduced CCD failure | 16 |
| Retained degradation | 26 |
| Prior performance degradation now passes this hosted run; no universal performance closure | 6 |
| Retained apparatus limitation | 48 |
| Previously unexecuted original scope still lacking a replay | 0 |

Of the 56 new exact scope matches, 24 pass their previously failed mechanical checks, eight reproduce CCD failure, 18 remain degraded, and six prior performance degradations pass the present hosted envelope. The latter six retain a conservative changed-outcome classification: exact fixture settings do not make different historical hosted machines equivalent.

Both platforms retain the frozen `thin_wall_ccd_fast` penetration failure at 32 and 64 requested bodies. `machinery_suspension` retains its registered physical-envelope degradation. Higher-density mixed-load service cases remain degraded, and Windows 1,000-body owned `contact_crush` remains degraded. The missing-ground and flag-off static-wall negative controls retain their original apparatus limitations. The isolated translated-CCD experiment is not substituted for this production result.

### Uncontrolled local timing failures remain separate

The local canonical-F service run completed all 20 Linux requests before the hosted readback. It retained four thin-wall physical failures and four additional performance-envelope failures: one mixed-load 256-body repeat, both 128-body mixed-load repeats, and one 256-body sleeping repeat. The latter four had no failed mechanical checks, no custody errors and zero final fixture-registered bodies/joints. Their latency failures remain unchanged in `original-service-linux-F-v1`. The fresh hosted requests passed or remained degraded without those additional FAILs. No local timing row is removed, relabelled, or pooled into a hosted distribution.

## Evidence and reproduction

The additive per-original-row report is [`final_F_original_dispositions.json`](final_F_original_dispositions.json). It identifies the immutable prior ledger by hash and includes each new request, receipt, identity and exact-scope comparison. `audit_original_replay.py` reopens the pinned original ZIPs and refuses changed original verdicts, hashes or configurations.

Independent outputs are `qualification-evidence/hosted-{linux,windows}-46861192486-{extraction,independent-integrity,profile-report}-v1.json`, `qualification-evidence/final-F-original-request-ledger-v1.json`, and the unchanged original hosted ZIPs with their metadata. Machine-readable profile reports retain the full distributions represented above.

Both hosted integrity gates explicitly report `execution_valid: true` and `physical_admission_pass: false`. Completed workflow execution is not complete physical acceptance. Portable graphical qualification and physical owner evaluation have separate receipts and scope.
