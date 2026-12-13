---
title: Botanical Renaissance owner evaluation
status: Current
document-kind: guide
scope: MEGAFLORA-002 Draft/HOLD portable evaluator
canonical-for: [megaflora002-owner-evaluation]
last-reviewed: 2026-12-02
related-documents:
  - botanical-renaissance-mission.md
  - botanical-renaissance-woody.md
  - botanical-renaissance-colonies.md
  - botanical-renaissance-fungi.md
---

# Botanical Renaissance owner evaluation

This candidate remains **Draft/HOLD**. Automated Linux and Windows execution,
native simulation qualification, performance acceptance and your physical
Windows acceptance are separate outcomes. Read the evidence associated with the
specific candidate source before treating any outcome as established.
See the [qualification and delivery ledger](botanical-renaissance-qualification.md) for the current candidate and its completed, failed and outstanding checks.

**No portable evaluator ZIP was produced by the current hosted run.** For
candidate `e098bbf679189432328120f0b064029af3fe7bc0`, the
[Windows landscape stage](evidence/hosted-candidate-e098/windows/README.md)
failed after Tropical Megaforest reached 3,702 of its 4,096 ticks and the
unchanged 600-second scene watchdog expired. Three earlier landscapes completed; the
remaining nine were not reached. Initial native and graphical current-scene
tests passed, but the Windows 198-slot renderer check, evaluator build, three
fresh-extraction checks and ZIP upload were skipped. The later pre-closure
source/documentation head `867b31fc` is separate from that executed candidate.
The exploration guidance below remains useful for the Workbench and a future
evaluator; it does not assert a completed delivery.

## Opening the evaluator

Once an evaluator ZIP has passed its hosted delivery checks, extract the entire
archive into a writable folder and run **Open Workbench.cmd**.
The first launch imports the project. Keep the source and dependencies together;
the package supplies the engine, native extension and authoring dependencies.
Open **Materials Lab → Current scene → Demonstration scene**, then choose an entry
beginning **Botanical Renaissance**. Loading replaces the current canvas.

The thirteen environments are Ancient Redwood Forest, Giant Tree Sanctuary,
Temperate Woodland, Tropical Megaforest, Prehistoric Understory, Overgrown Cloister,
Wetland Mosaic, Shoreline Kelp Laboratory, Fungal Undercity, Alien Biosphere,
Lantern Grotto, Botanical Megatransect and Recovery Nursery. All start with native
one-cell seeds, finite substrates, terrain and water. Their final organisms are
grown by the simulation.

## Growing and inspecting

Play or single-step to grow the start. Pause, pan and zoom to inspect trunks,
branch junctions, leaf clusters, roots and fungal caps. Thousands of native ticks
can be needed to reach a recognisable crown; some monumental specimens take
tens of thousands to finish funded growth and become dormant. Elapsed wall time
depends on the habitat, active fluids, machine and worker configuration.

PAINT exposes thirty-one botanical species. The material inspector supplies a
**Try / Watch / Limit** recipe for each. Start soil-rooted organisms immediately
above fertile soil and include finite Nutrient Veins or suitable organic deposits
when experimenting with large plants. Hanging epiphytes need overhead support
and reachable finite feed; a bare host supplies support rather than free energy.
Water-dependent species require real water, and a completely packed pool may
refuse growth when no legal displacement destination exists.

Use smaller starts for close comparison before the 8192-cell megatransect. The
shoreline kelp environment deliberately retains moving water; fluid work must
not be reported as dormant botanical work. Dense fast-growing neighbors can
occupy space before slower trees establish. Clear a local planting pocket to
compare this competition without changing the species' resource laws.

## Six-scene exploration tour

Choose these six environments through **Materials Lab → Current scene →
Demonstration scene**. For each, use **Play**, then **Pause** to pan and zoom;
single-step when you want to inspect a small local change. Loading the next
environment replaces the canvas with its authored start.

The Workbench column gives the completed Play target and the actual paused
screenshot tick. These are the retained [local application observations](evidence/application-scene-audit/application-qualification.md),
with their own source and runtime identities. The longer native sequences are
separate replays of the authored starts, available as gallery images; selecting
a scene in the Workbench still starts with seeds. All six native sequences
retain frames at **0, 64, 256 and 1,024 ticks**; the table lists their later
frames. Elapsed time depends on your hardware, worker configuration and the
amount of active growth or fluid work.

