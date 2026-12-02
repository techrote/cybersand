---
title: Botanical Renaissance woody morphology and development
status: Current
document-kind: guide
scope: MEGAFLORA-002 woody development, finite resources, anatomical state and native qualification
canonical-for: [megaflora002-woody-morphology]
last-reviewed: 2026-12-02
related-documents: [woody-morphology.md, botanical-renaissance-mission.md, botanical-renaissance-colonies.md]
---

# MEGAFLORA-002: woody morphology and development

**Disposition: Draft/HOLD.** This is the Dendrogenesis implementation and
qualification record for Botanical Renaissance. Native captures are generated
by the real `World` kernel from one-cell seeds and finite terrain. They are not
planner drawings or painted mature specimens. Physical Windows acceptance
remains with the owner.

## Implemented families

The six established woody materials retain their identifiers: Broad Oak (167),
Spire Tree (168), Blue Conifer (169), Drywood Tree (170), Mangrove Tree (171), and
Lattice Tree (172). Four append-only materials add anatomically distinct forms:
Giant Redwood (186), Banyan Tree (187), Weeping Willow (188), and Umbrella Acacia
(189). The shared catalogue remains the material-identifier authority.

| Family | Developmental character |
| --- | --- |
| Broad Oak | Substantial tapered bole, curved spreading primary limbs, upright secondary branches, clustered broad foliage, and a rounded age-tapered crown. |
| Spire Tree | Long vertically staged leader, reinforced bole, short upward sprays on outward boughs, and diminishing upper branches. |
| Blue Conifer | Layered, slightly descending primary boughs, upright secondary sprays, dense blue-green clusters, and a tapered crown. |
| Drywood Tree | Irregular leaning axis, substantial exposed wood, restrained branch hierarchy, and deliberately sparse foliage. |
| Mangrove Tree | Competing leaders and locally funded prop shafts that become absorbing roots when they encounter actual substrate. |
| Lattice Tree | Zigzag boughs with reinforced junctions and turquoise terminal clusters; its geometry intentionally remains exotic. |
| Giant Redwood | A three-cell vertical cadence per developmental unit, broad red-brown bole, a long clear lower trunk, and layered upper foliage. |
| Banyan Tree | Broad spreading branches, competing leaders, numerous paid descending prop shafts, and additional local substrate uptake when those shafts root. |
| Weeping Willow | Spreading crown arms, downward secondary axes and pendant shoots with leaves distributed along their lengths. |
| Umbrella Acacia | Late branching, broad nearly horizontal arms, short terminal sprays, and a deliberately abbreviated apical tuft. |

The traits in `native/include/cybersand/megaflora_woody.hpp` are developmental
budgets, not guaranteed mature dimensions. Space, substrate, resource transport,
neighboring organisms, damage, and world boundaries can all prevent a budget
from completing. The same authored start remains reproducible under the
qualified execution contract. Spatial hashes vary leader budgets, whorl
positions, branch lengths, handedness, and leaf lobes between seed locations.

## Local growth machinery

Every live rule reads the existing radius-one neighborhood and proposes at most
four adjacent buds. The World remains responsible for actual writes, one-credit
construction charges, finite soil credits, bounded nutrient transport, structural
support, hazards, and sparse scheduling. There is no persistent tree object,
global crown geometry, organism-wide scan, or per-branch rigid body.

The anatomy uses shared primitives rather than ten independent instruction
streams: a staged vertical leader; inherited directional boughs; secondary and
tertiary branch initiation; finite radial cambium sleeves; bounded terminal
shoots; connected foliage lobes; and substrate-seeking root fans. Primary branch
length falls toward the top of the crown. Species change the relative budgets,
angles, phases, foliage distribution, and local environmental responses.

Cambium is real paid tissue. A sleeve advances outward one cell at a time,
decrements its remaining radius, and becomes a terminal branch cell at zero.
Leader age reduces the sleeve radius up the trunk. Major boughs also emit short
perpendicular sleeves. The resulting trunk and branch mass participates in
ordinary support, damage, resource accounting, and rendering.

