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

The source-keyed union5 native suite passed 211 checks before the subsequent
canopy-continuity correction. It retained an equal 4,096-tick growth window,
then separately settled its Oak hazard control to actual zero-active rest at
tick 7,529. Its recorded damage observations are deliberately distinct:

* Four finite crown Fire parcels killed the complete unprotected Oak, including
  its root reserve, by tick 1,024. The predecessor's root-survival expectation
  failed and that failure remains recorded.
* Forty-eight finite Acid parcels removed thousands of foliage cells while
  preserving all 1,305 buried roots and the original anchor. The damaged world
  returned to zero-active rest. A fixed spill is qualified against erosion
  beyond its contact footprint, not an arbitrary percentage of a much larger
  crown. The earlier unchanged 50-percent assertion failure is retained.
* A separately named reserve-isolation experiment places a four-cell Wall
  firebreak **before ignition**. Its fire and no-fire arms receive the same
  destructive cut, and finish with identical living reserves. This demonstrates
  the barrier's effect; it does not make unprotected trees fireproof.
* A full transverse sever invalidates the detached living crown. Removing that
  blocker and supplying a finite NanoFeed parcel allows surviving tissue to
  regrow across the cut. This is explicitly food-funded local regrowth, not
  spontaneous restoration of the previous complete crown.

The current implementation provides cellular cutting, parent-edge invalidation,
native hazard response, and local regrowth. It does not implement physical tree
felling, uprooting rigid bodies, branch fracture bodies, or Rapier acceptance.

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

The development folder retains union3 and union5 comparison receipts, including
the rejected V-shaped crowns, the later curved crown silhouettes, actual severe
fire mortality, and the exact-parent nutrient trace that motivated canopy
continuity. Final gallery images and current-law qualification are recorded
with their own source checkpoint rather than retroactively relabeling those
intermediate experiments.
