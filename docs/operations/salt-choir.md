---
title: Salt Choir districts
status: Current
document-kind: guide
scope: The three Salt Choir canvases, what is real in each, how each is entered and held up, their prepared cuts, how to load, edit, save and rebuild them, and the drawing rules they rest on
canonical-for: [salt-choir-districts, greenglass-annex, grow-ladder, instrument-wells, salt-choir-kit]
keywords: [Salt Choir, Greenglass Annex, Containment Decks, Grow Ladder, Terraces, Instrument Wells, cracked vessel, orchid house, shutter, prototype, header tank, acid cell, propagation case, assembly hall, hatch, load path, sleeper ship]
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
of Grow Ladder, holds about 29,400. The near dressing of Greenglass went from the edge of the limit to about 24,600.

## What is real, and what is paint?

| | On Play: stands, collides, breaks | Behind it: falls away with its structure, never collides |
|---|---|---|
| All three | Decks, stairs, posts, brackets, ground | Rails, pipes, room walls, fittings, lamps |
| Greenglass Annex | Viewport frame, the cracked vessel as a hollow shell, two docked hoist floors, both bays with galleries and cladding, the acid cell, the rake over the tanks | Process chambers and their glowing tanks, specimen stacks, the parked hoist cars, the copper exhaust trunk |
| Grow Ladder | Header, sluice, trays, pond and every basin with its water, the girders under them, the propagation case, lemon tree and tree fern, the vault's ribs and glass, the fallen red iron | Leaves, flowers, fungi, crops, awnings, the wisteria's trunk, and the lime crusts where falls used to run |
| Instrument Wells | The well's frame and the door through it, bridges, travelling hoist, the hung prototype, the sail frame in the hall, plinth, lamp housing, shutter and its tray | Cleanrooms, machine tools, the mast on its stand, optics bench, servers, the collection |

The plant far behind everything is on the farthest layer and does not fall. The only live acid is in the cell at 1250 to 1385, 873 to 1000 in Greenglass. Every other chartreuse liquid is paint.

## How does one get about?

| Sign | Meaning |
|---|---|
| A cast lintel with a white lamp under it, chequer plate on the floor | An opening through a pier, 42 rows high |
| A pier with crossed braces and a buffer at its foot | Closed on this floor, for good |
| Yellow lips and a ladder | A hatch. The ladder is paint; the ledges beside it are real, at most 40 rows apart |
| An end post with a lamp on it | The platform ends here |
| Orange with a hazard band | Made to be cut |

- **Greenglass.** The gallery at rows 212 to 250 runs the whole width. Every bay goes down from it by hatches. The vessel hall is reached through the octagonal chamber: in by its roof, out by its floor beside the rupture.
- **Grow Ladder.** The orchard deck is the trunk and each bay a shaft let down from it. The lemon bay and the water garden are one place, joined under the transfer beam at x 480. The bed left of the tree fern is planted ground with no way in.
- **Instrument Wells.** The assembly hall, the service shaft and the bridge beside the prototype share one floor at row 664, through a door in the well's jamb. The far side of the well is reached inside it, over the floor and up the holds.

An open hatch is a hole. Someone crossing that floor has to jump 26 to 30 cells.

## What does each prepared cut do?

Wait for **live**, choose **Click blasts**, set the radius, press **P** to run.

| District | Cut | What follows | What stops it |
|---|---|---|---|
| Greenglass Annex | 1318,357, radius 8 | The orange hanger parts and one gallery drops with its lamp | The cast floor under it. Bay B next door stays up and lit |
| | 1292,937, radius 5 | The drain breaks and the live acid fills a glazed sump. It eats the copper prop, and the hatch lid it held comes down | Glazed Lining all round. No acid leaves the sump |
| | 1368,847, radius 4 | The hopper drops soda ash into that sump. After a spill it uses up about three quarters of the acid | It runs out of ash |
| | 1266,341, radius 9 | The cladding sheet comes down | It carries nothing |
| | 415,120, radius 5 | One hoist car's roof falls to its own floor | The bracket under that floor |
| Grow Ladder | 266,274, radius 8 | The header runs down four trays and the pond rises. It spills into a standpipe, moss creeps along three shelves in the sealed case below, and the lamps it reaches come on | The header runs dry. The case is taller than the water that is left |
| Instrument Wells | 1066,440, radius 5 | The shutter drops into its tray. The well lamp crosses the prototype's glass core and throws bars on the far wall | The tray, clear above the bridge |
| | 829,496, radius 8 | The sail frame falls off the hall's hoist and breaks the floor where it lands | Nothing prepared: that one makes a hole |

