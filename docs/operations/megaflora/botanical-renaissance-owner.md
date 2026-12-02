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

## Opening the evaluator

Extract the entire ZIP into a writable folder and run **Open Workbench.cmd**.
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
