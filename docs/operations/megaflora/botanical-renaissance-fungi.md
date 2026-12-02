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
| Tower Fungus, 181 | Paid lateral stalk walls, finite solid parabolic caps, a pale cap underside and four developmental classes. Allow up to 4,096 ticks for well-funded monumental specimens; an earlier equal-time capture can show an immature stalk. |
| Fan Coral, 182 | Wandering axis, staggered unequal limbs, secondary antlers and broad finite polyp lobes. Soil knuckles at water margins provide resource and local displacement space. |
| Prism Flora, 183 | Alternating unequal solid facets, darker internal crystal bodies and bounded apical spires. Its geometric outline and internal body are paid tissue. |
| Weave Flora, 184 | Two spreading leaders, bounded crossings, lateral rosettes and colored bands. Touching strands retain their exact parents and resource accounts. |
| Lantern Bloom, 185 | Unequal alternating shoulders, gently drooping branches and closed pendants with bright rims and filled amber interiors. A cut shoulder invalidates its pendant. |
| Shelf Fungus, 194 | Low ground brackets or bounded vertical surface runners with multiple outward shelves on actual deadwood. The host supplies finite resources and is partly consumed. |
| Puffball Colony, 195 | Short thick support and a substantial lens-shaped filled fruit body, with size-dependent clearance above the substrate. |
| Spiral Coral, 196 | Carried local heading, unequal quarter-turn branches, paid lateral tube walls and contrasting polyps. Water-margin growth respects real displacement capacity. |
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
Shelf seed. The final source-bound World constructed six separate brackets on
each side, using 113 cells of vertical surface runner. The left and right
experiments retained 6,825 and 6,791 host cells respectively. Both had zero
visits in their final 128 ticks, and 64 active native save/restore ticks remained
physically equal. This demonstrates deadwood consumption; live-tree parasitism
is not implemented. The
[host close-up](images/megaflora002-fungal/fungal-deadwood-colonies.png) retains
the consumed host strip and separate outward shelves.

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
| Fungal undercity | 2048×1024 | 271 | 84 | Irregular basalt cavern, four terraces, deadwood hosts, broad towers, distributed mycelia and finite buried feed pockets. |
| Alien biosphere | 2048×1024 | 108 | 48 | Crystal and lattice canopies, coral structures, Lantern understory, finite pools and a fossil arch. |
| Lantern grotto | 1024×1024 | 145 | 76 | Five terraced gardens, filled pendants, climbable timber, layered Shelf colonies and long green epiphyte curtains. |

Recipe checks cover extents, catalogue admission, deterministic construction,
the unchanged 32,768-rectangle ceiling and one-cell living placements. Ordered
rectangle checks confirm that all 208 seeds survive authoring: none is
overwritten by later terrain. Recipe validation is separate from evolved
application graphics.

The undercity contains 2,568 finite Nano Feed cells, including 32 buried pockets
added after visual review found crowded monumental stalks running out of supply.
Those deposits obey the ordinary feed-to-waste accounting. The grotto's ten
epiphyte seeds attach below 29×4-cell humus pockets; timber alone cannot fund
their curtains. Neither change paints grown anatomy.

At 8,192 native ticks the undercity contains 166,479 living cells, the biosphere
111,013 and the grotto 128,285. All three final samples have zero active blocks
and zero visited cells. The biosphere retains exactly 1,976,250 Water quantity
units at every recorded census. These runs used one worker and executed
alongside other development work, so their aggregate timings are not isolated
active-growth measurements. Full initial and evolved frames, rectangle replay
inputs and census logs are retained in the
[landscape gallery](images/megaflora002-fungal/landscapes/).

The first actual Workbench campaign exposed an authoring integration error:
Setup-v2 rejected a zero-radius construction brush and the new material IDs in
its legacy `material` field. The provider now keeps `Setup.fresh`'s legacy
material and a construction brush of two, as the predecessor does. Its scene
descriptor still selects the botanical material and one-cell paint brush after
installation. All three repaired starts pass the actual Setup validator and
their rectangle replay streams are byte-identical to the native landscape
inputs. Application capture qualification is recorded separately from this
recipe repair.

The subsequent actual Workbench campaign passed **773 checks**, including all
31 paint identities, Undo/Redo, authored-start Save/reopen and these three
ordinary Materials Lab scene routes. After each 2,048-tick Play window, the
undercity contained 160,134 living cells, the biosphere 105,556 and the grotto
126,623. Their paused screenshot boundary is tick 2,049. Six full 1600×900
before/after screenshots, copied native publication receipts and logs are in
the [application gallery](images/megaflora002-fungal/application/).

That campaign used source `a7927aad8b0906006a44f928c56a4657d7662f69` and adapter
SHA-256 `9c5a1913652b72f8d10cb94d866803421f6d3ee24db33246912ac0620c9da6d0`;
the source identity remained unchanged throughout. It was a local Linux
development run on Godot 4.7.2/GCC 14.2 with Mesa llvmpipe, alongside other work.
It establishes real application operation and graphical publication, with no
pinned-hosted, isolated-performance or physical Windows acceptance claim.

## Measured specimens and qualification

The final fungal World suite passes **7,901 checks**. The compact planner passes
**3,438,206 checks**, including a final UndefinedBehaviorSanitizer run. Native
qualification is tied to the full core input digest
`08b37ec1a5de606252455526256fc2051bd16cd957aee48f0918363409a33139`;
the retained executable digest is
`d863df83d9a41c7de56bc9ee027763b26715e6127be02e75630052597bd4b25a`.
The complete [native log](images/megaflora002-fungal/native-fungal-suite.txt),
[input manifest](images/megaflora002-fungal/native-fungal-inputs.json) and
[planner sanitizer log](images/megaflora002-fungal/planner-ubsan.txt) are retained.
The source-manifest `dirty` flag describes the development build at capture
time; later repository checkpoints bind those same source bytes without
relabeling the original run as a clean release build.

