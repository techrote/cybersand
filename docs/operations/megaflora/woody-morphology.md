---
title: Megaflora woody morphology and support evidence
status: Current
document-kind: evidence
scope: MEGAFLORA-001 woody morphology decisions and scoped cloud-native qualification
canonical-for: [megaflora-woody-morphology]
last-reviewed: 2026-12-01
related-documents: [mission.md]
---

# Woody megaflora: structure, damage and rest

**Draft/HOLD.** Six tree families grow from ordinary painted seeds through the
[local woody planner](../../../native/include/cybersand/megaflora_woody.hpp).
The common World kernel owns resources, exact parent links, admission, hazards
and wakeups. No organism objects or global branch graphs are introduced.
These are cloud-native observations; they do not establish owner physical
Windows performance or replace the mission's hosted application gates.

## Accepted morphology decisions

Blue Conifer's original 256-cell leader used most available branch supply in
its lower whorls and left a long bare upper pole. The accepted form uses four
40-row stem phases, closer whorls, outward distal twigs and a narrow needle
crown. Its upper leader receives a larger share of the same finite packets.
The shorter, fuller silhouette is a deliberate morphology choice, not a
performance result or an increase in seed energy.

Spire retains its 512-cell stem budget. Alternating diagonal and vertical bough
steps previously lost their outward bearing after a vertical step: the fallback
selected a new side and often turned back into the trunk. The accepted rule
reads the adjacent predecessor's existing parent bits to recover that bearing.
It remains a radius-one rule with the same bounded state and paid growth.

A regenerated comparison held the final common kernel, seed, soil and scheduler
fixed and exchanged only the pure woody planner. The control planner is from
`c2b78668d196ebfd0642aa8580b5dee4524131c9`; it is not a claim that the entire
control runtime equals that earlier commit. Both variants use real World cells.

| Form | Aerial height, control → accepted | Occupied width | Living cells | Foliage cells |
|---|---:|---:|---:|---:|
| Blue Conifer | 265 → 169px | 71 → 75px | 3,676 → 3,671 | 1,864 → 2,123 |
| Spire Tree | 569 → 521px | 28 → 86px | 2,606 → 3,459 | 451 → 895 |

Both controls and accepted forms ended with zero native visits and zero active
blocks. The conifer regression now requires substantial foliage in the upper
half of the canonical specimen. The Spire regressions check both mirrored local
bearings and real major-branch wood at least 24 pixels from the trunk.

## Final local native specimens

Each specimen uses one default seed at `(128,640)` in a 256×768 World, with a
216-pixel-wide PackedEarth bed below it, one worker and 4,096 ticks. No feed is
added during growth. Aerial height excludes roots; occupied width includes them.
Branch counts include paid terminal bole-thickening cells as well as boughs.

| Species | Living cells | Roots | Stems | Branch tissue | Foliage | Aerial height | Occupied width |
|---|---:|---:|---:|---:|---:|---:|---:|
| Broad Oak | 3,697 | 115 | 88 | 751 | 2,256 | 114px | 127px |
| Spire Tree | 3,459 | 115 | 512 | 1,653 | 895 | 521px | 86px |
| Blue Conifer | 3,671 | 115 | 160 | 742 | 2,123 | 169px | 75px |
| Drywood Tree | 402 | 115 | 40 | 165 | 33 | 73px | 31px |
| Mangrove Tree | 3,786 | 1,226 | 100 | 496 | 1,720 | 69px | 108px |
| Lattice Tree | 1,217 | 115 | 160 | 336 | 471 | 193px | 27px |

All six final specimens report **zero visited cells and zero active blocks**.
That is actual scheduler rest. A cell's stored energy is not a dormancy flag:
blocked, positive-energy tissue can also sleep. The suite's elapsed figures
include intermediate capture work and many sleeping ticks, so this note makes
no active-front throughput claim. Native role-color captures were inspected;
they show the actual simulated cells, not authored tree silhouettes.

## Support, damage and resource regressions

The [native woody suite](../../../native/tests/test_megaflora_woody.cpp) passes
**176 checks** on the final local World object. Its meaningful boundaries include:

- An established anchor continues exporting after its roots replace all three
  adjacent soil contacts. Exact child-root support also accepts the declared
  TowerFungus → MycoNetwork relationship.
- Complete soil excavation retires every live root and aerial cell and reaches
  zero active blocks. A separate acyclic, synthetic state fixture catches an
  unsupported nonterminal root whose occupied ports and full upstream reservoir
  would otherwise retain energy forever. Fresh isolated seeds still wait.
- Parent severing kills the disconnected crown. Surviving roots regrow a cut
  stem after the blocker is removed and finite NanoFeed is supplied.
- Empty downstream receivers accept bounded packets; blocked positive receivers
  do not keep siphoning resource. Wood can differentiate its own young canopy
  while preserving the target packet and paying the source cost. Competitors
  and the source's own parent remain protected.
- Generated depleted timber cannot refuel fungal recycling; deliberately
  authored timber remains a distinct finite resource.
- A body-masked parent pauses support observation without falsely severing its
  child. The exposed child still reacts to its own Lava contact; the actually
  masked parent remains unchanged.
- Spire save/reload preserves the physical-state hash and another 128 ticks of
  exact continuation. All six specimen occupancy fingerprints differ.

The [planner suite](../../../native/tests/test_megaflora_woody_planner.cpp) passes
**256,429 checks under ASan and UBSan**, including every state byte, signed
coordinate boundaries, fixed proposal capacity, terminal tissue and the Spire
bearing regression. `ASAN_OPTIONS=detect_leaks=0` is explicit because leak
checking is unavailable under the cloud ptrace environment; this is not a leak
sanitizer result.

## Environmental witnesses

The suite restores three copies of the same mature Oak state. One is untreated,
one receives four native Fire parcels in empty cells touching foliage, and one
receives a 48-parcel native Acid spill in empty air above the crown. No living
cell is overwritten to manufacture damage, and hazards are not replenished.

| Scenario, after 1,024 ticks | Living Oak cells | Live roots | Foliage | Active blocks |
|---|---:|---:|---:|---:|
| Untreated | 3,697 | 115 | 2,256 | 0 |
| Crown ignition | 244 | 115 | 0 | 138 |
| Acid spill | 426 | 115 | 97 | 0 |

Fire removes the crown while roots and the anchor survive. The fire scene is
still active at the measured endpoint; no post-fire resting claim is made for
that run. The acid scene retains a smaller living crown and becomes dormant.
These use existing combustion and liquid/chemistry kernels. Flooding and rigid
body crushing are not established by this woody witness.

## Source and evidence scope

The final local World was compiled with GCC 14.2.0, C++20 and `-O2`; the test
harness uses `-O1 -g`. Three unchanged supporting objects are retained from the
hosted `705a3151e6364382cfce2499012caa6cf8fdbc54` build. This mixed-object local
diagnostic is distinct from a clean hosted build of the eventual PR head.
The principal's `final-builds.json` confirms the inspected source inputs stayed
unchanged during compilation. Key SHA-256 identities are:

| Input | SHA-256 |
|---|---|
| Woody header | `cbd186948d80dcaaf694792123685a07fe53d3b89543d2595b92f5fd3038568b` |
| Common growth kernel | `1507b42b0895e0e016a3553f2f2457a4da89112d819b0e054f9c4e2823f07a1d` |
| Final World object | `03bfb822472b53eba4efa292d4034706ca8e3aa3bc3f2c8669ee7f620db6b60f` |

The retained local evidence names are `woody-final.log`,
`woody-planner-final.log`, `woody-final-forest.png`,
`woody-final-comparison.png` and `woody-final-environment.png`, under the ignored
`build/megaflora-local/evidence` directory. The hosted workflow separately
retains native logs and PNG/PPM captures; its source revision must be checked
before treating a hosted artifact as evidence for this final morphology.

An executor restart erased earlier temporary exploratory captures and logs.
The final native suite, accepted silhouettes and matched control comparison
were regenerated after that restart. A subsequent workspace-capacity failure
interrupted one capture-writing attempt; its failure log is retained separately.
The unchanged binary then passed all 176 checks with raw captures directed to
the available temporary volume and compact comparison images retained in the
workspace. Those infrastructure failures are not rewritten as successful runs.