Mangrove and Banyan prop shafts use ordinary paid branch transport while they
are in the air. On immediate soil contact, their front proposes an actual root
whose new credits come only from that consumed substrate. This avoids pretending
that empty air contains soil credit or that the bounded root bootstrap can fund
an arbitrarily long hanging root.

## Compact state and compatibility

No persistent cell field or per-organism sidecar was added. The existing
16-bit `state_a` carrier stores nutrient credit in its low byte and developmental
metadata in its high byte. Credits are masked before every debit, transfer, or
accounting census; developmental bits never become fuel.

| Tissue | Developmental high byte |
| --- | --- |
| Stem | Unsigned remaining leader units; species controls vertical cadence. |
| Branch phases 0–2 | Low seven bits: remaining axis steps. High bit: inherited left/right bearing. |
| Branch phase 3 | Full-byte remaining radial sleeve extent; zero is terminal. |
| Twig | Low seven bits: remaining shoot steps. High bit: inherited bearing. |
| Foliage | Full-byte remaining connected-lobe extent; phase 3 is terminal. |
| Root | Full-byte remaining local exploration extent; phase 3 is terminal. |

The inherited bearing lets a secondary branch remain vertical for several cells
without losing its intended side. It does not require a distant trunk lookup.
The pure planner tests traverse these counters and their terminal transitions,
including authored extreme bytes and signed coordinate boundaries.

This is a new developmental law. Current-law native continuation preserves the
opaque high byte. Loading an old start remains different from proving that an
old live snapshot will follow its former morphology. Neither this lane nor its
native continuation witnesses establish exact live continuation with Wave Flow
enabled.

## Resource allocation and canopy continuity

The generic transient `Bud.max_packet` declaration retains the existing
16-credit absolute transport ceiling. Cambium requests at most its remaining
radial extent, and the last foliage layers request only a bounded shell demand.
This reduces credits parked in small organs that have no further useful work.
The cap changes no persistent cell layout and creates no new resource source.

Visual development also exposed a specific transport discontinuity. An active
axis could differentiate its own leaf or twig, preserving the old descendants'
structural parent pointers, while the axis's new plan no longer declared those
descendants as nutrient recipients. Real root reserves then coexisted with
unfunded leaf fronts.

The woody planner now retains already observed, same-species Foliage/Twig
children in spare proposal slots. A retained child must point exactly back to
the source, must be nonterminal, and must carry a positive developmental byte.
Its role, phase, and opaque developmental byte are copied unchanged. Extra ports
have low priority and at most eight credits per packet. A same-role child already
occupying a declared port keeps its existing counter and phase rather than being
reset to the new parent's proposed developmental state; the declared packet
remains bounded by sixteen credits. Retained ports cannot invent an
absent cell, adopt another parent's child, supply another species, or point back
to the source's own structural parent. The four-proposal limit remains intact.

## Support, damage, and recovery

Root growth retains small real mineral islands when only two adjacent soil
contacts remain. These are ordinary removable terrain cells, not an immunity
flag. The excavation witness removes all remaining terrain and requires both
the root system and aerial living tissue to retire, followed by sparse rest.

The final source-keyed union8 native suite passes **271 checks**. It retains an
equal 4,096-tick growth window, then separately settles its Oak hazard control
to actual zero-active rest at tick **8,784**. That control has 18,799 live cells,
including 9,773 foliage cells and 1,305 buried roots. Its damage observations
are deliberately distinct:

* Four finite crown Fire parcels killed the complete unprotected Oak, including
  its root reserve, by tick 1,024. The predecessor's root-survival expectation
  failed and that failure remains recorded.
* Forty-eight finite Acid parcels reduced foliage from 9,773 to 6,318 cells
  while preserving all 1,305 buried roots and the original anchor. The damaged world
  returned to zero-active rest. A fixed spill is qualified against erosion
  beyond its contact footprint, not an arbitrary percentage of a much larger
  crown. The earlier unchanged 50-percent assertion failure is retained.
* A separately named reserve-isolation experiment places a four-cell Wall
  firebreak **before ignition**. Its fire and no-fire arms receive the same
  destructive cut, and finish with identical living reserves: 1,398 living
  cells, 1,305 roots, and 44,949 stored credits. This demonstrates
  the barrier's effect; it does not make unprotected trees fireproof.
