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

The final Godot 4.7.2 recipe and setup-admission run passes **2,292 checks** with
the real `CyberDemoBridge` default liquid policy and `Setup.validate()` for all
four starts. The [validation receipt](images/megaflora002-colonies/workbench-setup-validation.json)
records the provider, test and local extension hashes. A discovered admission
failure required normalizing the legacy setup envelope to material 2 and brush
2; the scene descriptors still select their botanical material and one-cell
brush. All four normalized rectangle streams remain byte-identical to the
captured landscapes. This checks actual native-policy admission and recipe
behavior, without claiming application graphics. The principal mission owns
source-matched extension, hosted Windows and full graphical qualification.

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
46 cells of hanging height. Those observations led to a bounded root holdfast in actual finite humus,
smaller resource packets for completed leaves, and a longer finite Stem cadence.
The following ledger reports the resulting qualified hanging garden.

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

The retained final development source key is
`08b37ec1a5de606252455526256fc2051bd16cd957aee48f0918363409a33139`. Its complete native colony suite passes **158 checks**.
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
| Hanging Epiphyte / bare Wood and finite food | 512×512 | 2,048 | 444 | 40×58 | Host unchanged; maintained cut kills its dependent lower drape. |
| Hanging Epiphyte / finite humus | 512×512 | 3,072 | 2,774 | 50×262 | Zero visits in 256-tick rest window; 98 paid holdfast cells. |

These dimensions describe the declared fixtures, including native daughter
shoots, and are not guaranteed universal species dimensions. Substrate extent,
competing seeds and packet path length materially change the result. Dense
climbing canopies require a longer maturation window than a first tall stem.

The qualified long-curtain development uses two paid Stem substeps per finite
developmental unit and eight-credit axial packets. The phase bit records the
substep; it adds neither state storage nor fuel. The real humus fixture now
produces 2,184 foliage cells and 262 cells of hanging extent. Its strengthened
regression requires at least 2,048 living cells, 1,000 leaf cells, 192–400 cells
of height, finite nutrient potential and zero visits in the measured rest window.

Authored-start save/reopen preserves the seed recipe. Native state continuation
is a separate tested contract, and these checks do not establish exact live
continuation with Wave Flow enabled. Likewise, zero visits in these measured
botanical rest fixtures do not resolve the inherited wider Material Renaissance
94.31% sparse-rest result or change its 95% acceptance threshold.

## Final landscape and variation captures

The [landscape overview](images/megaflora002-colonies/habitats/overview.png)
arranges four complete native frames. Each original 2048×1024 frame, authored
rectangle recipe, exact source manifest, capture log and pixel hash is retained
beside the [landscape ledger](images/megaflora002-colonies/habitats/ledger.json).
These captures use the same final native input key as the specimen ledger above.

| Authored landscape | Duration | Living cells | Last native visits / active blocks | Visits in final quarter | Water quantity, start = finish |
|---|---:|---:|---:|---:|---:|
| Prehistoric understory | 16,384 ticks | 119,403 | 37,002 / 86 | 150,335,541 | 0 |
| Overgrown cloister | 8,192 ticks | 113,656 | 0 / 0 | 0 | 0 |
| Wetland mosaic | 8,192 ticks | 67,370 | 0 / 0 | 0 | 10,745,190 |
| Shoreline kelp laboratory | 8,192 ticks | 26,480 | 52,341 / 63 | 113,409,722 | 45,424,680 |

All four runs observed four workers. The understory is still active at the end
of this window and is **not maturity-qualified by that capture**. The shoreline
contains active finite fluid streams; its activity is not a botanical rest
measurement. The cloister and wetland are quiet across their entire final
quarter. Capture timings are explicitly marked concurrent development results;
they do not replace the principal controlled performance comparison.

The [variation contact sheet](images/megaflora002-colonies/variation/overview.png)
shows four seed locations per species under equal finite habitat and food
conditions. Full 1024×512 frames and normalized recipes are retained with the
[variation ledger](images/megaflora002-colonies/variation/ledger.json). Crops and
nearest-neighbor magnification are declared in the contact-sheet metadata.

