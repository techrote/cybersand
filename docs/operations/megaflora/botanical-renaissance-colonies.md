---
title: Botanical Renaissance landscape colonies
status: Current
document-kind: guide
scope: MEGAFLORA-002 native colony development, authoring, finite resource and aquatic boundaries
canonical-for: [megaflora002-landscape-colonies]
last-reviewed: 2026-12-02
related-documents: [landscape-colonies.md, mission.md]
---

# Botanical Renaissance landscape colonies

**Draft/HOLD.** This is the landscape-botany lane of MEGAFLORA-002. The
[predecessor evidence](landscape-colonies.md) retains its original source and
claims. Physical Windows acceptance remains with the owner.

## Implemented forms

All vegetation is authoritative native cellular material. The
[colony planner](../../../native/include/cybersand/megaflora_colonies.hpp) returns
at most four radius-one proposals, and the shared growth kernel pays for every
admitted cell. No plant objects, meshes, hidden foliage, emitters or ecology
manager are introduced.

| Material | Development and useful habitat |
|---|---|
| Meadow Grass, 173 | Denser shallow rhizomes feed unequal multistage blades and lateral leaves on finite soil. |
| Marsh Reed, 174 | Wet germination, substantial sheathed culms, unequal internodes and amber terminal heads. |
| Bramble Shrub, 175 | Multiple thickened stems, longer secondary branches, fine twigs and overlapping finite foliage lobes. |
| Climbing Vine, 176 | Real surface attachment, local forks, exposed leaf clusters and longer parent-dependent hanging branches. |
| Carpet Moss, 177 | Surface runners acquire soil before spreading; native leaf tufts build a layered carpet. |
| Giant Kelp, 178 | Wet stipes carry broader asymmetric ribbons and fronds; dry continuation remains bounded. |
| Floating Fern, 179 | Wider raised fans on Water-supported surface runners, retaining nutrient transport when their own roots displace supporting Water. |
| Fern Bracken, 190 | Rhizome-fed upright and arching rachises with pinnate lateral fronds, outward-oriented leaflets and finite developmental lengths. |
| Bamboo Reed, 191 | A dry-land bamboo analogue: long sheathed canes, visible nodes, lateral branches and terminal leaf fans. Its name does not imply Marsh Reed's wet gate. |
| Water Lily, 192 | Broad shallow surface pads, limited hanging roots and raised flower tissue. Sideways admission requires real Water support. |
| Hanging Epiphyte, 193 | Descending axes, lateral shoulders, leaf fans and secondary drapes below real structural support. The host supplies attachment, never free nutrients. |

The new four identities follow the existing catalogue without reassigning old
IDs. Native diagnostic colors distinguish actual tissue roles; they add no
cosmetic cells to a specimen.

## Compact development and resources

Vine fans and the new fern, bamboo, lily and epiphyte planners use the existing high byte of
native `state_a` for a remaining developmental length. Its low byte remains
finite nutrient credit. A length byte is neither fuel nor a tick counter. An
unfunded shoot cannot advance simply because it has a long developmental budget.
No per-cell field, sidecar or per-organism allocation is added.

Growth is still paid through finite Packed Earth, Ash, Nano Waste, Nano Feed and
Nutrient Vein behavior owned by the common kernel. Tests sum the low resource
byte, not the complete packed word. Terminal sheath tissue uses the existing
Dormant role as an anatomical endpoint; scheduler dormancy is measured separately
and does not follow from that role name.

Short foliage fronts request at most four nutrient credits per refill. Completed
leaves request none. These smaller demand declarations retain the common
16-credit absolute ceiling and exact donor debit; they reduce resource parked
in blocked leaves without creating food.

All runners retain exact parent direction, role, phase and developmental state.
A local successful root can replace the Water beneath a surface runner. The
planner preserves that already-owned runner's resource port while still requiring
Water below a newly admitted runner. Without that distinction, the organism
strands finite nutrients behind its own hanging roots.

Moss uses a real surface Branch with a root-first acquisition order. The earlier
aerial-Root order could spend its small bootstrap packet extending horizontally
before acquiring the soil below, leaving a broad root line with almost no leaves.

## Authored landscape collection

The [colony start provider](../../../godot/scripts/megaflora002_colony_starts.gd)
uses the ordinary Workbench setup format. Every living placement is one cell;
all larger plants must grow natively.

