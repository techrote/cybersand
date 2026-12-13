---
title: Rest-qualified broad cutting response phase analysis
status: Current
document-kind: guide
scope: Complete growth, mature rest, broad cutting and return-to-rest phases from the first hosted candidate
canonical-for: [megaflora-performance-damage-response]
last-reviewed: 2026-12-02
related-documents: [README.md, botanical-kernel.md, evidence/hosted85-damage-phases.json]
---

# Rest-qualified cutting response

**Draft/HOLD.** The first combined A5/B1 candidate preserves the registered
later cutting trajectory and reduces the computational cost of its damage
response. It does not repair the historical requirement to reach rest before
tick 8,192: the unchanged biology reaches continuous pre-cut rest at tick
8,294. Both observations remain valid and distinct.

This analysis reads the complete original raw traces from
[hosted run 46837479025](https://github.com/techrote/cybersand/actions/runs/46837479025),
artifact `15584142903`. The native source control is
`867b31fcb3bee9a7b092e74641e30053fe1bb27a`; the candidate is
`85fcad8363c90688d9049eb90000575bf8e6ecbc`. GCC 13.3 compiles both with
`-std=c++20 -O2 -g0 -pthread` on the same hosted Intel Xeon 6975P-C environment
with four available logical CPUs. These observations do not predict the
owner's Ryzen 5600X or physical Windows graphics performance.

## Complete semantic timeline

The unchanged `botanical-rested-cut-recovery-2048x1024` fixture runs 49,152
semantic ticks. All 16 traces—two control and two candidate runs at each of
one, two, four and six configured workers—have identical non-timing columns
after excluding the actual worker participation count. The comparison includes
every native tick, moved/visited work, active chunks/blocks, dirty chunks,
scheduled cores, allocations, deferred events and per-phase job counts.

| Phase | Inclusive ticks | Semantic outcome |
|---|---|---|
| Growth and initial settling | 1–8,293 | Original botanical computation reaches a continuously resting landscape. |
| Pre-cut mature rest | 8,294–32,767 | 24,474 complete ticks of zero visits and zero remaining active blocks. |
| Registered cut | Before tick 32,768 | Ordinary erasure removes exactly 2,670 botanical cells after a verified zero-active-block precondition. |
| Damage response | 32,768–33,458 | 691 ticks, 29,794,123 native visits and 1,865,557 moved cells, identical in every run. |
| Returned rest | 33,459–49,152 | 15,694 more complete ticks of zero visits and zero remaining active blocks. |

The cut rectangle is **1,536 × 3 cells**, beginning at `(256, 789)` in a
2,048 × 1,024 World. It spans three quarters of the authored width and is a
broad landscape disturbance. It must not be presented as a narrowly localized
branch injury. The damage interval reaches at most 398 active blocks and 83
dirty chunks in a tick. These are computational extent counts, not a measured
radius around one wounded tree.

All runs end with 58,227 botanical cells, native content hash
`28e225130487df24`, and zero active blocks. The existing replay receipt remains
separately available in each raw run. This phase analysis does not invent
intermediate physical snapshots or separate nutrient repair, regrowth and
falling debris costs from the combined native response.

## Matched phase costs

Each entry is the mean of the two runs of that source within the original
control/candidate/candidate/control sequence. Phase totals include every tick
between their semantic boundaries, including latency outliers.

| Configured workers | Growth control → candidate, seconds | Damage response control → candidate, seconds | Damage response ratio | Mature pre-cut rest control → candidate, seconds | Returned rest control → candidate, seconds |
|---:|---:|---:|---:|---:|---:|
| 1 | 107.043 → 65.347 | 4.694 → 3.662 | 1.282× | 0.1941 → 0.0976 | 0.1231 → 0.0633 |
| 2 | 61.903 → 37.951 | 2.772 → 2.196 | 1.262× | 0.1766 → 0.0979 | 0.1154 → 0.0627 |
| 4 | 54.292 → 33.988 | 2.456 → 1.921 | 1.279× | 0.2031 → 0.1007 | 0.1312 → 0.0649 |
| 6 | 53.470 → 33.125 | 2.442 → 1.899 | 1.286× | 0.1904 → 0.0975 | 0.1216 → 0.0632 |

The candidate's one-worker damage p95 is 9.702–9.703 ms across its two runs;
p99 is 11.995–12.201 ms. Four-worker candidate damage p95 is 4.664–4.668 ms;
p99 is 5.738–5.851 ms. The full phase p50/p95/p99/worst observations remain in
the [derived receipt](evidence/hosted85-damage-phases.json), with the exact
compressed trace and event hashes used to compute them.

The same run family improves growth by about 1.60–1.64× and damage response by
about 1.26–1.29×. These are distinct phases with different material work; one
number should not stand in for both. The six-worker observation offers little
additional reduction beyond four workers on this four-logical-CPU host. Actual
participation is retained in the phase receipt; configured workers alone do
not establish useful scaling.

## Reproduction and limits

`tools/megaflora_performance/analyze_damage_phases.py` performs this read-only
decomposition. It refuses incomplete native windows, missing semantic ticks,
an unqualified pre-cut state, absent actual removal, a missing final rest phase,
source mismatches, changed interventions or changed non-timing work within a
matched comparison. It preserves the entire original window rather than
substituting a convenient late-quarter definition of maturity.

```sh
python3 tools/megaflora_performance/analyze_damage_phases.py \
  --artifact-root /path/to/extracted-artifact \
  --output build/cutting-phase-analysis-new.json \
  --actions-run 46837479025 --artifact-id 15584142903
```

The original raw campaign remains the authority for native timing and its
acceptance requirements. This secondary phase analysis neither reevaluates nor
changes the inherited botanical budget or 95% ordinary-material retention
gate. A source whose biology is exactly preserved cannot move the first rest
tick from 8,294 to before 8,192 merely by executing the same ticks faster.
