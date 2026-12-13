---
title: Material Renaissance living pixels
document-kind: contract
canonical-for: [material-renaissance-living-pixels]
status: Current
scope: Draft candidate material IDs 150–160; bounded flora, spores, material critters, provenance and qualification limits
last-reviewed: 2026-11-30
related-documents: [materials-and-rule-kernels.md, material-appearance-and-rendering.md]
---

# Material Renaissance living pixels

**Draft/HOLD candidate for [MATERIAL-RENAISSANCE-001 / #807](https://github.com/techrote/cybersand/issues/807).**
The six flora, one spore material and four critters extend the existing native
material dispatcher. They add no entity owner, per-plant object, ecological
scheduler, scripting VM, cell field or save format. The ordinary Workbench
paints and simulates the same IDs as every other material.

The principal's integrated qualification and Windows evaluator qualify the final
union. Lane-local native results below do not establish physical Windows/GPU
appearance, complete Workbench usability, or owner acceptance.

## Catalogue and behavior

All writes and neighborhood queries in
[world_living_kernels.inc](../../native/src/world_living_kernels.inc) stay within
one cell of the source. The source file is included inside the existing World
kernel switch. All rules use mask-visible contact authority, ordinary native
write/movement helpers and stable coordinate/tick random streams.

| ID | Material | Actual behavior | Initial budget and limits |
|---:|---|---|---|
| 150 | Branch Vine | Upward, alternating diagonal stems; periodically splits its remaining energy into unequal branches | 96 growth units; one unit spent per new cell or blocked attempt |
| 151 | Tide Kelp | Narrow bending frond with sparse lateral leaves; starts beside Water/Brine or existing kelp | 96 units; extends into Empty only; never replaces or consumes Water |
| 152 | Shore Creeper | Ground-supported horizontal runner with occasional upright accents; reverses around liquid obstructions | 96 units; follows visible local solid/powder support; cannot tunnel through walls |
| 153 | Bloom Climber | Thin attached upward stem with sparse lateral blossoms; active buds can donate finite pollen | 96 units; pollinator collection removes eight growth units |
| 154 | Lumen Coral | Alternating diagonal branches with an open, narrow silhouette and terminal accents | 112 units; periodic unequal branch split; intended restrained luminous projection |
| 155 | Mycelium | Low spreading network beside Wood/Oak Timber, earth, Sand, Ash, Waste or established mycelium; builds short stalks and caps, then releases real spores | 80 units; each fruiting bud receives eight units; stalk/cap growth spends that budget before the remaining units enter a spore |
| 156 | Living Spore | Falls through Empty; germinates on suitable substrate; carries genotype and an age divider | 48 units; one spent per eight actual visits, one at germination; zero becomes NanoWaste |
| 157 | Nibblebyte | Material-scale crawler; consumes Plant/Fungus and the six new flora, leaving NanoWaste | 240 life units; never reproduces or replenishes life |
| 158 | Bloomboing | Diagonally drifting pollinator; carries finite pollen from an active Bloom Climber, then deposits a real spore | 240 life units; collection removes eight plant units, delivery spends eight additional life units |
| 159 | Lanternsnail | Slow material crawler; recycles one Ash, Dust or NanoWaste cell into NanoFeed while moving into that cell | 240 life units; each recycling action spends eight extra life units; no free perpetual recycling |
| 160 | Coilviper | Selective material predator; eats Nibblebyte or legacy Mite, leaving NanoWaste | 240 life units; ignores pollinators, Water and structural materials |

These are fictional game-local rules. Nibblebyte, Bloomboing, Lanternsnail and
Coilviper are one-cell agents, not the multi-cell sprites or swimming entities
used in Xenocean. No swimming, steering field, flocking or reproduction is
claimed for them.

## State, cadence and finite costs

All material-specific values remain within the existing non-Water byte domain.

**Flora:** `state_a` is remaining growth energy. `state_b` stores five bits of
local tip phase, bit 6 for a terminal/leaf accent (or an energetic Mycelium
fruiting bud) and bit 7 for horizontal orientation. It is not a combustion
countdown. A placement consumes one unit
and divides only the remainder between the existing cell and its child.
Blocked, dry or inhibited attempts consume one unit without creating a child.
For an isolated root with energy E, the sum of living cell count and remaining
growth/spore energy never exceeds E + 1. Mature cells retain their shape.

Growth and hazard conversion run on the existing four-tick contact lane.
An energetic waiting cell retains its next opportunity. Mature hazard-free
flora can sleep. A real visible Fire/Lava/MoltenGlass/Spark, Acid or Toxic
Sludge neighbor retains work until the contact lane is due; hot contact becomes
Fire, corrosive/toxic contact becomes NanoWaste. A masked hazard cannot affect
a stored plant. Inhibitor Cell drains attempted growth without renewing energy.

**Spores:** the low three `state_b` bits hold a genotype and the next three bits
hold a traveling age divider. This divider advances with the spore on every
selected update, so movement cannot evade expiry by changing coordinate phase.
Genotypes 0–5 map to the six flora; genotype 0 chooses an environment-compatible
form on germination. Ash, Mycelium, Wood and Oak Timber favor Mycelium; nearby Water or
Brine favors Tide Kelp; NanoFeed favors Lumen Coral; ordinary soil chooses Vine
or Creeper. Explicit nonzero genotypes survive transport. Suitable support is
Sand, Packed Earth, Ash, NanoFeed, Mycelium, Wood or Oak Timber. Other structural
timber materials are not automatically fertile. Germination on NanoFeed
converts that one support cell into NanoWaste and does not replenish spore
energy. Heat/Acid kills a spore into Ash.

**Critters:** `state_a` is life and never increases. Motion, feeding and aging
share the existing eight-tick lane. The cell stays in place while waiting, so
each survivor loses a life unit within at most eight selected ticks. Extra
recycling/pollen costs shorten life further. Zero life or hot/acid/toxic contact
becomes NanoWaste. `state_b` carries facing; Bloomboing also stores a one-bit
pollen load and a four-bit delivery cooldown. No operation creates a new
critter. Region pause and body masking preserve existing World pause semantics;
they are not elapsed-wall-clock aging.

The finite snail lifetime is an explicit recycling resource. A closed scene
cannot create an everlasting Waste→Feed→growth cycle through these critters.
Adding fresh organisms or using the existing Cloner is an owner-authored
resource source, just as for older materials.

## Useful interaction recipes

**Dry garden and wet edge.** Paint a thin Packed Earth ledge and a small Water
cup. Dab single-pixel Vine, Kelp, Creeper and Coral roots above the ledge.
Keep open air above them; Kelp needs a wet or established-kelp neighbor to start.
Use separate dabs and some empty space to see the distinct silhouettes.

**Bloom corridor.** Grow Bloom Climbers along a narrow trellis and introduce a
few Bloomboings while tips still contain growth energy. Watch an actual spore
leave a pollinator, fall onto soil and establish a new plant. A fully exhausted
mature flower does not provide unlimited pollen.

The terrarium's first donor has a three-cell glass cloche that retains its
finite pollen while the pollinator departs through the open right edge. A
short Packed Earth strip on the adjoining shelf catches delivered spores;
the other two trellis flowers remain open controls. Pine Planks and Birch
are structural supports, but are not fertile native spore substrate.

**Mycelium shelf.** Place sparse Mycelium beside Wood, Oak Timber or earth, leaving small
air gaps above the shelf. Spores cost the network energy, fall, and can
establish a daughter patch. Blocking all adjacent cells terminates the growth
rather than making a permanent hidden retry loop.

**Grazing and recycling.** Introduce Nibblebytes into an established thicket.
They open gaps and leave Waste. A few Lanternsnails turn finite detritus into
NanoFeed, useful for the nanomatter cohort. Coilvipers selectively reduce local
Nibblebytes and Mites. In a contained scene all four critter species can become
extinct; resetting or repainting replenishes the experiment.

**Containment controls.** Wall and transient body masks exclude growth and
feeding. Inhibitor Cell stops further local expansion by consuming attempts.
Heat and Acid are destructive controls. Water is an environmental cue and
movement obstacle; none of these new kernels uses it as food or growth mass.

## Xenocean source intake and adaptation

Read-only creative reference:
[techrote/xenocean at 3f3f004fae46531e0566cec6fd6111bcaf650e57](https://github.com/techrote/xenocean/tree/3f3f004fae46531e0566cec6fd6111bcaf650e57).

The [README](https://github.com/techrote/xenocean/blob/3f3f004fae46531e0566cec6fd6111bcaf650e57/README.md)
records 22 plant programs. The
[plant contract](https://github.com/techrote/xenocean/blob/3f3f004fae46531e0566cec6fd6111bcaf650e57/tools/plants/CONTRACT.md)
asks for attached growth, substantial negative space, sparse accents, bounded
per-step work and finite blocked termination. Those behavioral goals transfer;
its per-plant objects, path arrays, maps and queues do not.

| Inspected reference | Relevant idea | Bounded adaptation / disposition |
|---|---|---|
| [vines.js](https://github.com/techrote/xenocean/blob/3f3f004fae46531e0566cec6fd6111bcaf650e57/tools/plants/vines.js): Gale Pennant, Spindle Braid, Tidal Selvedge, Shoreline Crozier | Asymmetric stems, bending ribbons, grounded runners and sparse tips | Local phase/orientation bytes select Vine, Kelp and Creeper candidates |
| [patterns.js](https://github.com/techrote/xenocean/blob/3f3f004fae46531e0566cec6fd6111bcaf650e57/tools/plants/patterns.js): Quill Candelabra, Lozenge Lantern, Beacon Ladder | Unequal branching, open structure and occasional light/flower accents | Split finite tip budgets; no precomputed growth graph |
| [dragon.js](https://github.com/techrote/xenocean/blob/3f3f004fae46531e0566cec6fd6111bcaf650e57/tools/plants/dragon.js) | Dragon/Lévy folds and Sierpinski-like negative space | Full recursive curve programs deferred; narrow bent fronds and sparse branching only |
| [hilbert.js](https://github.com/techrote/xenocean/blob/3f3f004fae46531e0566cec6fd6111bcaf650e57/tools/plants/hilbert.js) | Ordered ribbons, interrupted bays and light nodes | Exact Hilbert traversal deferred; no new per-plant itinerary storage |
| [peano.js](https://github.com/techrote/xenocean/blob/3f3f004fae46531e0566cec6fd6111bcaf650e57/tools/plants/peano.js) | Peano/Moore/Gosper paths and sparse spore-like accents | Curve implementation deferred; actual budget-funded spores implemented |
| [hybrid.js](https://github.com/techrote/xenocean/blob/3f3f004fae46531e0566cec6fd6111bcaf650e57/tools/plants/hybrid.js): Seep Colony and hybrid curves | Connected reachable pores, no unsupported islands | Only successful local placement can establish a new growth cell |
| [critter catalogue](https://github.com/techrote/xenocean/blob/3f3f004fae46531e0566cec6fd6111bcaf650e57/xenocean.html#L2231-L2264) | Named grazers, pollinators, crawlers and predators with food lists and lifespans | Four independently implemented one-cell behaviors, no copied sprites or entity machinery |

The complete pinned tree contains no LICENSE file. No Xenocean JavaScript,
sprite art or numerical behavior table is copied into CyberSand. This work uses
independent implementations of the observed behavioral and aesthetic ideas and
retains source attribution. It makes no licensing determination for any future
source reuse and performs no Xenocean write.

Deferred living candidates are Driftjelly/filter feeding, true aquatic swimming,
burrowing, additional pollinator species and programmed fractal growth. They
would need their own bounded mechanisms and meaningful qualification; the new
IDs are not placeholders for them.

## Native qualification and retained limitations

The standalone
[test_material_renaissance_living.cpp](../../native/tests/test_material_renaissance_living.cpp)
checks finite energy, visibly distinct occupied shapes, blocked/dry/inhibited
growth, dormant hazard timing across multiple coordinate phases, masked hazards
and unmask wake, genotype germination, moving-spore expiry, real pollen delivery,
grazing, predation, bounded recycling, extinction, cross-chunk masks, fractional
Water, configured 1/4-worker physical equality, observed parallel participation,
exact native physical-state continuation, connected finite-cost fruiting bodies,
selective negative food controls, and exact Water accounting/1–4-worker equality
in a mixed Wave scene.

Its optional output directory emits before/mature PPM cell planes using the
actual simulated material IDs and descriptor RGB values. These are diagnostic
native occupancy captures, not Godot screenshots or GPU appearance evidence.

The first native run passed its initial behavioral gates but showed a weak
three-cell Creeper at a wet obstruction. The retained correction disallows
climbing a liquid obstacle, carries the actual reversed heading and strengthens
the specimen gate to at least 32 cells. On the same 64-unit fixture it produces
65 cells over 58×2, while Vine forms 28×26, Kelp 6×55, Climber 2×57, Coral 6×32
and Mycelium 18×5. These dimensions describe one fixture, not a universal shape
guarantee or a performance benchmark.

Native exact continuation is scoped to the supported Current/FreeMass domain.
The separate Wave backend has its existing physical-state format limitation.
Ordinary Workbench authored Save/Reopen, Undo/Redo, renderer behavior, final
source-matched Windows runtime, extracted evaluator and physical owner review
remain separate integrated gates.
