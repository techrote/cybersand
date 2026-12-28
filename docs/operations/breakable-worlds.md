---
title: Breakable worlds
status: Current
document-kind: guide
scope: The Breakable switch and support inspection, training maps and six demolition worlds in the Workbench
canonical-for: [breakable-world, general-strength, breakable-world-maps, world-sample-sheets, objectshard-stress-canvas, back-walls, fuel-bursts]
last-reviewed: 2026-12-26
related-documents: [../architecture/objectshard-under-collapse.md, collapse-theatre.md, ../reference/status-and-roadmap.md]
---

# Breakable worlds

Any map can break, not only a tower built for it. One switch hands the whole canvas to
Structures. What is drawn stands as drawn, carries its load, and gives where it is
weakest once something is taken away or added.

## How do I make a map breakable?

Open any map and turn on **Breakable** in the toolbar, or run the action *Breakable
world*. Clicking then blasts, cuts or paints, with the radius next to it. The wish stays
on between maps until it is switched off; switching off puts the map back as drawn.
`--breakable` starts the Workbench with it on.

- A blast breaks what stands and what is already loose. Where nothing solid is, it says so.
- **Again** is the same map from the start, with the same camera, light and layers, and the
  start's own pilot. What was playing plays on. Switching off does the same without Breakable.
- Another map can be opened while this one is falling.
- The last word wins. Switched off before Structures has the World, it stays off.
- Where Structures cannot take a World (a scene with a wave driver, for one), the switch goes
  back and says why, and the game goes on as it was.

It runs on the Collapse Theatre's own settings (`COLLAPSE` in
`workbench_mechanical_controller.gd`). There is one set, shared by both.

Here everything hard can come loose. **Structures** without Breakable keeps to the older, shorter
list (wood, brick, concrete, granite, steel, tiles, glass), and everything else holds like
ground. Earlier maps and jobs hang their loads from such materials.

## How do I read Supports?

Enable Breakable, wait for **live**, then turn on **Supports** before
cutting. Mint marks sampled native fixed cells. Yellow marks narrow
geometry with no sampled neighbours across one axis. Orange bounds come
from loose body poses. Pink marks previously fixed samples that disappeared.
A change of view or toggling Supports starts a new comparison. The overlay
reads at completed boundaries, at most about 160 × 96 points every 350 ms
while visible. It cannot measure stress, certify a root or predict wet
collapse. Use a disposable copy to see the outcome. Put real supports on
Play and use the scenery layers for signs and decorative bracing.

Two editable starts in Maps share the normal four-layer path. Rebuild both
with `python tools/worlds/lastlift.py`. The recipe exposes span, depth
and lift on the drop deck. Keep a gap at the sides and clearance underneath.

* **Last Lift** — in Test blast the amber pin at (384,380) with radius 14.
  The striped bridge seats in the socket. Drive Scout east with D.
* **Skyjack** — blast (220,252), then hold W and F to reach the stuck
  hatch. Break the loose lip above Wisp near (242,258) then (260,258).
  Rise through the opening. Release thrust at the top.

## Which worlds were made for it?

In the map list, best with Lighting on. `--map=ID` opens one at the start. You fly a small
lander through them; the runner and the gyrocube are under Ride when a map is opened.

| World | Size | What is in it |
| --- | --- | --- |
| The Shattered Greenhouse | 2048 × 1536 | Growing racks to climb, a full header tank on a brick pier, a nave already down, cellars under the floor |
| The Chemical Works | 2048 × 1536 | Gas and oil spheres, three columns through a steel tower, reactors, a laboratory block, drains |
| The Freight Terminal | 3072 × 1024 | A loaded ship, a quay crane, a yard, silos, a rope of ore buckets, a shed, a rail tunnel |
| The Smart-Material Lab | 2048 × 1536 | A glass atrium with a containment ring hung in it, test cells, clean rooms, four vaults |
| The Hydrofarm Bunkers | 2048 × 1536 | Four levels of raceways under a hill, a lift shaft, a reservoir behind one wall |
| The Arsenal | 2560 × 1408 | A foundry, an assembly line over a magazine, a laboratory tower, a rail range, three rockets |
| The Last City 1 to 5 | 2048 × 1024 to 4096 × 2048 | The stress canvas: four to ten full towers with loads slung between them |

They are ordinary layered starts: paint on them, add machines, save them.

## How is it decided what gives?

The World is read in blocks of 8 by 8 cells. Weight goes from block to block towards the
edge of the canvas; steps sideways add leverage; a thick section works as one. The first
answers, for about half a second or until somebody cuts something, are taken as the way
things are meant to be. After that a contact gives when it feels clearly more than it was
drawn to and more than its material bears. It is a game's idea of statics, not an
engineering model.

A loose part too large for one piece (512 by 512 cells) comes apart along the rows or
columns that cross the least of it, near even divisions.

A vessel full to the brim holds a row less once it moves by part of a cell. What finds no
room then escapes and is counted as destroyed. Without that, one full tank would hold a
whole building in the air.

## Do the layers behind come down too?

Yes. A back wall holds on to the structure that was drawn around it. Where that structure is
gone, the wall comes off in ragged patches, a little at a time, and the pieces fall behind
Play. A blast goes through it. Three things stay:

- what was drawn far from any structure (more than 48 blocks of 8 cells): that is scenery;
- a wall with nothing drawn behind it, as in a cave, because it would leave a black hole;
- areas the author keeps.

In the **Strata** panel, *Back walls* says which layers take part: all but the farthest (the
usual rule), only Rear architecture, every rear layer, or none. *Keep selection* protects the
selected area. Both are saved with the map and hold at once, also while things are falling.
The **Back walls** box in the Breakable bar switches it for now; off mends everything. The
layers themselves are never changed, only their picture.

