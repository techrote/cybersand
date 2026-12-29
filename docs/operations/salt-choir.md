---
title: Salt Choir districts
status: Current
document-kind: guide
scope: The three Salt Choir canvases, what is real in each, their one prepared cut, how to load, edit, save and rebuild them, and the drawing rules they rest on
canonical-for: [salt-choir-districts, greenglass-annex, grow-ladder, instrument-wells, salt-choir-kit]
keywords: [Salt Choir, Greenglass Annex, Containment Decks, Grow Ladder, Terraces, Instrument Wells, cracked vessel, orchid house, shutter, prototype, header tank, sleeper ship]
last-reviewed: 2026-12-29
related-documents: [breakable-worlds.md, materials-reactions-light.md, ../systems/gen-places-modules.md]
---

# Salt Choir districts

Three districts of one interstellar sleeper ship, each a 2048 × 1024 canvas that lights whole in one view.
They have no actors, no lettering and no figures. Routes are left to whoever makes the game.

## How do I open and edit one?

**Maps** in the Workbench, or start with `--map=greenglass`, `--map=growladder` or `--map=instrumentwells`. Use Vulkan with
**Lighting** on. They open in Breakable, paused, in Observer.

To edit, turn **Breakable** off, choose the layer in Strata, paint, and save under a name of your own. A save keeps the
authored start, never the wreck. **Again** brings the start back after a break.

Each back layer can hold 32,768 rectangles, and a first stroke can add a few thousand. The fullest one here, the rear layer
of Grow Ladder, holds about 29,200.

## What is real, and what is paint?

| | On Play: stands, collides, breaks | Behind it: falls away with its structure, never collides |
|---|---|---|
| All three | Decks, stairs, posts, brackets, ground | Rails, pipes, room walls, fittings, lamps |
| Greenglass Annex | Viewport frame, gantry and cracked vessel, both bays with galleries and cladding, the rake over the tanks, the ramp | Process chambers and their glowing tanks, specimen stacks, hoists, the copper exhaust trunk |
| Grow Ladder | Trunks and boughs, the yellow bracket, planter kerbs, every basin and its water, the vault's ribs and glass, the fallen red iron | Leaves, flowers, fungi, crops, awnings, and the water that falls between the lily pools |
| Instrument Wells | The well's frame, bridges, travelling hoist, the hung prototype, plinth, lamp housing and shutter | Cleanrooms, machine tools, optics bench, servers, the collection |

The plant far behind everything is on the farthest layer and does not fall. No chartreuse liquid is live acid.

## What does each prepared cut do?

Wait for **live**, choose **Click blasts**, set the radius, press **P** to run. The hanger, the plug and the rod also work at the bar's own radius of 14.

| District | Cut | What follows |
|---|---|---|
| Greenglass Annex | 1318,357, radius 8 | The orange hanger parts. One gallery falls with its bolted lamp. Bay B next to it stays up and lit |
| | 1266,341, radius 9 | Only the cladding sheet comes down. The deck stays |
| Grow Ladder | 266,274, radius 8 | The header tank empties over four planted trays into the pond. Nothing reaches the floor below |
| Instrument Wells | 1066,440, radius 5 | The shutter drops onto the bridge under it. The well lamp crosses the prototype's glass core and its rings throw bars on the far wall |

The two bays are joined only by dressing: a cover strip, two pipes and the hand rail cross the gap at x 1399 to 1401. Each has its
own roof, floors and legs down to the ground.

## How are they drawn?

`tools/salt_choir` holds the recipes: `greenglass.py`, `growladder.py`, `wells.py`, over a shared kit in `ship.py` and `flora.py`.
Running one rewrites its pair in `godot/data/exemplar_maps`, and with it any change made there by hand. Save edits under another name.

- `python loads.py greenglass` lists solids with no touching path to the edge of the canvas, and fluids with a way out.
- `photo.py` opens a map in lit Vulkan and photographs, cuts and counts. `SALT_PLAYER` names a folder with Godot 4.7 beside a `godot` project.
- `samples/` keeps the lit sheets of the stock and the kit, with the canvases they were taken from.

Four things went wrong first and are worth knowing before drawing more:

1. A cladding sheet one cell from its leg's cap plate carried the roof. Leave two clear cells beside anything that only covers.
2. Living flora such as Banyan or Umbrella Acacia never bears load. A trunk striped with it falls in slices. Use timber.
3. A tank wall resting on its own plug slides down and seals the hole. Hang the wall from the rim.
4. A bolted lamp needs firm stock within three cells of its centre, or it opens dark.

## What was checked?

29 December 2026, Windows, TITAN RTX, Vulkan Forward+, Godot 4.7, the shipped native library `2ec0125d1b86`.
`test_workbench_salt_choir.gd` opens each district, saves and reads it back cell for cell, leaves it alone for 90 turns with nothing
giving, then makes its cut. Bay B, the prototype and the trays keep every cell. Over 900 turns no water reaches the floor under the
trays. Frame rates under a large collapse were not measured, and the districts have not been played on foot.
