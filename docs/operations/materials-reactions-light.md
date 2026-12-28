---
title: Materials, reactions and light
document-kind: guide
canonical-for: [placed-lights, backdrop-sheets, picture-finish, reaction-look-2026-12-28, steam-smoke-crust-behaviour]
status: Current
scope: How fire, smoke, steam, lava crust and acid behave and look, the clad and hot stock, placed lights, backdrop sheets, picture settings and map variants, with the measurements taken on 28 December 2026
last-reviewed: 2026-12-28
related-documents: [../systems/material-appearance-and-rendering.md, material-district.md, reaction-quality.md, breakable-worlds.md]
---

# Materials, reactions and light

Lit drawing needs Vulkan. On any other renderer the World, the lists of lights and backdrops and every save work the
same, and the picture stays plain.

## What reactions do now

| Matter | In play | Measured |
| --- | --- | --- |
| Steam | Rises, spreads, and returns Water where it is shut in or meets something cold. It carries roughly the Water it was boiled from, in one byte, and drops the remainder. A boiler runs dry | In the open all gone after 7.0 s, 5% back as Water. Under a cold roof 5.7 s, 62% back. Before: 3 s exactly, 100% back |
| Smoke | Thins from its open edges. Thick smoke under a ceiling keeps | A wisp 3.8 s, an open cloud 5.7 s, a ceiling plume stays thick 13.2 s |
| Lava and Water | Water leaves a Lava Crust that slows further cooling. Fresh melt on both sides melts it again. Break it to reach the melt | A splash 2.7 cells. A steady pour 3.0, 6.9 and 7.0 cells after 2, 8 and 20 s |
| Acid | Marks stone, metal and glass before it takes them, smokes on some, flares on magnesium, and stops at Enamel Steel, Glazed Lining, Chemical Glass and Gold Leaf | Resistant stock loses no cell |

No account of Steam is kept. That was an owner decision for speed on 28 December 2026.

New stock is in **Paint** by name: Lava Crust, Cladding Panel and Core, Ladle Lining, Enamel Steel, Condenser Fin, Lagged
Pipe, Powered Louvre, Shade Glass and Sentry Plate. Finishes 116 to 133 are looks only.

## Lights

**Ctrl+K**, "Lights · place and aim", or **Lighting → Lights and backdrops**. The dock floats beside the picture and works
paused, in play and with Breakable live. **Add** a spot, strip, projector or sky key. Drag the lamp to move it, and its far
mark to aim and set its reach. **Goes out if its mount breaks** puts a lamp out once nothing firm is left beside it.

Every light has its own ray map through the whole World and the loose pieces where they are drawn. So a blocker outside the
picture counts, a falling slab carries its shadow, and blocking one light cannot dim another. Powered Louvre passes bars of
light as it opens. Shade Glass and coloured panes tint what goes through. A scene holds 12 lights and has 24
ray maps. Each light that is on takes one, and a strip two more while there is room: with more than that, the later strips
are drawn from their middle at the same brightness, and the dock marks them "one point". No light is left out.

## Backdrops

The second tab holds up to six sheets: skyline, ridge, mist, rain and ash, picture, and one 3D city with real perspective.
Each has depth, opacity, parallax, size and height, stands in front of a chosen drawn layer, and moves in the list. They are
pictures: no cells, no bodies.

Lights and backdrops are saved in the layered scene, under `presentation.lights` and `presentation.backdrops`. Scenes without
them are written exactly as before. Older builds refuse a scene that has them.

## Picture

**Lighting** has sliders for flame and smoke, beams in air, haze, bloom, exposure, contrast and colour. **Effects off** clears
the last six. Exposure never moves by itself. All of it is drawn under actors, tools and labels.

| Level | Light pass at 1880 × 817 cells, TITAN RTX | GTX 1650 SUPER, view moving | What it gives up |
| --- | --- | --- | --- |
| main before this work | 6.2 ms | | |
| Performance | 2.4 ms | 11.5 ms | Local light reaches 4 tiles, not 6. Half the picture's light is renewed each frame |
| Balanced | 3.9 ms | 20.1 ms | |
| High | 3.9 ms | 20.2 ms | Finer rays and softer shadow edges |

These are the pass alone, not whole frames. The smaller card was measured in fresh views, where nothing can be reused, so
compare its levels with each other and not with the TITAN column.

A block of 8 × 8 cells is worked out again only when it, or something close to it, changed. Lighting still steps aside when
more than 2.1 million cells are in view, as it did before.

## Last City 5 acid cascade

Map `acidfall`: 16,270 and 16,946 cells of Acid in the two domes, filled from 1476,1005 and 3420,668 over the untouched stock
map. TITAN RTX, 1920 × 1080, whole map in view, Wave Flow, turns 500 to 620, both builds in one sitting:

| | One turn | Worst second | 95th percentile frame | Longest frame |
| --- | --- | --- | --- | --- |
| main | 83.0 ms | 9.2 turns/s | 112 ms | 216 ms |
| this work | 52.6 ms | 13.9 turns/s | 68 ms | 99 ms |

The same recipe on a GTX 1650 SUPER, at the same turns:

| | One turn | Worst second | 95th percentile frame | Longest frame | Loose bodies at turn 620 |
| --- | --- | --- | --- | --- | --- |
| main | 142.0 ms | 5.7 turns/s | 246 ms | 353 ms | 126 |
| this work, exact outlines | 106.9 ms | 8.4 turns/s | 140 ms | 167 ms | 116 |
| this work, simple outlines | 89.2 ms | 9.3 turns/s | 120 ms | 147 ms | 109 |

The starts match but the debris does not, so read these as three falls of one tower, not a cost per body.

The cost was rigid pieces: their outlines, contacts and rosters. Acid itself took under 3 ms. Pieces that corrode now have a
simplified outline of convex shapes, and only what changed is rebuilt. The body cap and the corrosion rate are unchanged.
Equal Water and no Acid stay at 15 ms a turn. A mechanical cut went from 17.7 to 25.5 turns/s in its worst second.

## Map variants

`tools/exemplar_maps/variants.py` lists what each adds to a stock map, which is only read: `quenchbay` on Caldera, `acidfall`
on The Last City 5, `shutter` on R&D Tower XL, `shelterlit` on Last Shelter. Once open each is an ordinary editable start.
`tools/worlds/reaction_light.py FOLDER` writes the two sample sheets.

## Known limits

- The acid cascade still runs well under full speed late in the fall, on both cards.
- Near a change, shadows are worked out again for every light there. Reusing one light's shadow at a time is separate work, as is
  cheaper rubble that nothing touches.
- Heavy slabs that fall into a pool push the melt up in a tall cone. Breakable did this before.
- Placed light falls on machines through the World's own light, without a shadow of the machine.
- The 3D city is one plain style of tower.
