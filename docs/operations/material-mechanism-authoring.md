---
title: Authoring with reactive materials, findings from the Reaction Atlas
status: Current
document-kind: guide
scope: How the Reaction Atlas was built and what it measured about timing, containment, triggers, signals, plants, feed and multi-step mechanisms in the Shared Workbench
canonical-for: [material-mechanism-authoring, material-trigger-reliability, material-chain-design]
last-reviewed: 2026-12-22
related-documents: [reaction-atlas.md, material-tuning-backlog.md, material-liveness-investigation.md, ../systems/materials-and-rule-kernels.md]
---

# Authoring with reactive materials

This report collects what building the [Reaction Atlas](reaction-atlas.md) taught
about making materials do things in Workbench. Each section answers one question
and can be read alone. Codes such as K2 or W13A are atlas pocket numbers. Ticks
are accepted native ticks, 60 per second. All results are for source
`e5b4795ceb178714fa6cc25f18474eb4e433c878` with default Wave Flow Water unless a
section says otherwise.

> These findings describe Hold21. On the tuned branch several no longer hold: wood
> burns away, fuel on Lava is used up, Water starts contact rules, waiting vines
> keep their energy and Metal carries about 30 cells. The
> [reaction quality pass](reaction-quality.md) lists every change.

## Which findings matter most when authoring with materials?

1. Press fuel directly against what it must light. Loose flames are unreliable.
2. Default Workbench Water moves but does not start contact rules.
3. Many reactions coat themselves with a crust and stop after one layer.
4. Megaflora wait forever with their energy kept. Small plants do not.
5. Synaptech carries a signal any distance. Metal does so for about four cells.
6. A chain that works once can still depend on position. Test it at several.
7. End a signal in memory-mesh plus edge-weaver to make it move matter.

## How was the Reaction Atlas built?

The first step was to list every contact rule and active kernel in the source: 56
pair rules plus the ageing, burning, living, signal and growth families. Each
became an experiment with a working pocket A, a control B that lacks one thing,
and variants. A generator draws the pockets into a material plane. The native
World runs that plane headless, and the tools count cells and stored state in
each pocket at chosen ticks. The verdict comes from those counts.

Grids 4 and 5 were built after grids 1 to 3 had been measured, so their designs
use known behaviour. Most first designs failed. The later sections record the
failures because they explain the rules better than the successes.

## Why test a mechanism at several positions?

Reactions use random streams based on cell position and tick. A saved grid
repeats exactly, with 2 or 5 worker threads, but the same drawing moved by a few
cells draws other numbers. The same happens when a trigger is pulled later.

The first versions of the long chains all completed where they were drawn. Moved
to three other positions, K1 failed at all three, and K2, K3, X3, X4, X5, X7 and
X8 each failed at one or two. After redesign they were tested at ten positions:

| Chains | Completed |
| --- | --- |
| K1A, K2A, K3A, K4A | 10 of 10 each |
| X1, X2, X3, X5, X6, X7, X8 | 10 of 10 each |
| X4, the ice road | 9 of 10 |

Grids 1 to 3 were tested at four positions. 531 of 568 pockets gave the same
verdict at all four. The rest were marginal: slow burns still running or just
finished at the last tick, and lava-lit wood. No control started at any position.

## What makes a fire trigger reliable?

A flame lives 240 ticks and checks one random neighbour about every 120 ticks. It
also drifts upward. A flame that only passes a target will often miss it.

- Pack gunpowder 26 against the target. In K2, flames had to rise 75 cells to a
  magnesium-plate 115 gate and usually died on the way. Powder packed under the
  same gate opened it at all ten positions.
- Trap the flames. In K3 a phosphor-panel 127 door under a ledge burns within
  about 30 ticks. The door must be no taller than the trapped flame layer.
- Heap powder on a burning bed to carry fire onwards. With loose
  flames only, K1 finished at two of six positions. With powder heaped on the
  sodium 25 bed it finished at all ten.
- Run the fuse under thermite-brick 116, not beside one corner of it.

## How long is a gunpowder fuse, and what gap stops it?

A lit gunpowder 26 trail burns at about three cells per tick, and the flames it
leaves last a few seconds more. A gap of 1 cell does not stop it in S05C. Gaps of
2 or 3 depend on position. A gap of 12 stopped it in S05D and a gap of 16 in K1B.
Loose powder falls when time starts, so support it or let it heap on purpose.

## Why does wood not burn away in Workbench?

Wood 7 is a poor fuse and a poor timer. In S03A a bed of 576 fire cells removed
25 of 96 wood cells. In S03E a beam lit at one end lost 9 of 192 cells, because
burning wood does not light the wood beside it. Thin slats with air between them
burned best: S03F lost 296 of 576 cells in 2,400 ticks.

On lava 8, wood glows and is not used up. Each contact raises its burn count
again. S03D and S12A lost no wood in 2,400 ticks. Use phosphor-panel 127 or
magnesium-plate 115 for a door that must vanish. The fix is a candidate in the
[tuning backlog](material-tuning-backlog.md).

## Which reactions does default Workbench Water refuse?

