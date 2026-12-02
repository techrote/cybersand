---
title: Botanical Renaissance fungi and exotic organisms
status: Current
document-kind: guide
scope: MEGAFLORA-002 fungal and exotic morphology, finite local development, deadwood hosts and visual evidence
canonical-for: [megaflora002-fungi-and-exotics]
last-reviewed: 2026-12-02
related-documents: [botanical-renaissance-mission.md, myco-soil-experiment.md]
---

# Botanical Renaissance fungi and exotic organisms

**Draft/HOLD.** This lane expands the six predecessor fungal and exotic
identities and adds four anatomical families. It keeps finite resources,
exact local support, native persistence and the sparse scheduler. Physical
Windows acceptance remains with the owner.

## Organisms and habitat

Every visible stalk, cap, crystal, polyp and pendant is a real native cell.
The [fungal planner](../../../native/include/cybersand/megaflora_fungal.hpp)
proposes at most four immediate neighbors. World decides whether space,
support, nutrients and Water admission permit those proposals.

| Identity | Anatomy and useful habitat |
|---|---|
| Myco Network, 180 | Continuous substrate-following runners, irregular descending feeders and spatially jittered fruiting origins. A continuous finite soil bank allows wide colonies. |
| Tower Fungus, 181 | Paid lateral stalk walls, finite solid parabolic caps, differentiated gills and four developmental classes. Allow up to 4,096 ticks for well-funded monumental specimens; an earlier equal-time capture can show an immature stalk. |
| Fan Coral, 182 | Wandering axis, staggered unequal limbs, secondary antlers and broad finite polyp lobes. Soil knuckles at water margins provide resource and local displacement space. |
| Prism Flora, 183 | Alternating unequal solid facets, darker internal crystal bodies and bounded apical spires. Its geometric outline and internal body are paid tissue. |
| Weave Flora, 184 | Two spreading leaders, bounded crossings, lateral rosettes and colored bands. Touching strands retain their exact parents and resource accounts. |
| Lantern Bloom, 185 | Unequal alternating shoulders, gently drooping branches and closed pendants with bright rims and filled amber interiors. A cut shoulder invalidates its pendant. |
| Shelf Fungus, 194 | Low ground brackets or bounded vertical surface runners with multiple outward shelves on actual deadwood. The host supplies finite resources and is partly consumed. |
| Puffball Colony, 195 | Short thick support and a substantial lens-shaped filled fruit body, with size-dependent clearance above the substrate. |
| Spiral Coral, 196 | Carried local heading, shrinking quarter-turn branches and contrasting contour tissue. Water-margin growth respects real displacement capacity. |
| Living Lattice, 197 | Two broad persistent leaders, interior cross-braces and larger rosettes forming a porous structural body. It is not an electrical circuit simulator. |

Spatial hashing gives reproducible individual variation. Changing seed position
can select another height, cap class, limb length or pendant size. Identical
authored conditions remain reproducible under the supported execution contract.
There is no hidden random organism object.

## Compact development and paid organs

The existing 16-bit `state_a` carrier holds low-byte finite nutrient credit and
high-byte bounded development. No Cell member, sidecar, per-organism allocation
or serialized field width is added. `state_b` retains role, exact parent
direction and two-bit phase. A long developmental count with no resource cannot
grow a large organism.

A monumental Tower's slow two-row decrement is a geometry rule: both rows
still cost resource. Each cap surface cell carries its outward progress and
funds a finite flesh strip below it. This constructs volume without scanning
or drawing a complete mushroom object.

Short linear organs declare `Bud.max_packet` demand below the shared 16-credit
ceiling. One-step stalk walls cannot park a full generic packet; finished
crystal fill has zero demand. The donor keeps refused credits. Boxed native
fixtures check exact recipient uptake and donor debit. No nutrient source is
enlarged. Tests sum only the resource low byte when checking finite potential.

## Deadwood colonisation and structural support

A Shelf surface runner uses one developmental bit for host side and seven for
remaining vertical reach. It advances only beside actual host material or its
already-owned runner. Inward roots enter finite residue; outward shelf origins
belong to their exact local runner.

The mirrored host experiment supplies a 32×270 Wood block and one ordinary
Shelf seed. An intermediate source-bound World constructed six separate
brackets on each side, using 113 cells of vertical surface runner. Thousands
of host cells remained. Both runs had zero visits in their final 128 ticks,
and 64 active native save/restore ticks remained physically equal. This is
deadwood consumption, not live-tree parasitism.

All fungal Foliage is terminal. The shared kernel can differentiate that
same-species terminal tissue into active skeleton while retaining credit and
paying replacement cost. It cannot replace the source's direct parent,
another species or active fungal Twig. Phase-three fungal Branch remains
active, unlike phase-three woody cambium. Generated dependencies remain acyclic;
touching strands do not automatically fuse their support parents.

## Authored landscapes