It is a summary, not a second World: walls behind Play have no weight, hold nothing up and do
not pile up below.

## Do gas and powder explode?

Fuel gas, flammable vapour, dust and gunpowder still burn cell by cell. When enough of it
catches fire in one place within a few turns, it also goes off like a blast and leans on what
stands around it (`burst` in the collapse settings). A flame that creeps along does nothing of
the kind. Loose pieces are not thrown by it.

## How were the worlds drawn, and how do I add one?

`tools/worlds/` has a module for each world. Its elements are functions; its `SHEETS` put
them on plain shelves; its `draw()` composes the world.

1. `dab.py MODULE [SHEET]` writes each sheet's canvas first, then photographs it in lit
   Vulkan. Canvas and picture both stay in `tools/worlds/samples/`.
2. Look at it. Redraw what fails. Only then use it in `draw()`.
3. `world.sh NAME x,y,w,h,label …` writes the map and photographs it.

What a drawing has to respect, each learnt from a world that fell down by itself:

- Only glazed lining and Wall hold acid. The kit lines acid tanks by itself.
- Growing loams swell when wet; beds are inert soil with a painted wet line.
- Flammable vapour evaporates, steam condenses and resin sets. Store fuel gas.
- Live branchite grows until it carries the floor above. Keep it in its own cell.
- Skies use the six tones the sky sheet shows without a pattern.

Gaps in the material set are collected in `tools/worlds/MATERIAL-WISHLIST.md`.

## How fast is it?

On the development PC (Vulkan, Lighting on, 1600 × 900, someone at the lander's controls the
whole time), 26 December 2026, with a library built from this source. A frame is 16.7 ms at 60 a
second. The cut takes legs, ropes or a floor; the numbers are for the seven seconds after it,
the middle one of three flights. The worst second is the slowest second of the fall.

| World | World speed, all seven seconds | In the worst second | Longest frame |
| --- | --- | --- | --- |
| Smart-Material Lab | 100% | 99% | 29 ms |
| Chemical Works | 100% (was 79%) | 97% (66%) | 33 ms (70) |
| Arsenal | 94% | 77% | 53 ms |
| The Last City 1 | 93% | 86% | 36 ms |
| The Last City 3 | 78% | 55% | 51 ms |
| Freight Terminal | 77% (57%) | 67% (43%) | 53 ms (92) |
| Greenhouse | 74% (60%) | 63% (33%) | 58 ms (93) |
| Hydrofarm | 73% (49%) | 59% (33%) | 47 ms (87) |
| The Last City 5 | 73% (37%) | 42% (8%) | 69 ms (284) |

In brackets: commit `94000dcb`, the same cuts and controls on the same day. The table for that
commit gave averages over quarters of the fall, which hid its worst second.

From a key press to the first picture that shows a turn which had read it, in the Last City 5:
34 ms in the middle and 54 ms or less nine times in ten (was 61 and 255). In the other worlds
the middle is 25 to 35 ms.

When a turn of the World costs more than a frame has, the fall runs in slow motion rather
than the picture stuttering: every turn is drawn, and none is skipped. The World's step runs
beside the drawing, so the controls may answer a frame later while something is falling. On
Linux, and in ordinary Structures, a pilot keeps the direct path.

What was slow, and what is done about it, is in
[ObjectShard under collapse](../architecture/objectshard-under-collapse.md#what-makes-many-pieces-affordable).
What is left is spread over many parts of a turn, a few milliseconds each: the World's own
step, room for what the pieces push aside, the solver, and taking a large slab over.

The figures are for the release player that ships with the playable folder. The editor build of
Godot runs the same World 7 to 25% slower.

The map launched with `--workbench` has cell-by-cell Water. With Wave Flow Water, as a Workbench
opened from the menu has it, the Hydrofarm runs at 51% (was 33%), 43% in its worst second (26%).

## What is not done?

- The numbered routes in the six worlds are placeholders. On foot they are blocked: posts
  and legs reach the ground. The owner sets the routes by hand later.
- Only the Smart-Material Lab and the Chemical Works hold 60 frames a second throughout. The
  others drop below it while they fall, the largest stress level most, and run slower.
- A save holds the authored start, not a collapse half way.
- Ropes are thin steel: they hang and break, they do not swing.
- Living trees do not topple as pieces.
- Overhang does not hand its World over while its pump runs.

## Which tests hold this?

- `godot/tests/test_workbench_breakable_switch.gd`: the switch in every gap of the handover, many
  times in a row, on a scene that cannot; blasts on the wreck; *Again* and another map with layers.
- `godot/tests/test_workbench_worlds.gd`: each world stands untouched, is cut, comes down
  without a fault and lets go (`--world=ID` for one).
- `godot/tests/test_workbench_world_reactions.gd`: eleven hazards in the six worlds, each set
  off and counted: gas, powder and dust burst, acid, lava, sand and water run out, timber and
  fusible plates go (`--world=ID` for one).
- `godot/tests/test_workbench_back_walls.gd`, `native/tests/test_layer_wear.cpp`: walls go with
  their tower, the sky and kept areas stay, the layer is unchanged, one switch mends it.
- `native/tests/test_object_shard_strain.cpp`: standing, giving, settling.
- `native/tests/test_object_shard_admission.cpp`: the walk from a cut against a flood fill
  of every cell; an oversize part at its thinnest.
- `native/tests/test_object_shard_coordinator.cpp`: a brim-full vessel, with and without venting;
  large pieces on one worker and on four; Water beside a still piece coming to rest; a search
  that costs too much; bursts.
