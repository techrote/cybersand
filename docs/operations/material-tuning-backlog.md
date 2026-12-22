---
title: Material interaction tuning backlog
status: Planned
document-kind: guide
scope: Ranked candidates for a later material interaction rework, each tied to an atlas pocket, a measured number and its source rule; no native change is made or authorized here
canonical-for: [material-interaction-tuning-backlog]
last-reviewed: 2026-12-22
related-documents: [reaction-atlas.md, material-mechanism-authoring.md, material-liveness-investigation.md, ../systems/materials-and-rule-kernels.md, ../architecture/material-authoring-catalogue-plan.md]
---

# Material interaction tuning backlog

> The [reaction quality pass](reaction-quality.md#what-happened-to-each-of-the-twelve-backlog-entries)
> gives the outcome of all twelve entries on local branch `claude/reaction-quality22`.
> This page keeps the Hold21 measurements it started from.

## What is this backlog for?

These are candidates for a later rework of material interactions. The owner asked
that the Reaction Atlas prepare for it. Each entry names the pocket that shows the
behaviour, so a change can be judged with `atlas.py check` before and after. The
order is by expected effect on play, and is a recommendation. Nothing here is
approved for implementation.

## Which interaction problems should be tuned first?

| Rank | Problem | Measured in the atlas | Source | Direction to test |
| --- | --- | --- | --- | --- |
| 1 | Water does not start contact rules in default Workbench | W13, W14, W15, W18, W19, W20, W21, W23, W26: 0 cells changed in 1,200 ticks; all nine work with Wave Flow off | Wave Flow Water is moved by its own solver and skips the pair-reaction step | Let wet cells offer contact reactions, or let the solid side start them |
| 2 | Wood hardly burns | S03A: 96 wood cells under a full bed of 576 fire cells lose 25. S03E: a beam lit at one end loses 9 of 192 | Fire samples one neighbour about every 120 ticks and lives 240; wood flames live 32 (`kWoodFireLifetime`) and appear only in an empty neighbour | Longer wood flames, or let burning wood light touching wood |
| 3 | Lava keeps wood and coal glowing forever | S03D, S06D and S12A: glowing for 2,400 ticks, 0 cells lost. S04: the twenty burnable solids lose 0 to 8 of 264 | The `ignite` helper raises the burn count back to at least 64 at each lava contact | Light only cells that are not already burning |
| 4 | Metal carries charge about four cells | S09A: 4 cells make steam. S09C: 16 cells make none | The Metal kernel passes on half its charge per cell | Lower loss per cell; keep wrought-iron 50 dead |
| 5 | Small plants die while waiting | L05B, L05G, L06B, L06C, L07B, L10B: all energy gone in about 400 ticks, 0 cells grown | The LivingPlant kernel spends budget on every blocked attempt | Spend only on growth, as megaflora and edge-weaver do |
| 6 | Self-sealing crusts end many contact reactions after one layer | W24 brine 24 on bare-iron 117, H07 lava 8 on adobe-brick 102, H09 lava 8 on raw-clay 103, S21A oil 16 on aerogel 137 | The product does not let the reactant through | Decide case by case; the crust is useful for channels |
| 7 | Magnesium-plate 115 burns only where a flame sits | A one-cell plate over loose flames opened at 2 of 6 positions; packed powder against it opened it at 10 of 10 | Rule at 96 of 256 per sampled contact; burning plate does not spread sideways | Let a lit plate light its neighbours |
| 8 | Molten-glass 36 in a pool never cools | S11B: 672 cells, no change in 2,400 ticks. S11A: single drops set at tick 720 | Neighbouring hot cells keep each other hot | See the [liveness investigation](material-liveness-investigation.md), which owns this case |
| 9 | Bloomboing 158 gives flowers no benefit | L13A: 298 climber cells with bloomboings on sand, 400 without | It takes 8 energy units and drops a separate spore | Return some energy to the flower it visits |
| 10 | A long nutrient-vein 166 starves its end | M11A: 40 cells feed 105 branchite cells. M11E: 107 cells feed 25 | Energy spreads out along the vein | Directional flow towards need |
| 11 | Repair-gel 144 needs exactly facing sides | M10A closes a 1-wide crack in 8 ticks. M10C, 3 wide, turns 17 of 210 cells | The two-anchor test | Accept anchors two cells away |
| 12 | Grey-goo 149 fades quickly | M12A: 3 cells of goo remove 22 wood cells and are gone by tick 100 | Energy halves at each copy and falls with time | Set the wanted reach first, then the energy |

## Which existing behaviours should a rework preserve?

- Controls: no matched control turned into a working case at any tested position.
- One-cell signals: synaptech 146 carries a pulse without loss at any length tried.
- Dormant megaflora keep all 224 energy units until a root touches ground.
- Foam 37 leaves at tick 120, steam 22 turns to water at 184, resin 135 sets near
  260. Authors can use these as clocks.
- Lava 8 does not light thermite-brick 116. Chains depend on this difference.