Water 3 under Wave Flow does not start contact rules. Nine rules that need water
to act stayed still for 1,200 ticks: chalk-block 99, adobe-brick 102, raw-clay
103, rock-salt-block 106, gypsum-board 107, quicklime-block 108, rammed-earth 109,
bare-iron 117 and sugar-glass 124.

Water still takes part when the other material acts: lava, fire, salt 23,
sodium 25, molten-glass 36, ice 9 and toxic-sludge 32 all react with it. To
dissolve or rust something, use acid 12 or brine 24. To see the nine rules, choose
**FreeMass · original** in Water Lab and press Apply.

## Which contact reactions stop after one layer?

Some products seal the surface. The reaction stops with both sides left over:

| Contact | Crust | Pocket |
| --- | --- | --- |
| brine 24 on bare-iron 117 | rusted-steel 65 | W24 |
| lava 8 on adobe-brick 102 | red-brick 43 | H07 |
| lava 8 on raw-clay 103 | terracotta-tile 48 | H09 |
| oil 16 on aerogel 137 | cured-resin 136 | S21 |
| lava 8 on water 3 | stone 13 | W01 |

This is useful. A clay channel lines itself for lava, and a rust line records how
high brine stood (X5). It also means that a thick wall of these materials is not
a door.

## Which materials work as timers?

| Clock | Ticks | Pocket |
| --- | --- | --- |
| foam 37 vanishes | 120 | S17 |
| steam 22 becomes water 3 | 184 | S01 |
| fire 6 burns out | about 248 | S02 |
| resin 135 sets to cured-resin 136 | 260 | S20 |
| single molten-glass 36 drops set to glass 35 | 720 | S11 |
| animals 157 to 160 die of age | about 1,070 to 1,420 without food | L12 to L15 |
| pulse-cell 147 without feed goes quiet | about 1,264 | M04 |
| flammable-vapour 133 disperses | 1,336 | S19 |

Fuse length and a folded synaptech line are better when the delay must be chosen.

## How fast do signals travel through synaptech and memory-mesh?

Time to cross 100 cells differs by direction, so equal lengths do not give equal
delays:

| Direction | synaptech 146 | memory-mesh 165 |
| --- | --- | --- |
| up | 52 | 44 |
| left | 92 | 104 |
| right | 104 | 124 |
| down | 152 | 148 |

Synaptech renews the pulse at every cell, so there is no distance limit. X1 folds
one line twice to light three words' letters at ticks 76, 416 and 760. Leave an
empty cell between folds or the signal jumps across.

## Which roles does each smart material need?

No single circuit needs every role. These are the required parts, found by
removing one at a time in grid 3:

| Job | Required parts | Not required |
| --- | --- | --- |
| Send a pulse (M01) | pulse-cell 147, synaptech 146, a touching receiver | feed, for the first 1,200 ticks |
| Remember a pulse (M05) | spark 34 or a pulse, memory-mesh 165 | carrier, feed |
| Pave a surface (M06) | edge-weaver 164, a hard edge | signal, feed |
| Pave on command (M07) | memory-mesh 165 touching the weaver, a pulse | feed |
| Grow a structure (M08) | nano-seed 141 touching nano-feed 139 | signal |
| Fill a crack (M09) | morph-gel 142, nano-feed 139 | signal |
| Heal a crack (M10) | repair-gel 144, nano-feed 139, two facing hard sides one cell apart | signal |
| Remote feeding (M11) | nano-feed 139, unbroken nutrient-vein 166, a receiver | signal |
| Remove wood (M12) | grey-goo 149 touching wood or another food | signal |
| Close a gap (M13) | conductive-granules 138 filling a short gap | feed |

One inhibitor-cell 148 beside the part stops any of the signal, weaver, vein or
growth steps tested.

## How can a signal change something in the world?

Synaptech 146 lights nothing by itself. In M03 it did not fire gunpowder 26,
charge metal 28 or wake nano-seed 141. The working route is a pulse into
memory-mesh 165 with an edge-weaver 164 touching the mesh. The weaver waits with
its energy kept until the mesh latches, then lays about 96 cells of
scar-tissue 145. In K2 that plugs a drain by tick 52, so a flood can rise.

## When does an edge-weaver stop early?

The edge-weaver 164 needs a hard edge that it did not make itself. One sand 2
cell in the floor stopped it after 29 cells (M06E) and stopped K2C. Roots, bumps
and corners cost energy and can turn it back into its own scar. X4 crosses new
ice well over 24 cells; a 50-cell version failed at two of six
positions.

## Why did a planted seedling never grow?

Check what it is waiting for, and whether it can afford to wait:

- **Megaflora 167 to 197** need a root touching a solid or powder. Liquids do not
  count. Without that they keep all 224 energy units, so they can be placed early
  and woken late.
- **Small plants 150 to 155** lose energy on every blocked attempt and are dead
  after about 400 ticks. A foam 37 cover that left at 120 let the vine grow
  (L05F). A smoke 4 cover that thinned near 1,000 left a dead one (L05G).
- **Tide-kelp 151** needs liquid beside it and air above. Dry or fully drowned,
  it never starts (L06B, L06C).
