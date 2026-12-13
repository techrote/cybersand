---
title: Botanical Renaissance expedition
status: Current
document-kind: guide
scope: MEGAFLORA-002 integrated morphology, authored landscapes and Draft/HOLD qualification boundaries
canonical-for: [megaflora002-mission]
last-reviewed: 2026-12-02
related-documents: [mission.md, botanical-renaissance-atlas.md, botanical-renaissance-woody.md, botanical-renaissance-colonies.md, botanical-renaissance-fungi.md, botanical-renaissance-owner.md, botanical-renaissance-performance.md]
---

# Botanical Renaissance — MEGAFLORA-002

## Disposition and evidence routes

**Draft/HOLD.** This expedition implements a second generation of cellular
vegetation: substantial trunks, larger crowns, dense understory, hanging
curtains, filled fungal organs and twelve additional botanical families.
The [unified morphology atlas](botanical-renaissance-atlas.md) records all
31 species with full native frames, measured extents, development windows,
comparisons and source receipts. Its [machine-readable companion](botanical-renaissance-atlas.json)
keeps measurements and their qualifications together.
The [visual gallery](botanical-renaissance-gallery.md) provides seven contact
sheets. The [six-scene owner tour](botanical-renaissance-owner.md#six-scene-exploration-tour)
connects retained growth stages to ordinary Workbench controls.

The reproducible predecessor is
[`19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d`](https://github.com/techrote/cybersand/commit/19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d),
recorded by [MEGAFLORA-001 #827](https://github.com/techrote/cybersand/pull/827).
The branch incorporates compatible [convergence preflight #843](https://github.com/techrote/cybersand/pull/843)
and accepted main `7b991938` before botanical changes. Earlier mission records
retain their original source scope. This document does not claim final hosted
qualification, physical Windows acceptance, a merge or production promotion.

## Implementation

Original botanical IDs 167–185 remain. Append-only IDs 186–197 add Giant
Redwood, Banyan Tree, Weeping Willow, Umbrella Acacia, Fern Bracken, Bamboo Reed,
Water Lily, Hanging Epiphyte, Shelf Fungus, Puffball Colony, Spiral Coral and
Living Lattice. The catalogue has 198 allocated slots, preserving all 186
predecessor descriptor rows and reserved invalid ID 10.

PrecisionStorage remains **eight bytes per cell**, with **zero additional
persistent bytes and no per-organism sidecar**. The existing 16-bit `state_a`
carrier separates finite nutrient credit in its low byte from bounded
development in its high byte. `state_b` retains tissue role, direct-parent
direction and phase. Current physical snapshots retain the complete register;
flora admission preserves development while unrelated materials retain their
existing limits. Older snapshots are not promised identical future growth
under the changed developmental law.

All families use the radius-one Megaflora kernel with at most four local
proposals. Shared primitives cover directional leaders, taper, lateral sleeves,
branch initiation, terminal expansion, root establishment and finite organ
phases. Every constructed cell incurs its ordinary resource charge. Intake,
debit and direct-child relay use only nutrient bits: development is never food.
A planner's transient `max_packet` bounds useful downstream demand within the
existing 16-credit transport ceiling, reducing nutrients stranded in tiny
finished organs without changing persistent storage.

Canopy development required two bounded transport repairs. Active wood can
differentiate its own terminal cambium or foliage where permitted, without
replacing a direct parent or another species. Exact owned child ports retain
their actual role, phase and development after differentiation. These ports
relay existing credit; they do not create foreign tissue, add extra neighbors
or reset terminal growth. The [woody mechanism guide](botanical-renaissance-woody.md)
records failed intermediates and focused ownership controls.

## Observed anatomical results

These are observed specimens, not guaranteed dimensions. Resources, space and
competition influence every result. Woody widths include roots; colony and
fungal spans exclude roots and may contain multiple shoots. The atlas retains
complete fixture dimensions and root counts.

| Specimen | Native ticks | Living cells | Observed result |
| --- | ---: | ---: | --- |
| Broad Oak | 32,768 | 18,799 | 249-cell aerial height; 21-cell central bole sample |
| Giant Redwood | 32,768 | 58,323 | 744-cell aerial height; 31-cell central bole sample |
| Banyan Tree | 32,768 | 36,214 | 244-cell living width, prop shafts and 8,459 root cells |
| Hanging Epiphyte | 3,072 | 2,774 | Finite-humus curtain spanning 50×262 cells |
| Myco Network | 4,096 | 21,846 | 498×174 aerial colony with substantial fruiting organs |
| Tower Fungus | 4,096 | 6,236 | 340-cell aerial height and a filled cap |

All ten final woody specimens report zero visited cells and active blocks.
All ten fungal fixtures report zero visits over their final 64 ticks. Several
colonies demonstrate a separate 256-tick rest window. Rest does not prove
complete developmental funding: Spire retains 167 unfunded leaf fronts,
Redwood 21 and Banyan 17. Flowing aquatic fixtures remain active and are
labelled accordingly.

Equal-window predecessor contact sheets are separate from longer mature
captures. Three equal-resource Oak placements produce distinct translated
silhouettes; colony and fungal galleries also retain deterministic positional
variation. Regular branch spacing, forked Willow crowns and underfunded upper
leaders remain visible. The [landscape botany](botanical-renaissance-colonies.md)
and [fungal development](botanical-renaissance-fungi.md) guides retain broader
mechanical and visual evidence.

## Seed-authored landscapes and ordinary authoring

The original ten demonstrations remain. Thirteen additional Workbench starts
cover Redwood Forest, Giant Tree Sanctuary, Temperate Woodland, Tropical
Megaforest, Prehistoric Understory, Overgrown Cloister, wetlands, shoreline
kelp, Fungal Undercity, Alien Biosphere, Lantern Grotto, Botanical Megatransect
and Recovery Nursery. Every living placement is a one-cell seed. Terrain,
finite soil, food, support and Water are authored; native processes construct
the vegetation. There are no painted finished crowns or free growth emitters.

Exact recipe replays produce 356,869 living cells in Redwood Forest at 32,768
ticks, 121,750 in Sanctuary, 105,624 in Temperate Woodland and 238,129 in
Tropical Megaforest. Fungal Undercity reaches 166,479. Their retained final
samples rest. Prehistoric Understory remains active at 16,384 ticks. These
native landscape renders are distinct from actual application screenshots.

The exact [8192×1024 native megatransect](images/megaflora002-principal/README.md)
reaches 354,445 botanical cells at 16,384 ticks, preserving Water quantity
19,702,320 at all seven recorded checkpoints. Its final 178 active blocks
make continuing work explicit. The recovery nursery reaches 50,250 cells at
8,192 ticks and also remains active; its capture records establishment without
injected damage. Complete local Workbench growth windows have been captured
for all thirteen scenes across separately identified development runs.

The ordinary Materials Lab route selects each scene's botanical material and
one-cell brush. Real Setup validation exposed legacy start-file fields that
differ from editor selection; providers now preserve that contract. Woody
authoring qualification records 42 actual native-policy validation, named
save/reopen and negative-control checks. This proves **authored-start
persistence**, not live-state continuation. Wide actor-free starts admit up to
8192 cells per side within an 8,388,608-cell area budget; the 32,768-rectangle
cap remains. The [owner guide](botanical-renaissance-owner.md) documents narrower
ancillary tool limits and habitat controls.

## Ecology, damage and computational limits

Plants compete for finite substrate and space. Early shared-ground woodland
experiments starved or obstructed trees; revised hummocks and
clearance improve composition without bypassing competitors. Roots, props,
climbers and deadwood fungi use local support and resource relationships.
Shelf Fungus qualifies consuming deadwood; live-tree parasitism is not claimed.

Water-dependent growth preserves complete displaced fluid tuples and exact
Water quantity. Fully filled neighborhoods can refuse growth. Dense, fully
submerged kelp remains unqualified; stream-fed captures retain their unusual
fluid activity rather than inventing Water or presenting them as quiet pools.

Structural loss invalidates dependent tissue locally. Severed crowns die;
remaining rooted tissue can survive and support separately funded local
regrowth. In the retained unprotected Oak experiment, four finite Fire parcels
kill the entire organism. Acid removes substantial foliage while roots survive.
A separately authored protected reserve is a different exposure, not a
reinterpretation of that mortality. Felling, branch rigidbodies, physical
crushing and uprooting remain future interfaces rather than implemented
physical acceptance claims.

## Qualification and remaining HOLD

The [qualification and delivery ledger](botanical-renaissance-qualification.md) separates completed native checks, all thirteen local application scenes, current hosted jobs and owner-only acceptance.

Final native lane logs record **271 woody, 158 colony and 7,901 fungal checks**,
with additional planner, compact-state, worker-parity and continuation probes.
Image manifests preserve input key `08b37ec1a5de6062`; the atlas binds the four
biological headers and growth kernel to protected checkpoint `3c5e95ca` and
later admission checkpoint `f15bf6dd`. These development captures are not
retroactively relabelled as clean release qualification.

Local Godot 4.7.2 software-rendered development, pinned hosted Linux/Windows
execution and physical owner evaluation are separate evidence classes. The
delivery workflow requires current-source native and graphical results plus
fresh extracted-package execution. Completion must be read from the exact
candidate's receipts; this mission summary does not predict success.

The final Actions observation on 2026-12-02 at 07:11 UTC records the pinned
`e098bbf6` Linux graphical campaign as passed and the Windows graphical/evaluator
job as failed. Windows passed its initial native/current-scene tests and three
botanical landscapes. Tropical Megaforest reached 3,702 of 4,096 native ticks
in 600.189898 seconds and exceeded its unchanged 600-second scene watchdog;
the remaining nine landscapes were not reached. The 198-slot presentation,
portable assembly and fresh-extraction stages were skipped. No hosted-qualified
owner ZIP was produced. The [Windows evidence](evidence/hosted-candidate-e098/windows/README.md)
retains the original failure receipts and the observed job and artifact
identities, separately from the successful native MSVC regression job.

Controlled performance separates active growth from mature rest, verifies
compiler and apparatus equivalence, and retains unsuccessful windows.
Concurrent gallery timings are not benchmark gains. The inherited
**94.3084% sparse-rest result remains below the unchanged 95% criterion**.
The [registered performance report](botanical-renaissance-performance.md)
retains three additional campaigns. Candidate `e098bbf6` passes its registered
numeric and identity gates on its Intel runner, while the preceding
`edb56fd8` campaign records a 93.3524% active-liquid result on an AMD runner
using the same benchmark binary. That cross-run difference remains unresolved;
the passing campaign does not erase either negative observation.
All three separate botanical cost campaigns fail their full requirements.
The current-source 8192×1024 forest completes with two and four workers, but
exceeds its unchanged native-time budget with one worker. Historical successor
cut cases refuse before pre-cut rest. The performance guide retains both
completed and incomplete windows with their populations and active/rest costs.
Exact live-state continuation with **Wave Flow remains unqualified**. Neither
botanical dormancy nor hosted compilation resolves these limits or substitutes
for physical Windows acceptance.
