---
title: Megaflora landscape colonies and aquatic evidence
status: Current
document-kind: evidence
scope: MEGAFLORA-001 colony morphology, native damage/recovery and bounded wet growth
canonical-for: [megaflora-landscape-colonies]
last-reviewed: 2026-12-01
related-documents: [mission.md, woody-morphology.md, myco-soil-experiment.md]
---

# Landscape colonies: rooted fields and wet growth

**Draft/HOLD.** Seven new materials, IDs 173–179, extend the cellular World
alongside the unchanged Material Renaissance controls. The local
[native colony suite](../../../native/tests/test_megaflora_colonies.cpp) passes
**102 checks**, covering growth, rest, severing, recovery, exact Water,
four-worker participation and save/reload. These cloud-native observations
establish no owner physical Windows acceptance.

## Forms and finite cost

The [colony planner](../../../native/include/cybersand/megaflora_colonies.hpp)
returns at most four Moore-neighborhood buds. Existing cell bytes carry resource,
role, parent direction and phase; there are no plant objects or branch graphs.
The [common kernel](../../../native/src/world_megaflora.inc) pays for admission,
routes finite packets and owns support, inhibition, hazards and wakeups.
Root admission consumes finite PackedEarth, Ash or NanoWaste credit. NanoFeed
and debited NutrientVein packets are further finite inputs. Resource-bearing
blocked cells may sleep.

| ID / form | Retained structure | Local native specimen |
|---|---|---|
| 173 Meadow Grass | Rhizomes, staged blades and terminal accents | 1,696 cells; 253px aerial span; 42px aerial height; 356 roots |
| 174 Marsh Reed | Wet germination, rooted culms, pennants and catkins | 443 cells; 64px aerial height; dry control remains one seed |
| 175 Bramble Shrub | Multiple stems, arching branches and foliage | 1,952 cells; 248px aerial span; 158 branch and 995 foliage cells |
| 176 Climbing Vine | Attachment, climbing, short bridges and hanging tails | 974 cells; 191px aerial height on a real support |
| 177 Carpet Moss | Substrate-following creepers and shallow feeders | 679 cells, including 677 Root/creeper cells; at least 128px occupied span |
| 178 Giant Kelp | Wet stipes, alternating fronds and bounded dry transitions | Three stream-fed seeds yield 6,131 cells and 350px aerial height |
| 179 Floating Fern | Water-supported runners, raised fans and short roots | 45 cells over a 16px aerial span; dry control remains one seed |

These are fixture observations, not universal dimensions. Aerial bounds exclude
Root-role tissue, including much of moss's exposed creeping structure. Kelp's
extent covers three seeds. A single fern seed remains modest; wider mats need
distributed planting or finite additional resources.

Grass, shrub and moss record **zero native visits throughout a further
256-tick window** after 1,024 growth ticks. Finite potential is checked at
256-tick boundaries. Positive or zero resource is not a cell dormancy flag.

## Aquatic experiment and retained limitation

The original large kelp extended hundreds of pixels into dry air after starting
beside Water. That result was rejected. New fronds require wet contact. Stipe
phase permits at most two dry continuation steps before stopping; wet contact
resets that finite allowance. Existing child ports retain their actual born
role/phase when Water moves, preserving resource delivery.

An occupied Water target must move its whole tuple into a source-local Empty
cell before flora can occupy it. Kelp consumes no Water and creates no hidden
volume. A filled neighborhood without a vacancy refuses. This preserves the
predecessor's [non-consuming Water contract](../../systems/material-renaissance-living.md).
A Water-to-biomass law would need separately classified source/sink accounting
and persistence qualification; none is implemented here.

Actual native habitats distinguish the positive result from its limits:

- A completely filled control remains one living seed.
- A shallow edge yields a short shoot. The final regression gives 14 cells and
  a 5px aerial extent, rather than a tall airborne tree.
- An earlier porous Water-pore trellis yielded only a 49px aerial extent; most
  of its 655 living cells were roots. Its tall authored scaffold was rejected
  as evidence of tall plant growth.
- A finite overhead reservoir with three one-cell outlets supplies real falling
  Water. Three ordinary ground seeds grow **350px tall**, with **1,453 stems,
  1,623 branch cells and 1,809 foliage cells after 2,048 ticks**. Exact Water
  quantity is **8,675,100 before and after**.

![Actual native stream-fed kelp after 2048 ticks](images/flowing-water-kelp.png)

The reservoir is painted once. There is no emitter, timer, injected plant state
or parallel fluid model. The suite exports the exact recipe as
`finite-waterfall.rects`. The ordinary
[Workbench start](../../../godot/scripts/megaflora_starts.gd) adapts this to five
finite streams with shallow and filled controls. This demonstrates substantial
wet-grown kelp; it does not demonstrate a dense fully submerged forest.