* A full transverse sever invalidates the detached living crown. Removing that
  blocker and supplying a finite NanoFeed parcel allows surviving tissue to
  regrow across the cut. This is explicitly food-funded local regrowth, not
  spontaneous restoration of the previous complete crown.

The current implementation provides cellular cutting, parent-edge invalidation,
native hazard response, and local regrowth. It does not implement physical tree
felling, uprooting rigid bodies, branch fracture bodies, or Rapier acceptance.

Earlier development outcomes remain part of the evidence. The union3 unchanged
Acid assertion required more than 50 percent foliage loss and failed after a
48-parcel spill removed 6,438 of 14,510 foliage cells. The current assertion
requires erosion beyond four times the directly authored contact footprint,
strict root and anchor survival, and final sparse rest. The union5 suite's 211
checks preceded the final canopy continuity correction; its results are not
substituted for the union8 run.

The original [Acid percentage failure](images/megaflora002-woody/history/failed-acid-percentage.txt),
[unprotected Fire failure](images/megaflora002-woody/history/failed-unprotected-fire.txt),
and [rejected crowded woodland](images/megaflora002-woody/history/rejected-crowded-woodland.png)
are retained with their historical provenance. The union3 diagnostic harness
was relinked against a frozen core, but its modified source was not separately
retained; those failure witnesses therefore do not claim a complete historical
harness rebuild manifest.

## Authored woodland starts

`godot/scripts/megaflora002_woody_starts.gd` supplies four ordinary Workbench
starts: Ancient Redwood Forest (2048×1024), Giant Tree Sanctuary (1024×1024),
Temperate Woodland (1024×1024), and Tropical Megaforest (2048×1024). All living
rectangles are single seeds. Terrain, finite beds, small relief hummocks, and
occasional old timber are authored; crowns and root systems are grown.

An initial tightly shared-ground woodland was rejected after native rendering:
fast understory occupied the woody establishment space and the trees stopped
small. The revised starts place large seeds on finite 36–44-cell soil hummocks
and lower vegetation at bed edges. This is habitat authoring, not a runtime
exception that allows trees to overwrite competitors.

The final four authored recipes were exported again after capture; all exported
rectangle streams match the captured starts byte-for-byte. Bounds, rectangle
limits, single-cell living edits, initial native species totals, final tick,
and four-worker configuration are checked by `woody_landscapes.py`. The
[landscape provenance](images/megaflora002-woody/landscapes/landscape-provenance.json)
retains the exact rectangles, native census, source manifest, frame hashes, and
current provider hash.

| Actual authored landscape | Seeds | Final tick | Living botanical cells | Final active blocks / visited cells |
| --- | ---: | ---: | ---: | ---: |
| [Ancient Redwood Forest](images/megaflora002-woody/landscapes/redwood-forest/tick-32768.png) | 28 | 32,768 | 356,869 | 0 / 0 |
| [Giant Tree Sanctuary](images/megaflora002-woody/landscapes/tree-sanctuary/tick-32768.png) | 7 | 32,768 | 121,750 | 0 / 0 |
| [Temperate Woodland](images/megaflora002-woody/landscapes/temperate-woodland/tick-16384.png) | 15 | 16,384 | 105,624 | 0 / 0 |
| [Tropical Megaforest](images/megaflora002-woody/landscapes/tropical-megaforest/tick-16384.png) | 36 | 16,384 | 238,129 | 0 / 0 |

These captures use the ordinary published recipes and four native workers.
The Sanctuary is the strongest monumental demonstration: both Redwoods develop
full-height crowns above dense lower vegetation. Temperate Woodland combines
three individually different Oaks, a Willow, a Conifer, and edge understory.
The Forest and Tropical scenes expose a limitation as well as scale: several
tall trees retain thin, poorly funded upper leaders when neighboring growth
changes their local development and transport paths. Those actual results are
retained, not replaced with manually filled canopies.

All four recipes use finite dry beds; this lane does not present them as aquatic
scenarios. Their native water census remains zero. Wetland and submerged
demonstrations belong to the separate landscape botany qualification.

### Actual setup validation and authored persistence

