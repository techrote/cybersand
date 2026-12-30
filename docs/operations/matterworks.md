---
title: Matterworks Domino Run
status: Current
document-kind: guide
scope: The Matterworks map, how to start its machine, choose the other outcome and reset it, what is real, what was measured, and how it is built and checked
canonical-for: [matterworks-domino-run, matterworks-machine, matterworks-staged-pockets]
keywords: [Matterworks, Domino Run, smart-material factory, conductive granules, memory mesh, swell clay plug, thermite, mould, sentry plate, feed tower, sump, staged pockets, follow.py]
last-reviewed: 2026-12-29
related-documents: [salt-choir.md, breakable-worlds.md, reaction-atlas.md]
---

# Matterworks Domino Run

A dead smart-material factory on the Salt Choir sleeper ship, 2048 × 1024 cells, with one machine still loaded.

## How do I start it?

1. Open **Matterworks**. It opens paused, in Breakable, with everything loaded. Wait for **live** and press **P** to run. It can wait as long as you like.
2. Choose **Click blasts**, radius **14**, and click the **orange plate** under the hopper at the top left (216,219).
3. Look **left to right**: down the glass chute, along the amber lamps, over the tank, down the fall, along the launder, into the fire, then down to the mould. The pour comes about 35 seconds after the click, the garden about 43.

With Breakable off, erase a brush-width hole in the same plate. The chain runs to the mould, more slowly: about a minute. The garden gate may stay shut.

## How do I choose the other outcome?

Before firing, blast the **bright cyan link** in the dark room right of the tower (416,474), radius 14. Then blast the orange plate as before.
The plug never drops, so the same water leaves through the drain. The sump fills and its green gauge lights; the hearth, the mould and the garden stay dark.

## How do I reset it?

**Again** on the Breakable bar. It restores the whole authored start, not only the hopper.

## What happens, in order?

| Turn after the click | Stage | What hands on to the next |
|---|---|---|
| 340 | Grains reach the contact | Conductive Granules close a four-cell gap |
| 460 | Pulse leaves the bunker | Memory Mesh latches and its lamps stay lit |
| 980 | Plug gate opens | Swell clay falls into the basin's drain |
| 1,440 | Tank gate opens | Water falls on the clay, which swells shut by 1,500 |
| 1,680 | Basin reaches the weir | Water runs down the launder |
| 1,900 | Water reaches the hearth | Sodium burns, straw and match carry the flame up the wall |
| 1,980 | Heat plate trips | A wire takes the signal through the wall to an igniter |
| 2,120 | The charge runs | Thermite fins turn to metal, over several seconds |
| 2,260 | Metal in the mould and on the ice | Two Sentry Plates trip for good |
| 2,560 | Run-off gate opens | Spent water floods the garden hall |

60 turns are one second.

## What else reacts?

Every room holds stock on Play, mostly the newest materials. Some of it is staged. Crack one thing and watch.

| Piece | Where | Break | Then |
|---|---|---|---|
| Etch | Under the launder, 808,916 | The glass stopper, radius 5 | Acid, copper, a heat plate and its red lamp, a glass floor, water on quicklime |
| Thaw | 218,909 · 928,909 · 1800,695 | The orange-brick spout, radius 8 | Live metal runs through frost; the melt finds sodium |
| Fire race | 359,923 · 1659,709 | The sheet under the water jar, radius 5 | Sodium lights straw, foam cladding, char board and ceramic fibre in turn |
| Heartbeat | 364,822 · 1784,920 | The float beside the oil jar, radius 5 | Lamps that have never stopped go out |
| Violent pocket | 222,590 · 811,818 | The film at its foot, radius 10 | Sodium lights powder, which goes off like a blast |

## What is real, and what is dressing?

- **Real:** everything in the two tables, all water, metal and acid, the shutters, the floors, piers, tanks and stacks, and the signal lamps along the line.
- **Dressing:** rails, pumps, valves, consoles, the hoist cabs, the white sphere, the pipes behind the hearth, the roof vents, the silo, and the hull behind it all. The rear rooms fall away with their structure but never collide.
- **Planted, not proven:** moss, kelp and buds stand in the garden hall. The flood reaches them; no worthwhile growth was seen in these runs.

## What was measured?

29 December 2026, Windows, lit Vulkan, live Workbench, native library as on this branch.

- Untouched for 1,860 turns, 31 seconds: nothing gave, nothing came loose, no stage started. Then it was fired.
- Intact, four runs on these cells with different waits and aims: metal in the mould between turns 2,240 and 2,290 every time, nothing in the sump. Of about 608,000 building cells 433 to 462 were lost, some 270 of them the release itself. The same wait and aim give the same run.
- Link cut, two runs: about 25,650 cells of water in the sump. Hearth, garden and mould held none, and the charge was whole.
- Breakable off, one run: metal in the mould at turn 3,405 and a trip plate reached, but the garden gate had not opened by turn 4,600.
- Again: everything solid back in place, only moving water, grain and metal differing by a few hundred cells, and the machine fired a second time.
- Sixteen pockets broken one at a time: none stopped the simulation.

Known limits: when very much breaks inside one step, Breakable holds the simulation with `material_interval_readback`. Several larger or crowded pockets did that and were made smaller or taken out. Setting off several violent pockets together, or very large blasts, was not tried. No actor has been taken through; hatches and routes are left to whoever makes the game.

## How is it built and checked?

`tools/matterworks/`: `spine.py` is the machine, `factory.py` the building, `stock.py` the pockets, `dress.py` the rest. `python factory.py` writes the map.

- `stages.py OUT [cut] [plain]` fires the live map and prints the turn each stage was reached and every building cell lost.
- `bench.py` runs a plane headless in the native World. It knows neither blasts, bursts nor collapse, and its water is slower than Breakable's. Use it for chemistry only.
- `follow.py` puts planes dumped from a live run through the engine's own load field and names the joint that would give.

Rules learnt here. Loose grain, clay, water and metal weigh, so whatever they land on must stand on the keel. A closed shutter carries what is above it, so nothing may rest on one. A burning fuse that crosses a wall cuts it. Fifty cells of gunpowder caught at once count as a blast. A blasted plate's crumbs fall before the grain and do not conduct.