The two bays are joined only by dressing: a cover strip, two pipes and the hand rail cross the gap at x 1399 to 1401. Each has its
own roof, floors and legs down to the ground.

## Which reactions were borrowed, and from where?

| Reference | Used here | Seen |
|---|---|---|
| Standard grid A9: Glazed Lining keeps acid, Soda Ash uses it up | Greenglass acid cell and hopper | 1,362 of 1,364 acid cells still in the sump after 1,500 turns, no cell of the lining lost; 329 left 900 turns after the ash |
| Fire and vapour sheet, acid row: copper goes first | The prop under the hatch lid | Foot eaten and lid down within 660 turns |
| Stockworks nursery: Dock Moss, Root Tap, lamps | Grow Ladder propagation case | Moss from 3 cells to 33, three taps on, no water on the dry side |

In Stockworks, Reed Knot climbs beside a water column. In the case it stood under water and never grew, so it was left out.

## How are they drawn?

`tools/salt_choir` holds the recipes: `greenglass.py`, `growladder.py`, `wells.py`, over a shared kit in `ship.py` and `flora.py`.
Running one rewrites its pair in `godot/data/exemplar_maps`, and with it any change made there by hand. Save edits under another name.

- `python access.py greenglass` lists walls and gaps that look like passages, and tries every opening from both sides on the finished cells.
- `python strain.py greenglass 1318,357,8` reads the engine's own load field offline: what works hardest as drawn, and what each cut brings down. It needs the compiler in WSL.
- `python loads.py greenglass` lists solids with no touching path to the edge of the canvas, and fluids with a way out.
- `photo.py` opens a map in lit Vulkan and photographs, cuts and counts. `SALT_PLAYER` names a folder with Godot 4.7 beside a `godot` project.
- `samples/` keeps the lit sheets of the stock and the kit, with the canvases they were taken from.

These went wrong first and are worth knowing before drawing more:

1. A cladding sheet one cell from its leg's cap plate carried the roof. Leave two clear cells beside anything that only covers.
2. Living flora such as Banyan or Umbrella Acacia never bears load. A trunk striped with it falls in slices. Use timber.
3. A tank wall resting on its own plug slides down and seals the hole. Hang the wall from the rim.
4. A bolted lamp needs firm stock within three cells of its centre, or it opens dark.
5. In a side view a passage is a cut. Openings that form a ring cut loose what they go round, and two neighbouring piers opened on the same floor leave the block between them on one leg. Draw openings as a tree from one open gallery.
6. A thing hung beside a pier shares its load wherever the two touch. Fix it at the top only, or removing it weakens the pier.
7. What falls hits. A cast floor weighs a third of plate and is half as strong again, and a light shutter is easier to catch than a heavy one.
8. A blast turns Enamel Steel into plain plate, which acid eats. Near a breach use Glazed Lining and Chemical Glass.

## What was checked?

29 December 2026, Windows, TITAN RTX, Vulkan Forward+, Godot 4.7, the shipped native library `2ec0125d1b86`.

- `test_workbench_salt_choir.gd` opens each district, saves and reads it back cell for cell, and leaves it alone for 90 turns with nothing giving. It then makes the hanger, drain, hopper, sluice and rod cuts, each on a fresh copy, and checks what stays, what falls and where the liquid is.
- Dry after 1,500 turns of the released header: the floor under the trays, the cistern room, the dry side of the case, and the rooms under the pond down to row 908. Nothing below that was measured.
- All 125 openings were tried on the finished cells with a box 26 × 20 (stunt buggy) or 15 × 14 (on foot), from either side. That is clearance and footing, not a drive or a climb: no actor has been taken through.
- In each district a brick patch was painted in the Workbench, saved under a new name, reopened and saved again. The two files matched, with every layer, lamp and finish.

Frame rates under a large collapse were not measured, and the districts have not been played.