The [start provider](../../../godot/scripts/megaflora002_fungal_starts.gd) uses
ordinary Workbench rectangles. Every flora placement is one cell. The larger
scenery contains only terrain, finite soil, deadwood and Water; there are no
timers, emitters, finished vegetation or organism actors.

| Start | Canvas | Rectangles | Seeds | Character |
|---|---:|---:|---:|---|
| Fungal undercity | 2048×1024 | 239 | 84 | Irregular basalt cavern, four terraces, deadwood hosts, broad towers and distributed mycelia. |
| Alien biosphere | 2048×1024 | 108 | 48 | Crystal and lattice canopies, coral structures, Lantern understory, finite pools and a fossil arch. |
| Lantern grotto | 1024×1024 | 125 | 66 | Five terraced gardens, filled pendants, climbable timber and layered Shelf colonies. |

Recipe checks cover extents, catalogue admission, deterministic construction,
the unchanged 32,768-rectangle ceiling and one-cell living placements. Ordered
rectangle checks confirm that all 198 seeds survive authoring: none is
overwritten by later terrain. Recipe validation is separate from evolved
application graphics.

## Visual development and retained failures

The immutable predecessor is `19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d`.
Its original native fungal suite, rebuilt with GCC 14.2, C++20 and O2, passed
4,191 checks. Its 1,536-tick captures are the equal-duration visual baseline.

- The first wider fruiting interval failed the original finite-island
  quarter-coverage assertion. A 32-cell stratification restored the assertion
  while keeping fruiting positions irregular.
- Repeated hollow Lanterns and identical crystal beads passed numeric growth
  checks but failed visual review. Solid unequal organs and asymmetric
  attachment positions replaced them.
- Early Lattice cross-braces obstructed the opposing leader's future path.
  Braces now start after lateral spread and remain bounded inside the span.
- The monumental Tower had not reached its cap at 1,536 ticks. A frozen native
  4,096-tick run completed a 340-cell aerial structure and slept with zero
  final visits. The suite retains equal-time captures and adds a declared
  4,096-tick mature-cap assertion and zero-visit rest requirement.

The [planner suite](../../../native/tests/test_megaflora_fungal_planner.cpp)
exercises every role/parent/phase state, representative development values,
negative and extreme coordinates, four-bud locality, stable ports under
depletion/refeeding, finite caps and anatomical color distinctions. The
[World suite](../../../native/tests/test_megaflora_fungal.cpp) adds finite
potential, wide mycelia, real cap construction, worker equality, native
continuation, Water preservation, dependency loss, refeeding and mirrored hosts.

The [appearance fixture](../../../godot/tests/test_megaflora_fungal_appearance.gd)
passed on local authenticated X11 with Godot 4.7.2, OpenGL3 and Mesa llvmpipe.
Fifteen actual shader swatches distinguish the new roles. Tower stalk and
sidewall swatches are byte-identical cream; Lantern interiors are darker amber
than their rims. The source-bound shader SHA-256 was
`d028d58245848ac7a37733b33c316ce162530be9a7c7d9415bc1eb05b1657ad5`.
This is local Linux software rendering, not physical Windows acceptance.

## Reproduction

```sh
python3 tools/megaflora002/build.py \
  --target native/tests/test_megaflora_fungal.cpp \
  --target native/bench/megaflora_gallery.cpp
build/megaflora002-objects/test_megaflora_fungal build/fungal-captures
```

The suite accepts a final `specimens`, `networks`, `contracts`, `deadwood` or
`workers` selection for focused diagnosis. Unfiltered execution runs all groups.
Keep manifests beside frozen binaries: later source edits do not change an
earlier result's authority.

`tools/megaflora002/fungal_gallery.py` converts actual PPMs losslessly to PNG,
adds labels outside native pixels, assembles equal-time comparisons and keeps
the 4,096-tick mature atlas separate. Its GIFs contain actual recorded stages;
palette quantization is explicitly a presentation derivative.
`tools/megaflora002/fungal_variation.py` grows eight ordinary same-species seeds
on identical finite soil at different positions through the actual native
gallery executable. It verifies the executable digest and retains source,
recipe, capture, output and native census provenance.

## Current boundaries

There is no global ecology manager, free reproduction, inherited genome,
general nanotechnology architecture or independently rigid fungal cap. Bright
colors do not establish new light or thermal physiology. Cutting causes local
dependency invalidation and can permit funded regrowth; it does not establish
physically coherent felling or falling caps.

Aquatic admission requires a local vacancy to relocate existing Water. Fully
filled habitats can refuse growth. Fan and Spiral Coral permit water-aware
admission but do not impose an obligate wet-growth gate; dry specimen growth
remains valid. Native continuation tests do not resolve
the predecessor's unqualified exact continuation with Wave Flow enabled.
Active growth and mature rest must be reported separately: aggregate gallery
ticks/second including dormant ticks is not an active-growth rate. The
principal campaign retains the original 95% sparse-rest acceptance threshold.