The ordinary Workbench route exposed a real boundary error after the initial
recipe-domain checks: the legacy setup `material` and `brush` fields do not use
the botanical descriptor's full catalogue selection and zero-radius brush.
The provider now keeps legacy setup values at `material=2`, `brush=2`, while
its descriptors keep the selected botanical material and `brush=0`. The fix
changes no authored rectangle or native morphology.

`test_megaflora002_woody_starts_native.gd` uses the actual `CyberDemoBridge`
70-word default liquid policy and passes **42 checks**. Every woody start
passes real `Setup.validate`, writes through ordinary `Setup.write_named`,
reopens through `Setup.read_named`, and compares equal to the authored start.
Negative controls require invalid legacy zero brushes and botanical IDs in
legacy selected-material fields to be rejected. Temporary saves use fresh
process-specific names and the test removes only files it created.

The [actual authoring log](images/megaflora002-woody/woody-authoring-native.txt)
and [source receipt](images/megaflora002-woody/woody-authoring-provenance.json)
retain this local Godot 4.7.2 development check. It is separate from the pinned
hosted engine and graphical delivery gates.

This is authored-start persistence. It does not serialize evolved cellular
state or resolve the separate Wave Flow live-continuation limitation.

## Measured morphology atlas

These are observed native results from the final union8 core, not promised
dimensions for every seed. Each specimen starts from one seed and a finite
Packed Earth bed, runs for 32,768 semantic ticks with one worker, and has no
added resource emitter. The established six use the predecessor's 256×768
fixture with seed `(128,640)`; the new four use a 512×1024 fixture with seed
`(256,880)`. The different fixture widths and soil depths are explicit, so the
new four are not presented as equal-resource predecessors.

| Family | Living cells | Aerial height | Occupied width | Bole width at 12 cells above seed | Foliage cells |
| --- | ---: | ---: | ---: | ---: | ---: |
| Broad Oak | 18,799 | 249 | 214 | 21 | 9,773 |
| Spire Tree | 38,161 | 553 | 184 | 15 | 22,218 |
| Blue Conifer | 12,963 | 197 | 119 | 19 | 7,104 |
| Drywood Tree | 4,324 | 132 | 118 | 15 | 502 |
| Mangrove Tree | 24,003 | 187 | 192 | 25 | 10,082 |
| Lattice Tree | 14,988 | 215 | 154 | 7 | 8,046 |
| Giant Redwood | 58,323 | 744 | 190 | 31 | 31,692 |
| Banyan Tree | 36,214 | 210 | 244 | 9 | 15,671 |
| Weeping Willow | 17,950 | 146 | 169 | 9 | 9,278 |
| Umbrella Acacia | 10,659 | 141 | 165 | 15 | 3,409 |

Every one of these ten final captures reports **zero active blocks and zero
visited cells on its final tick**. Computational rest does not imply that every
developmental front completed: Spire retains 167 unfunded leaf fronts, Redwood
21, Banyan 17, Acacia 15, Mangrove 8, and Conifer 6. Their finite, local four-port
transport graphs can strand a developmental opportunity while other tissue
holds credit. The scheduler correctly stops repeatedly trying those unchanged
fronts. The scope of the claim is inexpensive undisturbed rest, not globally
optimal nutrient routing.

The [established-family atlas](images/megaflora002-woody/woody-established-atlas.png)
and [new-family atlas](images/megaflora002-woody/woody-new-family-atlas.png) preserve
full native frames at a common scale within each sheet. The
[root cross-sections](images/megaflora002-woody/woody-root-cross-sections.png)
show actual collars, root fans, and Banyan prop contacts.

### Equal-window predecessor comparison

The [comparison sheet](images/megaflora002-woody/woody-predecessor-comparison.png)
uses identical 256×768 authored habitats, seed coordinates, finite resources,
one-worker execution, and 4,096-tick windows. Its predecessor authority is
`19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d`. The successor is still actively
growing in five of six panels; that is visibly different from the mature atlas.