| Environment | Native canvas | Verified Workbench target → paused frame | Later native frames | What to inspect |
| --- | ---: | ---: | --- | --- |
| [Giant Tree Sanctuary](images/megaflora002-principal/workbench/megaflora002-tree-sanctuary.png) | 1024×1024 | 4,096 → 4,097 ticks | 4,096; 8,192; 16,384; [32,768](images/megaflora002-woody/landscapes/tree-sanctuary/tick-32768.png) | Follow a substantial lower trunk through its reinforced junctions into the crown. Compare the filled lower branches with the still sparse upper leaders. |
| [Prehistoric Understory](images/megaflora002-colonies/workbench/frames/megaflora002-prehistoric-understory.png) | 2048×1024 | 2,048 → 2,050 ticks | [16,384](images/megaflora002-colonies/habitats/understory/tick-16384.png) | Compare low fern fronds, taller bamboo canes and tree growth above the same finite terrain. Look for places where the understory occupies space before a slower tree fills its crown. |
| [Overgrown Cloister](images/megaflora002-principal/workbench/megaflora002-overgrown-cloister.png) | 2048×1024 | 2,048 → 2,052 ticks | [8,192](images/megaflora002-colonies/habitats/cloister/tick-8192.png) | Trace climbing stems along actual walls, then inspect the hanging fans below humus-bearing lintels. The support and the nearby finite food perform different jobs. |
| [Wetland Mosaic](images/megaflora002-colonies/workbench/frames/megaflora002-wetland-mosaic.png) | 2048×1024 | 2,048 → 2,049 ticks | [8,192](images/megaflora002-colonies/habitats/wetland/tick-8192.png) | Inspect the transition from rooted reed beds and wooded banks to lily pads and fern mats at open Water surfaces. The pads are stationary cellular growth, not drifting bodies. |
| [Fungal Undercity](images/megaflora002-fungal/application/megaflora002-fungal-undercity.png) | 2048×1024 | 2,048 → 2,049 ticks | [8,192](images/megaflora002-fungal/landscapes/fungal-undercity/native-tick-8192.png) | Compare cap widths, thick stalks and overlapping fruiting bodies across the cavern levels. Follow their connections into the finite substrate. |
| [Alien Biosphere](images/megaflora002-fungal/application/megaflora002-alien-biosphere.png) | 2048×1024 | 2,048 → 2,049 ticks | [8,192](images/megaflora002-fungal/landscapes/alien-biosphere/native-tick-8192.png) | Compare the different organ structures: filled prism bodies, porous lattices, hanging lanterns and coral forms. Occupied space and finite resources still constrain the exotic shapes. |

These are growth-stage reference points, not universal maturity deadlines.
The native Understory remains active at 16,384 ticks; the Sanctuary has a quiet
final tick but activity earlier in its final measured quarter.

For aquatic experiments, leave real Water and nearby Empty space available for
conserved displacement. A fully packed neighborhood can refuse expansion. The
separate **Shoreline Kelp Laboratory** exposes wet-front growth, finite runoff
and a filled-pool refusal control; its retained water columns do not establish
a natural, densely submerged kelp forest. Use the Wetland Mosaic first for the
clearer surface and shoreline relationships.

## Wide-canvas limits

The Botanical Megatransect uses the bounded wide Workbench route: each side is
at most 8192 cells, and the whole canvas is at most 8,388,608 cells. The ordinary
32768 starting-rectangle limit and 262144-cell paint-operation budget remain in
force. Seed painting, authored-start saving and native growth use this route.
An 8192-by-8192 canvas is deliberately refused.

Some adjacent tools still support smaller canvases. Connected Fill, material
baseline export/Flatten, actor authoring, ambient controllers, Strata and
experimental retained authoring patches retain their previous extent limits.
Use the smaller botanical environments for those features; the wide transect
is an actor-free botanical exploration canvas. These limits are separate from
pan, zoom, seed growth and ordinary authored-start save/reopen.

## Damage and recovery

After growth, erase a narrow branch connection or root pocket and resume Play.
Detached tissue loses its local structural support. Surviving attached growth
can spend remaining local resources on repair. Damage survival, retained support
and new paid regrowth are distinct observations. Fire can kill the entire plant;
acid can remove substantial canopy while a separate root system survives.
Do not assume regeneration after complete root destruction or nutrient exhaustion.

The Recovery Nursery provides intact soil, an ash-covered clearing and deadwood
colonisation bays for controlled edits. Restore the authored start between
comparisons. Tree felling, falling rigid branches, physical crushing and uprooting
through ObjectShard or Rapier are not implemented botanical behaviours.

## Persistence and reporting

Save Setup and reopen preserve the **authored start**. This mission does not claim
exact live-state continuation with Wave Flow enabled. Native continuation tests
cover their declared supported execution conditions, not every Workbench mode.

For each observation, retain the candidate source SHA, scene, worker count, tick,
edit and before/after captures. Report launch and import failures, rendering
artifacts, stalls, lost edits, unsupported growth or unexplained water changes.
Physical Windows acceptance remains with you. Do not merge, publish the runtime
or mark the experiment Ready based solely on hosted evidence.