## Damage and recovery boundaries

The vine climbs a 190px support. A three-row Glass barrier maintains a cut
across the World, preventing immediate reconnection. After 512 ticks no living
vine remains above it, while the lower colony survives. Dead upper timber can
remain as matter; this is not a rigid-body collapse claim.

Grass clipped through its original crown regrows 33px shoots from retained roots
under finite resource accounting. A matched control with every remaining root
erased stays at zero organisms after the same food placement.

The first reed attempt removed its whole crown and **did not recover**:
377 surviving cells comprised 376 roots and one anchor, with no stems. Focused
native readback confirmed a 96-credit anchor at `(128,196)` with no Empty Moore
neighbor. Two cells above held Water quantities 128 and 127; all other positions
contained tissue or the unchanged food pellet. Extra resource could not provide
a displacement vacancy.

That refusal remains a qualification limit. The successful reed fixture prunes
above its wet crown and regrows a 64px culm. Its complete crown/root-erasure
control remains dead. These are distinct observations: grass root recovery,
reed crown recovery, and complete organism loss.

## Determinism and input identity

The waterfall uses ordinary Current/FreeMass Worlds with one and four configured
workers; **four workers actually participate**. Their full physical hashes match
after 2,048 ticks, with exact Water in both. A **1,779,930-byte** native save
restores and matches the source World's physical hash after another **128 ticks**.
No new Wave/Pressure persistence claim is made.

The local harness uses GCC 14.2.0, C++20, `-O2 -Wall -Wextra -Wpedantic`. Its
shared World was rebuilt from frozen inputs; three unchanged supporting objects
came from hosted `705a3151e6364382cfce2499012caa6cf8fdbc54`. This mixed-object
local result remains separate from clean hosted qualification of the PR head.
The following SHA-256 values identify the bytes used in that local run:

| Input | SHA-256 |
|---|---|
| Colony test | `260f4ec9fb7bb9045059836488c88a52da0e78a0f331024109297cedfd076e6f` |
| Colony planner | `ed561c221bbeb0773adf618333620b81b61c6fdea5463887074ce8971fc99153` |
| Common growth kernel | `1507b42b0895e0e016a3553f2f2457a4da89112d819b0e054f9c4e2823f07a1d` |
| World implementation | `8852947a8894a3df5c09807229a45bdf03e7d2c6ee46bee33641c6538c1cdcb6` |
| Common morphology header | `2e6ead9d3e929c9b68c72321af65fd7e8a26d397d912c68f11ea4e8d523dad33` |
| Final World object | `03bfb822472b53eba4efa292d4034706ca8e3aa3bc3f2c8669ee7f620db6b60f` |
| Material rules object | `079add041774af510b6a80ff4b2a0c879c67fa1dd71d4db0e5379763fb91a9d4` |
| Scheduler geometry object | `a7001157794173d39633baabdad160bf3f7233b1013a9169ac39d8d9a1715fa6` |
| Settled discovery object | `ae93ade3d274f7221b08d847de4e0a67ba3b16440d545750db036330b6e04ab0` |

## Capture and authoring scope

Ignored local evidence lives in `build/megaflora-local/colonies-final`: final log,
input receipt, initial refusal log, exact waterfall recipe and lossless PNGs.
Earlier temporary exploratory files were lost in an executor restart; the
accepted final suite and captures were regenerated afterward.

The [qualifier](../../../tools/megaflora/qualify.py) retains these same meaningful
native captures in its `test_megaflora_colonies` artifact directory:

- `ground-173.png`, `ground-175.png`, `ground-177.png`: field, shrub and creeper.
- `wet-reed.png` / `dry-reed.png` and `wet-fern.png` / `dry-fern.png`:
  environmental positive and negative controls.
- `vine-before-cut.png` / `vine-after-cut.png`: maintained severing.
- `grass-recovered.png` / `grass-roots-erased.png` and the corresponding
  `reed-` pair: surviving lineage versus complete erasure.
- `kelp-waterfall-before.png` / `kelp-waterfall-mature.png`,
  `kelp-shallow-control.png` and `kelp-full-control.png`: actual wet growth
  beside explicit limits.

These are native RGBA captures, not Godot frames or owner physical evidence.
The separate app gate exercises native endpoints, palette/help, one-cell paint,
Undo/Redo, authored Save/Reopen and ten ordinary seed starts. Updated woodland
and forest use continuous stepped finite terrain. App captures target 1,024
and 4,096 ticks respectively; kelp and fungal scenes use 2,048 and others 512.
Longer observation reveals native growth without prepainting mature tissue or
changing the simulation cadence.