| Family | Predecessor living cells | Successor living cells | Predecessor aerial height | Successor aerial height |
| --- | ---: | ---: | ---: | ---: |
| Broad Oak | 3,697 | 11,223 | 114 | 231 |
| Spire Tree | 3,459 | 12,663 | 521 | 539 |
| Blue Conifer | 3,671 | 10,948 | 169 | 196 |
| Drywood Tree | 402 | 4,324 | 73 | 132 |
| Mangrove Tree | 3,786 | 22,246 | 69 | 183 |
| Lattice Tree | 1,217 | 10,962 | 193 | 215 |

This is a morphology and investment comparison. More tissue requires more
active construction work, and the capture campaigns were run concurrently.
Their cumulative times do not establish a speed improvement. Use the principal
mission's separate active-growth and mature-rest performance evidence.

### Individual variation and visual limits

The [Oak variation gallery](images/megaflora002-woody/woody-individual-variation.png)
uses the same 384×768 finite habitat and 16,384-tick window, changing only seed
x from 168 to 192 to 223. The three specimens reach respectively 217, 256, and
248 cells in aerial height, with 18,716, 20,149, and 21,047 living cells. All
three rest at zero active blocks and zero visited cells. Their occupied aerial
coordinates remain different after translating each back to its seed origin;
the provenance records the normalized hashes and checks each occupancy count
against the native organ census. This demonstrates different actual shapes,
not merely different positions or color samples. It does not replace the
mission's exact replay and worker-configuration determinism tests.

The [canopy refinement sheet](images/megaflora002-woody/woody-canopy-refinement.png)
retains union6 beside the selected successor at identical crop bounds and
nearest-neighbor magnification. Banyan lobes overlap more fully, and Willow
curtains have more continuous foliage. The retained
[earlier development atlas](images/megaflora002-woody/woody-development-union6.png)
records the previous result instead of replacing its history.

The resulting trees are substantially larger and heavier, but visible limits
remain. Primary branches still exhibit repeated cellular spacing, the Willow
crown remains conspicuously forked, and some mixed-habitat Spires leave a thin
upper leader because local transport cannot fund all upper foliage. Lattice
geometry is intentionally regular. These limitations are visible in the
unretouched native captures and should guide future morphology work.

Woody branches and prop shafts require vacant space; they do not replace Water
or receive a special hydrological exception. A Mangrove seed therefore needs
an exposed soil contact and a usable air/soil route for establishment. A flooded
start can legitimately block it. None of the woody evidence claims invented
water, swimming root growth, or changed fluid authority.

## Reproduction and evidence scope

`native/bench/megaflora002_woody.cpp` constructs real native specimens. Its
arguments are output directory, tick budget, width, height, ground level,
comma-separated species IDs, seed offset, and worker count. It emits lossless
PPM captures, organ counts, sampled bole thickness, growth extents, per-role
stored credits, unfunded leaf-front observations, visited cells, active blocks,
and explicitly cumulative timing quantiles.

Use the source-keyed builder in `tools/megaflora002/build.py`; retain its
`.inputs.json` manifest alongside the executable, images, and log. Cumulative
quantiles mix active growth and rest and are not substitutes for the principal
mission's separately measured active and mature performance windows. The
inherited Material Renaissance sparse-rest threshold remains unchanged.

For example, from the repository root:

```sh
python3 tools/megaflora002/build.py --target native/bench/megaflora002_woody.cpp --target native/tests/test_megaflora_woody.cpp --target native/bench/megaflora_gallery.cpp
build/megaflora002-objects/test_megaflora_woody build/woody-qualification 4096
build/megaflora002-objects/megaflora002_woody build/woody-giants 32768 512 1024 880 186,187,188,189 0 1
build/megaflora002-objects/megaflora_gallery docs/operations/megaflora/images/megaflora002-woody/landscapes/tree-sanctuary/authored.rects 32768 build/woody-sanctuary 4
```

These commands rebuild the checked-out implementation. Compare its emitted
input key with the receipt before calling it a reproduction of the recorded
union8 result. Captures at a fixed tick show actual finite growth; an unfinished
crown is not completed by the renderer.

The development folder retains union3 and union5 comparison receipts, including
the rejected V-shaped crowns, the later curved crown silhouettes, actual severe
fire mortality, and the exact-parent nutrient trace that motivated canopy
continuity. Final gallery images and current-law qualification are recorded
with their own source checkpoint rather than retroactively relabeling those
intermediate experiments.

