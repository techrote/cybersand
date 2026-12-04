# Cumulative five-way performance at 85cefdd

## Observed result

Both hosted jobs completed. Independent readers authenticated all original receipts: **760 processes, 136,800 measured semantic ticks and 38 exact sampled physical profiles per platform**. Five configurations distinguish accepted-main legacy, selected/repaired Rapier, production ownership and cumulative native bytes. The cumulative candidate misses the additional engineering performance objectives. This valid measurement does not redefine any historical threshold.

| Platform | Predecessor cumulative/main median | Current cumulative/main median | Current profiles below 95% | Current worst profile |
| --- | ---: | ---: | ---: | --- |
| Linux | 0.956489 | 0.938036 | 25/38 | `w4-terrain_removal`: 0.812676 |
| Windows | 0.936633 | 0.938834 | 24/38 | `w1-fragments_settled`: 0.837789 |

The predecessor is run 46861192486 at 48f476d0; the current run is 46973099518 at 85cefdd76458ec95c3ed47016fd93e1e74dcc8eb. These are separate hosted campaigns. Ratios within each campaign use matched controls; changes between campaigns are descriptive and cannot identify a causal regression by themselves.

## Adverse profiles and latency

These microsecond distributions pool four process receipts within each exact profile/configuration. Arrows mean accepted-main legacy → cumulative production. All repeat-specific ratios and complete phase distributions remain in the adjacent JSON. These are headless semantic transaction latencies, not graphical frame times.

| Platform / profile | Throughput ratio | p50 µs | p95 µs | p99 µs | Worst µs | Native preparation p50 µs |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Linux / `w4-terrain_removal` | 0.812676 | 471 → 593 | 610 → 1034 | 740.3 → 1119.9 | 1297 → 1848 | 385 → 482.5 |
| Linux / `w4-breakup` | 0.824618 | 566 → 712.5 | 801 → 988.1 | 979.5 → 1079.6 | 1153 → 1670 | 435 → 540 |
| Linux / `w1-terrain_removal` | 0.857851 | 439 → 494 | 574 → 682 | 632 → 797.5 | 1472 → 1558 | 356 → 391 |
| Windows / `w1-fragments_settled` | 0.837789 | 1046 → 1251.5 | 1308 → 1563 | 1533.8 → 1646.4 | 1851 → 1871 | 765.5 → 872 |
| Windows / `w1-population_3` | 0.877681 | 551 → 624 | 712.1 → 783 | 771.8 → 828.6 | 852 → 917 | 388 → 425.5 |
| Windows / `w4-population_1` | 0.880682 | 527 → 580 | 600 → 674.1 | 636.4 → 745.1 | 692 → 867 | 385 → 411.5 |

## Attribution and corrective work

The cumulative native library is byte-identical to the predecessor library on each platform, and the retained native control is unchanged. Consequently, the Linux native-only median changing to 0.980347 while Windows measures 1.004533 is not evidence of a new compiler flag or native source change. The current repaired backend includes the independently qualified cross-World contact identity fence. The application includes additional ownership/property fences and demand-driven observation; these changes need isolated comparisons.

Native preparation remains the largest measured phase in these adverse profiles. An isolated candidate now bounds private per-body array traversal and clearing by the admitted identity range, retaining sparse ID 4096, all 4097 allocated slots, old/new union clearing and strict prepared-state validation. This remains an experiment pending actual material/retirement controls and matched timing; local GCC 14.2 builds are explicitly outside pinned production admission.

The separate guarded transform-batch optimization was rejected after both hosted inclusive-observer campaigns showed median ratios around 0.995–0.998. Its physical controls passed, but the added batch did not reduce complete transaction cost. A complete-state batch approach is under independent investigation. No improvement from either unselected experiment is attributed to this checkpoint.

## Evidence and disposition

Original artifacts are Linux 15658306472 (SHA-256 `eecb6e27b6cb112b85f205412b47d38dcd9a3bc58ca9e3f7c1e67e32d96355b4`) and Windows 15656073977 (SHA-256 `a6571be236659d4a5119e34a73ae6932a6faee5520a34fb7f655192df5f63347`). The adjacent JSON preserves source/tree identities, each configuration's native/backend hashes, all 304 pairwise comparisons per platform, complete p50/p95/p99/worst phase distributions and predecessor comparison scope.

This checkpoint has authenticated functional timing evidence. It is not final-source qualification, runtime publication, graphical FPS, physical owner acceptance or evidence that the additional performance targets were met. PR #863 remains Draft/HOLD.