- **Mycelium 155** needs earth, wood, sand, ash or nano-waste beside it (L10).
- **Seed 19** wakes on sand, plant or fungus, not on packed-earth 56 (L03C).
- **Plant 11 and fungus 18** keep their energy while boxed in (L01B, L02B).

## What limits the size of a megaflora plant?

Soil sets the size. Broad-oak 167 grew to 1,676 cells on packed-earth 56 and to
163 cells from its own reserve on glass 35 (F01). Six earth cells gave a small
tree, a low roof flattened it, and one inhibitor kept it asleep (F32). Giant-kelp,
fan-coral and spiral-coral did not start on glass at all (F12, F16, F30).
Growth usually stops with energy left, because the plant's shape is complete.

## How do plants, animals and feed form a loop?

Nibblebyte 157 eats living plants and leaves nano-waste 140. Lanternsnail 159
turns nano-waste or ash 134 into nano-feed 139. Feed wakes nano-seed 141 into
branchite 143. K3 runs this whole loop behind a burning door and ends with
branchite at tick 900. Limits to plan for:

- Animals die near tick 1,100 whether or not the door has opened.
- Two snails made 48 feed cells and then died. Each cell costs them life.
- Coilviper 160 removes nibblebytes and mites, and ignores snails.
- Bloomboing 158 moves energy out of flowers into a spore. It did not enlarge a
  flower wall (L13).

## How do you hold, release and refill a liquid?

- Use a narrow throat over a wide, thin gate. Any one burnt cell then releases
  the tank, and the throat sets the flow.
- Feed two cells wide and drain one cell wide if a basin must fill after its drain
  is plugged, and empty if it is not (K2).
- Tide-kelp 151 can be the wall. In X3 it grows a one-cell curtain to a roof 20
  cells above and holds more than 1,000 cells of water to the end of the run. With
  a roof 34 cells above it failed at half the positions.
- Ice 9 turns still water into a road. Brine 24 never freezes, so salt keeps a
  channel open (S13B).
- Steam 22 carries water over a wall if it can pass within its 184 ticks (K4).

## How do you keep neighbouring mechanisms from affecting each other?

A four-cell shell of wall 1 held every pocket for the full runs. Two cells stop
contact, but rocket 17 moves two cells per tick. Close the roof: gas, smoke, fire
and bloomboings leave upward.

Material isolation is not complete timing isolation for Water. When all chains in
grid 4 were triggered together, some wet pockets took a slightly different course
than when triggered alone, because Wave Flow schedules Water across the World. No
material crossed a shell. Test a wet chain in the scene where it will be used.

## Which designs failed, and what replaced them?

| Attempt | What happened | Replacement |
| --- | --- | --- |
| Road across a moat made by dropping lava 8 | Stone sank and pushed the water out | Freeze the moat with ice 9 (X4) |
| Acid door that releases a liquid | The leak diluted or flooded the next stage | Burning phosphor-panel 127 door (K3) |
| Grey-goo 149 sent along a floor to a shutter | It ran off or faded before arriving | Paint the goo directly above the wood, inside the tank (X5) |
| Rockets 17 loaded beside a flame | They launched before taking their load and wrote sand 2 | Rain of molten-glass 36, which arrives a few ticks later (X8) |
| Small pile of granules as an echo | Fell silent at half the positions | A pile covering both carrier ends over a 2-cell gap (X7) |
| Vine sealed under a slow cover for a late reveal | Dead before the cover left | A megaflora plant waiting for ground (X2) |

## Which atlas mechanisms are useful for Wideworld?

| Reaction | Arrangement | Timing | Containment |
| --- | --- | --- | --- |
| Fire opens a door (K3) | phosphor-panel 127 under a ledge, flames beside it | about 16 to 30 ticks | Door no taller than the flame layer |
| Signal and flood race (K2) | Weaver plugs a one-cell drain while a fuse opens a tank | Plugged 52, spill 608 | Water-tight lip, two-wide feed |
| Flood back into fire (K1) | Water onto sodium 25 with gunpowder heaped on it | Water at 80, thermite at 260 | Tall shaft with a closed roof |
| Freezing crossing (X4) | Ice 9 painted into water a few cells below the deck | 24 cells by 608 | Hard banks; use brine where it must stay open |
| Living dam (X3) | Tide-kelp 151 on a pedestal | Sealed at 260 | Roof about 20 cells above the plant |
| Sequential awakening (X2) | Dormant megaflora above crystal-solution 161 | Trees wake from 272 to 1,500 | A basin that stays still |
| Late-night echo (X7) | Pulse-cell, two carriers, dropped granules | Rings past 2,400 | Inhibitor-cell 148 to end it |

## What remains untested about material mechanisms?

- Only this build and Windows desktop were used. Web and other builds were not.
- Actors, explosions, weather and streaming areas were not combined with chains.
- The opt-in absorption and behaviour profiles were not tested.
- Movement of paste 20, slush 21 and mercury 33 was not studied.
- Ten positions show robustness, not a guarantee, for a chain placed elsewhere.