| Equal-resource variation world | Duration | Living cells | Last visits / active blocks | Final-quarter visits |
|---|---:|---:|---:|---:|
| Four Fern Bracken starts | 4,096 ticks | 15,283 | 0 / 0 | 0 |
| Four Bamboo Reed starts | 4,096 ticks | 26,272 | 0 / 0 | 0 |
| Four Water Lily starts | 4,096 ticks | 835 | 0 / 0 | 0 |
| Four Hanging Epiphyte starts | 8,192 ticks | 14,449 | 0 / 0 | 0 |

The Lily world retains exactly 1,150,560 Water units. These are one-worker
visual experiments; the separate native suite provides worker comparison and
continuation assertions.

A [rejected epiphyte authoring control](images/megaflora002-colonies/variation-negative/ledger.json)
is also retained. Its humus pocket replaced the entire thickness of its Wood
beam. That world finished with 180 holdfast cells and 7,535 total living cells.
Retaining a two-cell Wood ceiling, with unchanged finite humus and no added
food, produced 524 holdfast cells and 14,449 living cells. This demonstrates why
structural support around the root pocket matters. The four Workbench habitats
already retain supporting Wood above their pockets; their frozen recipes were
not changed by this diagnostic correction.

The [principal native atlas](images/megaflora002-principal/README.md) adds the
exact 8192×1024 megatransect at 16,384 ticks and 1024×512 recovery nursery at
8,192 ticks. They contain 354,445 and 50,250 botanical cells respectively,
retain exact Water at every capture checkpoint, and both remain active at
the end of those windows. Their separate fresh-source ledger preserves the
short competitive Oak, sparse upper giant-tree leaders and other visual
limitations as observed.

## Reproduction and use

The [actual Workbench gallery](images/megaflora002-colonies/workbench/README.md)
retains six full-resolution screenshots, source/runtime receipts and native
publication witnesses for the understory, wetland and shoreline starts.
The local Linux / Godot 4.7.2 software-rendered run passes 789 checks and
completes the full 2,048-tick Play target for each scene. It is separate from
the longer native captures above and from the pinned hosted qualification.
The young woody crowns and artificial retained stream columns remain visible
in that evidence; no mature-canopy or natural submerged-forest claim follows
from an application screenshot alone.

Use the ordinary Development Workbench Materials Lab scene selector for the
four named starts. Their selected material and one-cell brush are already set.
For a fresh hand-painted terrestrial experiment, provide a finite soil bed,
paint a seed immediately above it, and allow native ticks. Fern and bamboo
colonies need room for lateral roots and daughter shoots. Plant a vine beside
real support. Place an epiphyte below a supported lintel with a small real humus
pocket, or beside living woody structural tissue with finite food. Lily and
floating fern seeds belong on an actual free Water surface.

Treat the first 1,024 ticks as an early view for larger colonies. Bracken,
bamboo and the measured humus drape reach their declared specimen windows at
3,072 ticks; a long wall vine fills its upper canopy by the separately measured
8,192-tick window. Finite substrate, competing seeds and root-path geometry can
change those outcomes. Increasing a displayed tick counter does not create
nutrients or overcome a blocked water-admission neighborhood.

The capture helpers use Python 3 and Pillow plus the real native gallery binary:

```sh
python3 tools/megaflora002/colony_variation.py build/colony-variation-starts
python3 tools/megaflora002/capture_colony_landscapes.py \
  --gallery build/megaflora002-objects/megaflora_gallery \
  --inputs build/megaflora002-objects/megaflora_gallery.inputs.json \
  --recipes build/colony-variation-starts --kind variants \
  --output build/colony-variation-captures --workers 1
```

`colony_gallery.py` accepts original PPM captures or verified PNG replacements.
For consolidated sources, pass `--compaction-receipt` with the lossless receipt.
A PNG must match both the recorded PNG hash and RGB pixel hash; the resulting
provenance preserves the original PPM hash and names its actual source format.
An altered pixel receipt is refused. No environment-specific output path is
required by the helper.