The current core input key is
`08b37ec1a5de606252455526256fc2051bd16cd957aee48f0918363409a33139`.
The [image provenance](images/megaflora002-woody/woody-image-provenance.json)
embeds the native source and executable manifests, decoded-pixel hashes,
full-resolution source images, scene dimensions, ticks, and final census.
The [native qualification log](images/megaflora002-woody/woody-qualification.txt)
records all 271 checks. The pure planner suite additionally passes 3,962,939
checks in optimized and AddressSanitizer/UndefinedBehaviorSanitizer builds;
the sanitizer run disables leak detection and does not claim a leak check.

[Redwood growth](images/megaflora002-woody/giant-redwood-growth.gif) and
[Banyan growth](images/megaflora002-woody/banyan-tree-growth.gif) are sequences
of actual native stages at ticks 0, 128, 512, 2,048, 4,096, 8,192, and 32,768.
Their retained PNG frames preserve exact RGB pixels; GIF palette conversion is
explicitly a presentation derivative. Displayed milestones have unequal native
tick intervals; animation durations do not represent measured execution time.
These native images are not presented as
application screenshots. Workbench graphical operation and hosted Windows
compilation are qualified separately by the principal mission.

## Actual Workbench development capture

The [before/after contact sheet](images/megaflora002-woody/application/woody-workbench-contact.png)
contains three real ordinary Workbench runs, with all six full-resolution
1600×900 screenshots retained. The application suite passes **647 checks** for
these selected scenes, all 31 native species endpoints, authored paint,
undo/redo and authored-start save/reopen. Scene installation asserts the exact
declared extent, and Play retains its native World. This is a **partial three
of thirteen scene development run**, using local Godot 4.7.2, GCC 14 and Linux
llvmpipe; it does not establish pinned hosted or physical Windows acceptance.

| Scene and full application frame | Actual extent | Actual ticks | Living cells, before → after | Play seconds |
| --- | --- | ---: | ---: | ---: |
| [Redwood Forest](images/megaflora002-woody/application/megaflora002-redwood-forest.png) | 2048×1024 | 4,096 | 28 → 134,752 | 431.885 |
| [Temperate Woodland](images/megaflora002-woody/application/megaflora002-temperate-woodland.png) | 1024×1024 | 4,102 | 15 → 70,553 | 249.318 |
| [Tropical Megaforest](images/megaflora002-woody/application/megaflora002-tropical-megaforest.png) | 2048×1024 | 4,096 | 36 → 171,623 | 461.474 |

The [source and frame receipt](images/megaflora002-woody/application/provenance.json)
binds native runtime `90d393dc9d3e10f500909c1062fa2984615ba52baa991f4de64d10d9fd7fafb6`,
original development build inputs and exact application scripts. Runtime and
scripts remained unchanged during the process. The complete log and native
readback are retained beside the images. Temperate Play overshoots its 4,096
minimum by six ticks; its row reports the observed window.

These captures expose substantial boles, root systems and understory, alongside
thin upper Redwood and Spire leaders and unfinished crowns. They show young
4,096-tick environments; the native 16,384–32,768-tick landscape renders above
remain separate. Software frame medians were 456.433, 295.817 and 283.045 ms,
respectively, under concurrent development workloads. These observations are
not controlled performance comparisons or a smooth-interaction claim.

The [original 240-second timeout](images/megaflora002-woody/application/retained-240s-timeout/application-readback.json)
remains retained: Redwood reached 2,758 of 4,096 ticks in 240.289 seconds.
The successor capture then used its declared 600-second woody watchdog while
preserving the full tick target. Completing that longer bounded window does
not erase the earlier timeout or clear the unchanged 95% material-performance
gate.

## Optional finite-reserve Redwood experiment

The [paired final frames](images/megaflora002-woody/reserve/reserve-comparison.png)
test whether a larger finite nutrient reserve fills the sparse upper leaders
in the published Redwood Forest. **The result is mixed, and the published scene
is unchanged.** Additional food improves four upper-crown regions and reduces
four others. Summed upper foliage increases, while total Redwood tissue and
foliage decrease. This is a retained resource-allocation experiment, not a
catalogue upgrade or an equal-resource comparison.

