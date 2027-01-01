---
title: Lamps and surfaces
status: Current
document-kind: contract
scope: How the opt-in Vulkan lighting shines from lamps of a real size, how each material answers every lamp by itself, and what water and wetness add
canonical-for: [light-emitters, surface-response, wetness-presentation, reflections, pilot-torch, tool-light]
last-reviewed: 2027-01-01
related-documents: [depth-and-air.md, material-light-and-texture.md, machine-art-and-light.md, ../operations/depth-evaluation.md, ../audits/2027-01-01-surface-light-journal.md]
---

# Lamps and surfaces

Draft, on hold for the owner. Presentation only: nothing here changes a World, a collider, a rule, an aim or what an enemy can see.

## What can shine?

| Source | How it lights |
| --- | --- |
| Spot, projector | From a point, as before. Focused gives it a hot middle and a dim spill |
| Tube or strip | From all of its length. Level, upright or slanted |
| Panel | From a rectangle, to one side or all round |
| Sky key | From a direction, as before |
| Headlamps, pilot's torch | As spots worn by an actor. Their wearer does not block them, every other actor does |
| Small lamps and flames on machines | Where the painting glows it lights the room, through the field of glowing surfaces |
| Tools, aims and their effects | The same, for as long as the cue lasts |
| Glowing materials | As the shape they are. See [Depth, light and air](depth-and-air.md) |

`light_fixtures.gd` holds the saved form, `light_emitters.gd` what the GPU reads.

## How does a long lamp light a place?

By the angle it fills as seen from there. Close under a tube that is the same along its whole length, so the wash is as wide as the tube. Far away it falls with distance. The sum is exact for a tube in the plane, so no lamp is stood in for by a row of points.

For shade a lamp is cut into sections of about 16 cells at Balanced, at most 64 in a scene. Each has a ray map of its own. A blocker found in it is laid back onto the lamp to see how much of it is hidden. Shade is sharp close to a blocker and fills in with distance. Sections are shared out by the list alone, never by the camera.

- A section is traced again only when it moved or something changed where its rays pass.
- Each block of 8 × 8 cells settles once which sections it sees in full. Most cells then need no shadow test.
- A lamp bolted to its mount goes out section by section, as its support goes.

## When is light worked out again?

`light_awake.compute.txt` lists the blocks that need it in this frame, and the light stage runs for those alone. A block is on the list when

- a cell in it changed,
- a lamp that reaches it, or reached it a frame ago, changed by more than a breath,
- a ray that leads to it was traced again and came out different,
- an actor moved between it and a lamp,
- the glow around it differs by 3 % from when it was last worked out,
- it is its turn: one block in four.

Water surfaces move every frame, and only their cells are done then. At Coarse a block is done in every other frame at most. A move of the window does every block. `verify_rainworks_render.gd` freezes a moving scene and compares what was kept with the same picture worked out afresh.

## How does a surface answer?

`tools/material_render/surfaces.py` gives every stock and finish a roughness, a strength, a metal share, a brushed direction, how much water it drinks and how well a film lies on it. It reads the catalogue's names and the older shading table, so a new material gets a row by itself. `--check` fails when the file is stale.

- **Each lamp makes its own highlight**, from its own direction. Two lamps never add up to a false one between them.
- **Each colour keeps its own direction**, so a red and a blue lamp light the two sides of a groove in their own colours. Actors, loose pieces and objects read the same.
- A highlight is never brighter than its lamp. A rough face spreads it, a brushed one stretches it, a metal colours it.
- On a face that is bright already it takes only the room that is left, so paint stays in sight. The roughest dry faces show none.
- Glowing surfaces give a sheen. Light from all round gives a broad one.
- A loose piece keeps its finish and turns with it. A raw break is rough and has none.

**Surfaces** in the Lighting panel tunes a family, a material or a finish, picked from the World. **Keep with map** writes `presentation.surfaces`.

## What does a surface remember?

Read from the World's own cells, now and one frame ago, and kept while the place is in the lit window.

| Fact | From | Shown as |
| --- | --- | --- |
| Wet | Water on it or within three cells. It runs down and creeps a little sideways | Darker by how much the material drinks, with a film that shines. Dries in 6 to 20 seconds |
| Stirred | Liquid cells that changed | Broken reflections and flecks. Comes to rest |
| Falling | Liquid with air beside or under it | White streaks that carry the light |
| Fresh break | A solid neighbour that is gone | Paler, rougher, without paint or soot |

**Rain-wet** is an author's wish and not a fact: upward faces, streaks and dripping ledges, with no water.

## What does water show?

- **The lit picture above it**, upside down and pressed together with depth, never past what hangs over the water. Above the screen only a broad glow is left.
- **Lamps**, at any distance, where the surface straight above sees them.
- Less of both where it is stirred or falling.

Wet and polished floors show a little of the same under their edge. Water throws light back up in moving bands.

Where a body crosses the surface there is a lip of water, clear at its foot and white along its crest. It has only the light that falls on it.

## What does the panel offer?

**Sources** is the lamps, **Surfaces** what their light falls on, **Atmosphere** the air between, **Picture** the finish. Each row with a tick goes off alone.

**Atmosphere off means none.** Screen mist and Screen beams are older and work by themselves, but the one switch holds them off too. Every value is kept, and the rows say **off** until it returns.

The torch is on **L**, or a click of the right stick. It gets the key only when the pilot, a tool and the editor do not want it. Paused, L is still Line. Its strength, width and key are kept. Whether it is lit is not: each map opens with it out, unless the map asks for it. **Light at cursor** is the older editing light and follows the mouse.

## What is saved?

- A lamp may carry `width`, `flicker`, `profile` and `rear`. One without them is as it was. A scene holds 20 lamps.
- `presentation.air` may carry the new values, `presentation.surfaces` the tuning.
- A `lighting.json` from before keeps its choices. Where the legacy picture was chosen it stays.

Builds from before this refuse a file that has the new keys.

## What does it cost?

Measured in the [journal](../audits/2027-01-01-surface-light-journal.md). Coarse uses sections of 30 cells, 5 looks and half the rays. Fine uses 11 cells and 11 looks. Compatibility keeps its plain picture.

## Limits

- Lamps and water are in the plane of play. There is no depth within a layer for a highlight to move over.
- Reflections are of the screen: no actor but the mirrored machines, nothing beside the view.
- Wet, stirred and broken are forgotten when a place leaves the lit window.
- Panels that shine all round are cut along their longer side only.
- Six headlamps have rays of their own, those nearest the view. Of small lamps, aims and tool marks, 24 shine at once.
- A highlight on a back wall is worked out a cell at a time.

## Design choices

- **Tubes look different on every map that has one.** Three fans became an even wash. Reverse: **Lamps shine from their real shape** off, or `shape` 0 in the presets.
- **Highlights, wetness and reflections are on by default**, also on maps with no look of their own. Reverse: `gloss`, `wet`, `reflect` and `touch` 0 in `depth_air_presets.gd`. **As before · legacy** has them at 0.
- **The acrobat's fading copies are off.** Reverse: **Fading copies behind a fast runner** under Picture.
- **Headlamps cast shadows** and no longer shine through actors.
- DOOM2oo3 at `d50d6b6b` was read for offsets against scales in material tuning, a hot middle with spill, and widening a highlight where a normal is invented. No code was taken.
