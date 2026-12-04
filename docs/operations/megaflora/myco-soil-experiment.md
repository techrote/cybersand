---
title: MycoNetwork finite-soil admission experiment
status: Current
document-kind: evidence
scope: MEGAFLORA-001 paired cloud-native morphology experiment and regression witness
canonical-for: [megaflora-myco-soil-experiment]
last-reviewed: 2026-12-01
related-documents: [mission.md]
---

# MycoNetwork: admitting a real soil network

**Decision:** retain the two-coordinate soil-entry change in MEGAFLORA-001.
Disposition remains Draft/HOLD. These are cloud-native observations, with no
owner physical performance claim.

The original paired raw files were lost in an executor restart after their
results and graphical review had been recorded. The tables below preserve those
contemporaneous observations; they are not a recoverable raw artifact archive
for the control/candidate pair. Final-source captures and logs are regenerated
separately by the permanent regression witness.

## Mechanism

The original MycoNetwork seed sent its two lateral roots into Empty cells at
surface level. Their finite bootstrap could run out before the next downward
feeder reached soil. Returning root resources upstream is deliberate: repeatedly
refilling an empty child root would create a send/return activity loop.

The accepted planner sends those two initial roots diagonally into the first
soil stratum: `(-1, 0)` becomes `(-1, 1)`, and `(1, 0)` becomes `(1, 1)`.
Subsequent local runners can now replace finite substrate, pay for real cells,
branch into downward feeders and fund separate TowerFungus fruits. Seed energy,
soil credit, parent links, carried state, branch rules and the scheduler remain
unchanged. No organism object or global network search is added.

## Paired native experiment

The control used checkpoint
`c2b78668d196ebfd0642aa8580b5dee4524131c9`. All 95 copied native include/source
files were compared byte-for-byte with that commit. The candidate changed only
the fungal header coordinates and their explanatory comment. Both World objects
and their three supporting objects were compiled with GCC 14.2.0, C++20,
`-O2 -g0`, from that frozen copy.

Candidate fungal-header SHA-256:
`67d751363274e44e67df482e9ca396613139b503c783b1dc2005ec3d1e1b87a0`.
The control header SHA-256 was
`3ad14e4806d2a8fb009d2e31f55339e83d5995ec9c4b38e4de5044529eb43dab`.

All cases used ordinary painted seeds and finite environment. No feed was added
during the run. The 2048-wide case ran 8,192 ticks; the other cases ran 4,096.
Numbers below are **control → accepted candidate**.

| Environment | Living cells | Root cells | Distinct fruit origins | Root span |
|---|---:|---:|---:|---:|
| One seed, 512×512, 510px-wide PackedEarth | 462 → 5,219 | 40 → 596 | 2 → 22 | 32 → 510px |
| One seed, 2048×1024, 2,046px-wide PackedEarth | 264 → 18,780 | 34 → 3,406 | 2 → 86 | 32 → 2,046px |
| One seed, 128px-wide finite soil island | 462 → 1,742 | 40 → 152 | 2 → 7 | 32 → 128px |
| One seed, 160px-wide finite deadwood bed | 1,664 → 1,522 | 199 → 94 | 7 → 4 | 160 → 80px |
| 124 seeds, dense front in 1024×1024 | 14,661 → 15,051 | 1,058 → 1,374 | 125 → 125 | 1,015 → 1,022px |

A fruit origin is a TowerFungus Stem whose exact parent is MycoNetwork tissue.
Root span is the occupied root bounding width, not a claimed graph traversal.
The finite-island candidate remains within its 128px substrate; its 303px aerial
cap span is paid for with stored, harvested resource.

Actual native RGBA captures were inspected for both variants. The soil candidate
forms distributed pale stalks, pink caps and gills above a continuous buried
runner with real feeder fingers. The other five fungal/alien families retained
their previous exact cell counts: TowerFungus 293, FanCoral 372, PrismFlora 267,
WeaveFlora 168 and LanternBloom 245 in their 512×512 specimen fixtures.

## Resource, rest and cost

At every recorded census, total finite potential equalled the initial potential
in all ten runs. This accounting includes living biomass plus stored credit,
unharvested soil, and the finite credit of authored timber and its waste. The
2048-wide candidate harvested 3,406 soil cells; 62,066 PackedEarth cells remained.

Every final 512-tick window had **zero native cell visits**, with zero active
chunks and zero active blocks. This is scheduler evidence. Stored energy is not
a dormancy flag, and exact per-cell sleep/wakeup counters are not available.
Every case passed save/reload and 64 additional physical-state hash comparisons.

The 2048-wide candidate's last active tick was 1,572. Its tick calls totalled
5.332 seconds over 8,192 semantic ticks, including 5.283 seconds in ticks with
nonzero visits. The p95 was 4.532ms and maximum was 19.853ms. There were
11,402,633 total cell visits, with a maximum of 13,488 in one tick. The control's
tick calls totalled 0.095 seconds because it stopped growing at a 32px root span.
The aggregate tick rate includes many sleeping ticks; it is not active-front
throughput. Painting, census, capture, file output, hashing and replay were
outside the native tick timer.

Final owned-storage estimates were 28,290,208 bytes for the control and
28,553,280 bytes for the candidate. These engine estimates are not process RSS.
This paired measurement predates the separately qualified common-kernel tuple
cache and subsequent support fixes; it must not be presented as a timing of a
later final source checkpoint.

## Deadwood tradeoff

Soil coverage improves substantially. Deadwood does not improve uniformly.
In the finite deadwood fixture, the candidate consumed 200 timber cells rather
than 276 and formed four fruit origins rather than seven. Its buried network
was narrower, while its larger, asymmetric cap overhangs reached 363px rather
than 186px. Remaining timber stayed present. This is a real environmental and
silhouette tradeoff, retained because the change enables landscape-scale soil
colonies without introducing resource creation or perpetual activity.

The existing Material Renaissance living controls remain independent of this
new material. The isolated candidate passed their unchanged suites: 1,107
assertions for the first programme and 774 for the second. It also passed the
original 481-check fungal World suite, including four workers actually observed,
active save/reload, severing/refeeding, masks and exact warm-Water transfer.

## Permanent regression witness

[The fungal World suite](../../../native/tests/test_megaflora_fungal.cpp) now
retains a finite 128px soil island and a 2048×1024 single-seed landscape. It checks
root coverage and buried feeder branching, spatially separated cross-species
fruit origins, finite potential at several growth stages, 64 active replay
ticks, and a final 128-tick zero-visit scheduler window. Root cells must remain
inside the finite substrate. These checks fail if the seed reverts to spending
its root bootstrap above ground.

[The planner suite](../../../native/tests/test_megaflora_fungal_planner.cpp)
retains the direct initial soil-entry contract alongside locality, finite state,
topology stability and the other morphological contracts.

The expanded World suite subsequently passed **4,191 checks** on both the
locally rebuilt cached and uncached shared kernels, including the later
cross-species-root support and unsupported-root retirement fixes. Their complete
stdout matched, including all eight specimen/landscape physical hashes; all
28 native PPM captures were byte-identical. The active 64-tick continuation
window exercised actual growth in both soil fixtures. The finite-island final
physical hash was `488a50b6cafc17a8`; the 2048-wide final hash was
`f9f13e3e92efe60d`. The expanded pure planner suite passed 197,870 checks.

That local cached build used the accepted fungal-header hash above and shared
kernel SHA-256
`122363f9359bdba8adb250935e393c1dc0d388212bd26ff129ee7c471024f39b`.
Supporting object sources were checked against the frozen source copy and were
unchanged. A final hosted source build remains a separate qualification step.