Each specimen below starts from one ordinary seed at (256,429) on a finite
510×40 Packed Earth bank in a 512×512 World. Values are measured at 4,096 ticks.
The aerial extent excludes roots; total living cells include roots. Every row
has zero visited cells over its final 64 ticks. Shelf's soil-only result is a
small ground bracket; the separate deadwood experiment demonstrates its host
architecture.

| Organism | Living cells | Aerial width × height | Root cells |
|---|---:|---:|---:|
| Myco Network | 21,846 | 498×174 | 1,600 |
| Tower Fungus | 6,236 | 163×340 | 698 |
| Fan Coral | 6,618 | 155×187 | 549 |
| Prism Flora | 5,856 | 84×226 | 333 |
| Weave Flora | 3,635 | 53×179 | 331 |
| Lantern Bloom | 6,088 | 94×181 | 438 |
| Shelf Fungus | 720 | 47×5 | 576 |
| Puffball Colony | 1,356 | 51×39 | 333 |
| Spiral Coral | 5,109 | 82×123 | 520 |
| Living Lattice | 9,215 | 109×232 | 446 |

The wide Myco control grows 79,654 living cells, including 6,443 roots and 65
fruiting origins, across a 2,046-cell finite soil bank. Its final 128 ticks visit
zero cells. The retained 128-cell island control still reaches both original
quarter-coverage bounds: five fruiting origins span x=208 through x=310 on a
bank spanning x=192 through x=319. The tests preserve the original semantic
assertion rather than relaxing it for more irregular fruiting.

The World controls also establish exact finite-potential bounds, observed
four-worker equality, 128 native continuation ticks, finite deadwood debit,
short-port uptake and donor debit, support loss, water quantity and temperature
preservation, and bounded local regrowth. The damage sequence severs a mature
Tower, waits 768 ticks, then provides one finite feed grain and local clearance
for 256 ticks. It demonstrates renewed local growth; it does not demonstrate
replacement of the entire lost crown.

## Retained Workbench settings

Development uses the high byte of the existing `state_a` carrier. The ordinary
retained Workbench preparation initially rejected developed flora through its
older non-Water byte-domain check. The corrected validator admits the existing
16-bit carrier only for allocated botanical identities 167–197. Oil and other
non-Water materials retain their byte constraint; Water policy validation and
all capacity budgets remain in force. The focused normalization regression
passes 4,267 checks, including all 31 flora identities, exact resource/development
lanes, Water conversion controls and the historical frozen receipt vectors.

The [actual adapter probe](../../../godot/tests/test_megaflora002_retained.gd)
grew Oak, Tower, Bracken and Living Lattice for 512 native ticks. It then changed
the retained Workbench worker count from one to four and response from
LA-SELECTIVE to LA, with Wave Flow disabled. All **262,144 stored cell tuples**
matched byte-for-byte before and after replacement: material, 16-bit resource
and development carrier, anatomy/parent byte, and stored temperature. The
8,397 living cells included 6,854 with nonzero development. Finite nutrient
credit remained 108,912 and Water quantity remained 15,300. An invalid worker
request was refused without changing the source owner; the accepted replacement
completed a subsequent native tick. All 29 adapter assertions passed.

This is native retained-preparation admission and exact stored-tuple preservation.
The replacement resets the tick index from 512 to zero and reconstructs scheduling;
the probe makes no exact continuation or mounted-settings-UI claim. It does not
resolve Wave Flow continuation. The [result, log and source/runtime receipts](evidence/retained-botany/)
retain adapter SHA-256
`90d393dc9d3e10f500909c1062fa2984615ba52baa991f4de64d10d9fd7fafb6`.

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
Sixteen actual shader swatches distinguish the new roles. Tower stalk and
sidewall swatches are byte-identical cream; Lantern interiors are darker amber
than their rims. The source-bound shader SHA-256 was
`fff1610ec555e7a689292f1acc950cee3fbff53f3c9604619cd2099d3cbb8425`.
This is local Linux software rendering, not physical Windows acceptance.

The [retained gallery](images/megaflora002-fungal/README.md) separates the six
equal-duration predecessor comparisons at 1,536 ticks, the ten-organism mature
atlas at 4,096 ticks, eight-position individual-variation experiments, native
landscapes at 8,192 ticks and actual graphical shader evidence. The captions
never treat a longer maturation window as an equal-time speed improvement.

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
If a raw PPM was losslessly consolidated, the assembler verifies its PNG and
reconstructs the original native P6 bytes against the retained receipt before
using it. Provenance records the PNG as the actual input and preserves the
original PPM digest.
`tools/megaflora002/fungal_variation.py` grows eight ordinary same-species seeds
on identical finite soil at different positions through the actual native
gallery executable. It verifies the executable digest and retains source,
recipe, capture, output and native census provenance.
`tools/megaflora002/fungal_landscape_gallery.py` retains the three full-resolution
landscape sequences and verifies that the repaired Workbench wrapper preserves
their exact native rectangle inputs.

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

Crowded finite habitats can stop with partial pendants, damaged outlines or
unfinished caps. The retained landscapes show those outcomes alongside completed
organs. Weave and Living Lattice intentionally keep geometric negative space;
their broad rosettes do not make them dense terrestrial foliage. These are
current morphological limits, not unqualified claims of ecosystem succession.