| Start | Canvas | Initial rectangles | Initial living seeds | Main experiment |
|---|---:|---:|---:|---|
| Prehistoric understory | 2048×1024 | 130 | 61 | Sparse giant trees above fern and bamboo layers, grass clearings, bramble, moss and finite relief. |
| Overgrown cloister | 2048×1024 | 209 | 60 | Actual walls and timber lintels support climbing and hanging plants; finite humus pockets supply nutrients. |
| Wetland mosaic | 2048×1024 | 246 | 108 | Dense reed beds, open lily ponds, floating fern and wide wooded fern banks. |
| Shoreline kelp laboratory | 2048×1024 | 75 | 28 | Marginal growth, finite runoff and a fully filled submerged refusal control. |

The source recipe test checks deterministic construction, declared extents,
valid material IDs, single-cell seed placements, no actors or sources, and the
unchanged 32,768-rectangle ceiling. Its normalized exports are suitable for the
same native gallery tool used by the predecessor.

## Water and physical boundaries

Aquatic admission relocates an existing whole Water tuple to a nearby Empty
cell before occupying its old position. Quantity is conserved. A completely
filled neighborhood refuses expansion; these changes do not establish dense
fully submerged kelp growth. The shoreline start deliberately includes a filled
control, and the labels distinguish wet marginal growth from that limitation.

Lily and fern pads are stationary cellular structures, not floating rigidbodies.
Epiphytes attach to supported structure; they do not apply forces or consume their
hosts. Bounded holdfasts acquire only real adjacent nutrient-bearing humus. A
lintel carrying humus must lose that humus too before complete support removal
is established; removing surrounding Wood alone is a different experiment. Cutting a stem invalidates dependent tissue through the existing native
support rules. Coherent falling vegetation, branch rigidbodies, fluid reaction
forces and physical uprooting are not implemented by this lane.

## Development evidence and retained failures

The immutable predecessor `19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d` was rebuilt
with GCC 14.2.0, C++20, O2 and the actual native World. Its unchanged colony suite
passes 102 checks and reproduces its original native specimen captures.

The first source-keyed MEGAFLORA-002 development binary used native input key
`48be2dc71aabc13d9b52a267bc001367b2a9efc8a30675dcae81e10bbda9e9b1`.
This was a dirty integration snapshot, not clean-source release qualification.
It retained all predecessor colony controls, including exact Water quantity and
four-worker wet-growth continuation, and observed:

| Initial development observation | Result |
|---|---|
| Grass mass | 3,146 cells versus 1,696 in the predecessor fixture. |
| Bramble mass | 5,376 cells versus 1,952. |
| Reed stature | 88-cell aerial height versus 64. |
| Stream-fed kelp | 8,330 cells, 350-cell aerial height, and unchanged Water quantity 8,675,100. |
| Fern Bracken | 10,271 cells and 73-cell aerial height; four-worker physical-state equality and supported native continuation. |
| Bamboo Reed | 14,266 cells and 238-cell aerial height; the same worker and continuation checks. |
| New ground-family rest | Zero visits during a further 256 ticks after the 3,072-tick development window. |
| Water Lily failure | 50 cells and 19-cell span failed the new 24-cell span requirement. Debug readback found 367 retained credits stranded by root-induced loss of a runner port. The requirement remains unchanged. |
| Moss visual failure | Only four leaf cells above 677 roots. The numeric broad-colony test alone did not establish a leafy carpet. |

These failures drove the runner-port repair, moss acquisition correction and a
further visual pass on bamboo fans and vine canopy orientation. Final-source
qualification and final captures must identify their own source; the initial
results are not substituted for them.

The updated recipe-only Godot 4.7.2 run passes 2,279 checks. That run uses the
local source-built extension without the earlier import error, but the test itself
asserts recipe behavior only. It does not claim application graphics. The
principal mission owns source-matched extension, hosted Windows and full
graphical qualification.

A second development snapshot, native input key
`cd53a8ec16ad13e7c9894029ce7126c4e4d29fbad539e7418a3e207a9c2ab3c4`,
resolves the two observed failures: moss produces 814 leaf cells in the same
strip, and the lily reaches a 64-cell span with 82 foliage cells while retaining
exact Water quantity 650,250. The ground, surface/hanging, new ground-family
and vine-cut groups pass their retained assertions. Bracken and bamboo reach
10,979 and 18,304 cells respectively; each reaches zero scheduler visits in
the measured rest window, reproduces its one-worker physical state with four
workers, and continues exactly through supported native-state save/restore.
These remain development observations with binary/source manifests, not a
clean-source final qualification.

