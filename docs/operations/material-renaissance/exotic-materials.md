---
title: Material Renaissance exotic material recipes
status: Current
document-kind: guide
canonical-for: [material-renaissance-exotic-recipes]
scope: Draft/HOLD material candidates, finite resources, historical disposition, and local interaction recipes
last-reviewed: 2026-11-30
related-documents: [../../systems/materials-and-rule-kernels.md, ../../systems/material-appearance-and-rendering.md, performance-registration.md]
---

# Exotic material laboratory

These are source-implemented candidates for [MATERIAL-RENAISSANCE-001 / #807](https://github.com/techrote/cybersand/issues/807).
They remain **Draft/HOLD**. Their fictional chemistry serves paint-and-play
behavior; it does not claim laboratory fidelity. Source is the
[exotic kernel include](../../../native/src/material_renaissance_exotic.inc);
the [descriptor manifest](../../../tools/material_renaissance/exotic_descriptors.json)
records exact IDs, density, compact state, appearance projection and capabilities.

## Material catalogue

Stationary chemistry/signal periods follow existing coordinate-staggered lanes.
Mobile lifetime/cure/charge counters travel with their cells, so motion cannot
evade expiry by repeatedly changing coordinate phase. All periods count admitted
native updates; a masked or excluded cell is paused, not secretly simulated.

| ID | Material | Actual behavior and compact state | Limits and interactions |
|---:|---|---|---|
| 132 | Fuel Gas | Buoyant gas; hot contact converts it to Fire on the four-tick lane. | Persistent in a sealed vessel; no gas-pressure claim. |
| 133 | Flammable Vapour | Heavy gas pools downward; `a` starts at 160, `b` divides admitted updates by eight. | Finite evaporation to Empty; hotter/longer Fire payload than Fuel Gas. |
| 134 | Ash | Light gray settling powder using existing granular transport. | Residue and decomposer food. Existing Coal still produces Dust. |
| 135 | Resin | Viscous liquid; `a` cure starts at 64; `b` advances the four-update cure divider. Loses one unit, or four beside Cured Resin. | Cures while blocked or moving; heat ignites it. |
| 136 | Cured Resin | Solid amber seal; existing combustible kernel and `b` burn state. | Intentionally structural product for plugs and translucent fills. |
| 137 | Aerogel | Lightweight porous solid captures one Oil/Vapour cell, hands it to dry pores further in, then becomes Resin with 32 cure units. Heat makes Ash. | No Water absorption, hidden reservoir or thermal-insulation solver. |
| 138 | Conductive Granules | Settling powder; `b` charge, `a` two-update decay divider. Spark/active Synaptech supply charge; neighboring Metal/granules share half their remaining charge. | Excites Synaptech; does not emit Spark or invoke Metal's Water-boiling branch. |
| 139 | Nano Feed | Gold settling feedstock. | Consumers explicitly spend each feed cell. |
| 140 | Nano Waste | Dark settling residue. | Inert to nanokernels; finite-life living decomposers can recycle it under their separate budgets. |
| 141 | Nano Seed | Dormant seed spends one adjacent Feed and becomes Branchite with 48 growth units. | No feed means no growth; Inhibitor blocks activation. |
| 142 | Morph Gel | Viscous liquid; `a` lifetime starts at 128, `b` eight-update divider. With Feed and two neighboring hard surfaces it spends Feed and becomes Branchite with 12 units. | Fits junctions; unused gel becomes Waste; Inhibitor suppresses conversion. |
| 143 | Branchite | `a` finite growth energy, `b` one of five upward/lateral headings. Each new cell costs one energy; forks divide the remainder. | Blocked tips sleep. Depleted segments spend one Feed for 32 units. Heat makes Ash; Inhibitor stops growth. |
| 144 | Repair Gel | Viscous liquid swallows Feed and builds a row of Scar Tissue between hard sides up to five cells apart. | One Feed per repaired cell, with no Waste; a lone floor is insufficient. |
| 145 | Scar Tissue | Stable solid repair product. | Intentionally inert; no autonomous repair/memory claim. |
| 146 | Synaptech | `a`: four-step excitation; `b`: twelve-step refractory period, on the two-tick lane. Reads Spark, charged Metal/granules, firing neighbors and Pulse Cell. | Actual traveling waves and refractory suppression; Inhibitor blocks excitation. |
| 147 | Pulse Cell | `a`: initially 24 pulses; `b`: 24-step cooldown. Its 24/23 phase excites receptive neighbors. | Every pulse spends fuel, even unconnected. One Feed restores 24 pulses. Inhibitor closes its active phase. |
| 148 | Inhibitor Cell | Stationary suppressor read by neighboring kernels. | Stops nanogrowth, gel conversion and signals; accelerates Goo expiry. No world scan. |
| 149 | Grey Goo | Selectively consumes Plant/Fungus/Seed, Wood/Oak Timber, Resin/Cured Resin and Feed. `a`: lifetime initially 96; `b`: six-update divider, two when inhibited. Replication divides life minus one. | Food never replenishes life. No Water/arbitrary terrain consumption. Acid makes Waste; heat makes Ash; Inhibitor blocks replication and quadruples decay. |

## Paint-and-play recipes

**Fuel vessels.** Put Fuel Gas low in a closed Wall chamber and Vapour high in
another. Observe opposite motion, then persistent gas versus thinning vapour.
Add a Spark or Fire inlet. Existing combustion owns the resulting flame; Smoke
remains nonflammable.

**Resin seal.** Paint Resin across a small opening. Its slow flow ends in a hard
amber seal. Cured Resin around the rim speeds cure. Beside Oil, Aerogel spends
one pore cell and one Oil cell to form Resin. A body mask prevents hidden Oil
from being consumed.

**Nano bonsai.** Put Nano Seed on a Feed tray with open space above. Feed is
ordinary powder: use a floor or three-cell-wide tray so it cannot slip diagonally
away. One fed seed, without further Feed, creates at most 49 Branchite cells.
Inhibitor beside a tip pauses growth; erasing it resumes growth. Removing a
blocked neighbor also wakes a long-idle tip. Adding Feed to depleted Branchite
pays for another extension.

**Repair stitch.** Make a one-cell gap between opposing hard surfaces. Put Repair
Gel in the gap and hold Feed beside it. The gap becomes Scar Tissue and Feed
becomes Waste. Compare with the same gel above a single floor: no repaired solid
appears. Morph Gel responds to any two hard neighbors and grows a small branch.

**Refractory circuit.** Draw a thin Synaptech path and place Pulse Cell beside one
end. A bright excitation wave leaves a refractory tail. Inhibitor beside the
middle stops transmission. The source exhausts its pulses; Feed pays for more.
Diagonal contacts conduct too, so leave an empty cell between unconnected wires
in every direction. Charged granules provide a movable circuit connection.

Closed loops can retain a circulating excitation **after source fuel is gone**.
This is fixed-population excitable dynamics, not new material creation or a
claim of conserved electrical energy. The native witness uses a 25-by-25-cell
Synaptech perimeter, one source pulse and an initially refractory neighbor to
launch one direction. A circulating wave remains active during all 256 sampled
late ticks; an Inhibitor break extinguishes it. An ordinary material-only setup
cannot paint the initial refractory byte: briefly block one branch with
Inhibitor, launch a pulse, then erase that temporary block before the wave returns.
Keep a permanent inhibitory break in the comparison ring.

**Controlled erosion.** Put Goo against Wood inside a Wall tray. It converts
selected food and divides finite life among offspring, then becomes Waste.
Beside Inhibitor it cannot replicate and expires faster. This bounded GreyGoo
cannot consume the whole world indefinitely.

## Ownership, finite resources and Water

The exotic family is one `RuleKernel::RenaissanceExotic` case inside World. No
thread, object registry, allocator, script runner, extra cell field or ecology
scheduler is introduced. Reads/writes stay in the source's Moore neighborhood;
existing helpers own transport, update stamps, masks and wake/dirty behavior.

Custom conversion products and target predicates exclude Water. Transport may
exchange occupancy while preserving Water through its existing owner. The
nineteen-slot serialized Water conversion ledger is unchanged. Ignition can
indirectly invoke existing Fire/Lava/Water laws; it does not hide a new Water sink.

Branchite potential is `sum(energy) + cell count`; it never increases without a
Feed payment. Goo's aggregate travelling-life potential is `sum(2*a - b)`;
each admitted update/replication reduces it. Pulse Cell fuel only increases by
consuming Feed. Finite organisms can explicitly recycle Waste under the living
lane's own irreversible lifespan. Signal loops have fixed cells and bounded
local work but may continue until broken or inhibited.

Blocked tips may sleep while retaining energy. Cure/lifetime/charge/refractory
work retains future opportunities. Visible masks are contact authority: stored
hidden resources cannot be consumed. These source rules do not promise a fixed
wall-clock lifetime under arbitrary pausing, masking or frame rates.

## Historical 36-concept disposition

Conversation recovery confirmed the original user commission at
`2026-10-25 19:51:20Z` and assistant proposal at `19:51:31Z`, including the
six-family structure and the first twelve names. The complete 36-name bank
below follows the [canonical issue](https://github.com/techrote/cybersand/issues/807).
The remaining twenty-four names were not returned verbatim from the original
conversation in that recovery. No original repository implementation, historical
commit or public artifact URL was independently recovered. The bank records
creative intent, not evidence of implementation. Nine names are implemented
here; 27 remain deferred. Similar behavior is not double-counted.

| Family | Implemented names | Deferred names and reason |
|---|---|---|
| Morphogenesis | NanoSeed, MorphGel, Branchite | LatticeBloom, SkinWeave, CoreFormer: require distinct behavior beyond current growth/skin/construction. |
| Signalling | Synaptech, PulseCell, InhibitorCell | AxonGel, MemoryMesh, GateMatter: movable circuits, persistent memory and truth tables need separate witnesses. |
| Swarms | None | NanoSwarm, Assembler, CarrierMites, BridgeBots, ClusterCell, TrailMatter: no new swarm/entity framework or import of the independent SWARM programme. |
| Repair | RepairGel, ScarTissue | PatchCell, WatchCell, SealantNano, PhoenixCell: bounded repair is covered; surveillance/resurrection need distinct state/resource contracts. |
| Artificial ecology | None under these names | GrazerNano, PredatorNano, ParasiteCell, Symbiote, SporeNano, TerritoryCell: the separately named living cohort provides bounded ecology, without claiming all historical concepts. |
| Exotic systems | GreyGoo | CyclicNano, WaveGlass, TuringGel, EdgeSeeker, VoidWeaver: genuine patterns, boundary following and erosion need causal controls; color cycling/unbounded deletion are rejected substitutes. |

Later proposals remain separate. Aerogel is implemented as oil-absorptive
structure. NanoSponge's exact Water storage, generalized CatalyticNano and
Langton-inspired turning cells are deferred. PatternBot is not silently added
to the recovered 36-name list.

## Source-local qualification

[Native adversarial tests](../../../native/tests/test_material_renaissance_exotic.cpp)
passed twelve groups and 5,683 assertions at test source `ee717ae183`, over frozen
native integration `40cdf8e5f`, on Linux/GCC 14.2/O1/native phased World. Cases cover identity,
gas motion/expiry/ignition, cure/sorption, body masks, feed costs, growth budgets,
4,096-tick dormant reawakening, refractory propagation, inhibition, persistent
loop containment, Goo extinction, travelling-life bounds, fractional Water
against all eighteen IDs, one/four-worker comparison and exact save continuation.
The [consumer ledger](exotic-consumer-ledger.md) records actual Materials Lab
viscosity effects and unchanged vertical controls for all four new liquids,
plus direct powder and inert-product controls.

The first development failure remains recorded: a Feed pellet slid off a
one-cell pedestal before the sampled contact lane. A wider tray corrected the
witness without changing granular/chemistry laws. The mobile lifetime revision
replaced coordinate lanes with travelling counters for these new materials;
it does not retune existing materials. This local pass does not qualify later
integrated changes. Graphical/extracted Windows results, authoring/Undo/Redo,
Materials Lab applicability, the [performance gate](performance-registration.md)
and owner feel remain separate mission obligations.