Both arms use the original 2048×1024 terrain occupancy, all 64 authored
rectangles, all 28 seeds, and the same eight Redwood positions. The optional
arm appends 4,660 one-cell NanoFeed deposits, replacing only existing PackedEarth
on a four-cell grid below each Redwood. Material composition changes; occupied
terrain geometry does not. NanoFeed contributes 200 potential per cell in
place of 64 from PackedEarth, an explicitly additional **633,760 finite
potential**. There are no emitters, mature-tissue paintings, or post-start
injections. Its 4,724 rectangles remain within ordinary authoring limits.

| Native measure at 32,768 ticks | Published control | Optional finite reserve |
| --- | ---: | ---: |
| Initial total resource potential | 12,797,340 | 13,431,100 |
| All living botanical cells | 356,869 | 344,729 |
| Redwood cells | 332,786 | 319,106 |
| Redwood roots | 11,766 | 11,023 |
| Redwood stems, branches and twigs | 150,056 | 141,417 |
| Redwood foliage | 170,956 | 166,658 |
| Redwood foliage in upper spatial regions | 57,885 | 64,991 |
| Redwood stored credits | 426,492 | 540,256 |
| Unfunded Redwood leaf fronts | 868 | 753 |
| Remaining NanoFeed cells | 0 | 3,317 |
| Visits in the subsequent 256 rest ticks | 0 | 0 |

Upper regions count Redwood cells more than 400 cells above the original seed
in each horizontal partition. Partition boundaries lie halfway between seed
x coordinates. This is a spatial census, not persistent organism ownership.
The exact eight-region counts and every growth stage are in the
[machine results](images/megaflora002-woody/reserve/results.json).

The [growth-stage contact sheet](images/megaflora002-woody/reserve/reserve-stages.png)
shows the actual 4,096, 16,384 and 32,768-tick frames. Visually, the reserve arm
fills several previously sparse upper leaders, especially the fifth and eighth
regions, but leaves a much larger gap in the first tree, which had a nearly
continuous control crown. The fifth region grows from 2,722 to 11,626 upper
foliage cells; the first drops from 15,440 to 736. Resource placement is
therefore not interchangeable with usable transport to every growth front.
The combination of unused deposits, more stored credits and fewer roots
motivates further allocation and accessibility experiments; it does not isolate
a single proven cause. Both populations become dormant with unfinished fronts.

The native-policy exporter passes 19 checks, including ordinary named
authored-start save and exact reopen. The optional starts are retained as
[control](images/megaflora002-woody/reserve/setup-redwood-reserve-control.json)
and [reserve](images/megaflora002-woody/reserve/setup-redwood-reserve-enriched.json).
Copy either file, retaining its filename, into the application's
`user://workbench` folder to make its name available to the ordinary named-start
loader. These are initial-condition files; they do not contain the grown
landscape. Their save/reopen is qualified against the actual local native
policy. Graphical loading of these optional variants is not claimed.

The [provenance receipt](images/megaflora002-woody/reserve/provenance.json)
retains the exporter, source-keyed probe manifest, resource counts, original
logs, and ten full-resolution native PNGs. The control reproduces the published
32,768-tick content hash `aedc3ce7b5f7695b` exactly. Both arms use four observed
workers and the same native input key
`3ca366b121201a5f06244436c5ed3f6c116b40f6b1dac9e87041b28d0476c1df`;
all sampled potential stays below its arm's initial bound. Their concurrent
development elapsed times are not controlled performance measurements.

To reproduce the optional experiment, run
`tools/megaflora002/redwood_reserve_export.gd` through the actual Godot project
with `MEGAFLORA_REDWOOD_RESERVE_OUTPUT` set to an explicit output directory and
an isolated development user-data directory. Build
`native/bench/megaflora002_woody_reserve.cpp` with the shared source-keyed builder.
Its arguments are recipe path, tick count, output directory and workers. Replay
each retained `.rects` file for 32,768 ticks with four workers; the probe adds
256 measured rest ticks. No shared planner, ordinary scene provider or runtime
law was changed for this experiment.