Visual review also identifies remaining weaknesses in that second snapshot:
wall vines are still narrow, and an epiphyte given only two food cells reaches
46 cells of hanging height. The next experiment supplies a bounded root
holdfast in actual finite humus and reduces allocation into completed leaves.
Its results must be measured before claiming larger hanging gardens.

## Native evidence ledger

The [retained gallery](images/megaflora002-colonies/native-colony-comparison.png)
contains exact predecessor/successor windows plus separately labelled late vine
maturation and root-survival controls. The
[new-family atlas](images/megaflora002-colonies/native-new-colonies.png) retains
complete native frames. Every original RGB frame is also available separately;
contact sheets only arrange and scale those frames.
[Provenance](images/megaflora002-colonies/provenance.json) records exact capture
and PNG hashes, source key, dimensions and durations. These are native
`World::copy_rgba` projections; the principal Workbench gallery is a separate
application-graphics gate.

The retained union6 source key is
`130afe91014bbce023ddd3051116fab9fd9445d6774fe8de2eb37f142b1677c6`. Its complete native colony suite passes **158 checks**.
The suite preserves finite accounting, exact Water quantity, dry-germination
and filled-pool refusal, maintained-cut dependency loss, and paid recovery
with retained roots versus an equal-food erased-root control. The new fern
and bamboo fixtures also observe four workers, match one-worker physical
state, replay supported native state, and settle to zero visits.

| Fixture / observation | Native canvas | Capture ticks | Living population | Aerial width × height | Maturity evidence |
|---|---:|---:|---:|---:|---|
| Meadow Grass | 256×256 | 1,280 | 3,545 | 254×61 | Zero visits in 256-tick rest window. |
| Bramble Shrub | 256×256 | 1,280 | 5,607 | 251×51 | Same. |
| Carpet Moss | 256×256 | 1,280 | 1,209 | 254×5 | Same; 844 actual leaf cells. |
| Marsh Reed / single wet crown | 256×256 | 1,024 | 688 | 9×88 | Paid culm; exact Water 255. |
| Floating Fern | 256×256 | 512 | 122 | 35×4 | Water-supported mat; exact Water 64,770. |
| Climbing Vine / comparison | 256×256 | 1,024 | 2,111 | 252×191 | Upper canopy is still developing. Width includes ground daughter shoots. |
| Climbing Vine / later maturity | 256×256 | 8,192 | 2,853 | 252×198 | Zero visits during the following 256 ticks. |
| Giant Kelp / finite streams | 512×512 | 2,048 | 8,826 | 342×350 | Exact Water 8,675,100; active fluid habitat, not a quiet-world claim. |
| Fern Bracken | 512×512 | 3,072 | 11,001 | 509×73 | Zero visits in 256-tick rest window. |
| Bamboo Reed | 512×512 | 3,072 | 18,616 | 506×221 | Same. |
| Water Lily | 512×512 | 2,048 | 244 | 84×6 | Exact Water 650,250. |
| Hanging Epiphyte / bare Wood and finite food | 512×512 | 2,048 | 458 | 38×52 | Host unchanged; maintained cut kills its dependent lower drape. |
| Hanging Epiphyte / finite humus | 512×512 | 3,072 | 2,229 | 50×132 | Zero visits in 256-tick rest window; 98 paid holdfast cells. |

These dimensions describe the declared fixtures, including native daughter
shoots, and are not guaranteed universal species dimensions. Substrate extent,
competing seeds and packet path length materially change the result. Dense
climbing canopies require a longer maturation window than a first tall stem.

The source now contains a further bounded long-curtain experiment: epiphyte
Stem phases alternate two paid substeps per developmental unit and request
eight-credit axial packets. It does not add state or fuel. Its final native
result must supersede the union6 rows above only after the new build passes.

Authored-start save/reopen preserves the seed recipe. Native state continuation
is a separate tested contract, and these checks do not establish exact live
continuation with Wave Flow enabled. Likewise, zero visits in these measured
botanical rest fixtures do not resolve the inherited wider Material Renaissance
94.31% sparse-rest result or change its 95% acceptance threshold.
