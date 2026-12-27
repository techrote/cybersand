---
title: GEN Places, the site planner
status: Current
document-kind: contract
scope: Schema-5 GEN recipes whose base is one plan of ground, rock, water, earthworks and buildings, drawn on four Workbench layers
canonical-for: [gen-places, generated-waterworks-hillside-buried-districts, generated-geology]
keywords: [GEN, places, site plan, waterworks, dam, aqueduct, hillside, retaining wall, foundation, buried district, geology, fault, strata, era, seed, seam, look]
last-reviewed: 2026-12-27
related-documents: [procedural-world-generation.md, architectural-generator.md, strata-workbench.md, ../architecture/shared-workbench-authoring-data.md, ../reference/configuration-reference.md, ../operations/breakable-worlds.md]
---

# GEN Places, the site planner

## What is it?

GEN's other base candidates ask one question per cell on a repeating lattice. `places` answers from one
plan. The plan fixes the ground, the rock, the water levels and the buildings together, so a wall knows what it
holds back and a basin knows where its water comes from.

- **Open it:** Workbench toolbar or Commands, **GEN Places**. A launcher takes `--places=SEED` or `--places=EXAMPLE`.
- **What you get:** four ordinary layers with authored looks. Paint, move, save and break them like any map.
- **Source:** [generation_places.hpp](../../native/include/cybersand/generation_places.hpp) and
  `native/src/generation_places*.{cpp,inc}`; Workbench side `godot/scripts/gen_places.gd` and `gen_places_dialog.gd`.

STRATA only stores and shows the layers. It decides nothing about the terrain.

## How is the land laid out?

The land is an endless strip, 1,024 cells deep. It is divided into districts of about 1,360 cells. A canvas is a
window onto it.

| Family | Rule that ties structure to ground |
|---|---|
| Waterworks | Water is held by a dam, brought over an aqueduct or pumped to a tower. Each basin then stands lower than the last by the same fall, and the last unit stands on the river it drains to |
| Hillside | The hill is cut into benches. Each step is a retaining wall with drained gravel behind it, and rock anchors once it is high. Storey height is chosen so an upper floor walks out onto the bench above |
| Buried | In soil, a box: piles socketed in rock, tie-backs, struts, real columns, a roof slab that carries the street. In rock, bolted arches with pillars of rock left between them |
| Open country | A gorge with a viaduct, a quarry cut in benches, or an abandoned mine |

Rules shared by all of them:

- **Footings go down until they find rock.** Deep ones become piles under a cap.
- **Cut and fill are different ground.** Where a yard stands above the old surface, the fill is tipped in layers.
- **Rock ignores the surface.** Beds fold, slip at faults and are cut by dykes. A cutting exposes whatever is there.
  A seed keeps one of four rock suites.
- **A service gallery joins every district to the next** at a shared level. Rock is left standing across it, or the
  upper ground would be cut off from the bedrock.
- **Three eras:** masonry, civic and concrete. Neighbours differ, and some buildings were raised or replaced by a later one.
- **Behind every facade there is a room.** Facades are solid Play cells; the room is on the layer behind.

## Do two neighbouring stretches of GEN Places meet without a seam?

Yes. A cell depends on the seed, the settings and its own coordinate, never on the window, chunk or order. The
native test joins narrow slices of four lands and compares every cell of all four planes. In the Workbench, **‹** and
**›** move by one canvas along the strip.

## Does reopening a saved GEN Places map generate over my hand edits?

No. Opening a stretch installs cells, and Save stores those cells, hand edits included. The start also keeps its recipe under
`gen_places`, only so the land can be continued. When a saved map of a stretch exists, the form offers **Open your
saved map** first. **Generate it afresh** must be ticked to replace it.

## How does it combine with the rest of GEN?

A places recipe is schema 5 / algorithm 6: schema 4 plus a `places` object, with `"candidate": "places"`. Brushes, guide
paths, modules, modifiers, hierarchy and hard overrides compose over the plan in their usual order. Fields measure depth
and slope from the planned ground. A cell that composition changes loses its look, because the look belonged to the old
material. [places-composed.json](../../examples/worldgen/places-composed.json) cuts a path and seams an ore body.

| `places` field | Range | Default |
|---|---|---|
| `x`, `width` | whole cells; width 64–8192 (Workbench form: 1024, 2048, 4096) | 0, 4096 |
| `families`: `waterworks`, `hillside`, `buried`, `wild` | weights 0–100; naming any leaves the unnamed out | 1, 1, 1, 0.45 |
| `eras`: `masonry`, `civic`, `concrete` | weights 0–100, same rule | 1, 1, 1 |
| `relief` / `scale` | 0.5–1.5 / 0.75–1.5 | 1 / 1 |
| `cladding` / `wear` / `water` | 0–1; water 0 leaves everything dry | 0.5 / 0.5 / 1 |

`CyberWorldGenerator.generate_places()` returns Play as 16-bit paint values, the other planes as rectangles to paint in
order, the districts and their anchors. An ordinary chunk request on the same recipe returns material IDs without looks.

## What are the limits?

- A rear layer holds 32,768 rectangles. The largest of 280 plans, 4,096 wide, used 26,459. An 8,192-wide window can
  exceed the limit, so the form does not offer it.
- The plan uses only basic arithmetic, so GCC and Clang builds give the same bytes. Both tests pin a digest. Changing a
  rule changes every recipe's result: raise `kPlacesVersion` and both digests together. Saved maps are unaffected.
- Water is drawn at rest. In 300 turns on six stretches only water surfaces moved.
- No route is planned or tested. Retaining walls, columns and rock ties can close a level.
- With Breakable on, large blocks of ground can come loose once their supports go, and the wall drawn behind goes with them.

## How do I check a change?

```sh
make worldgen-test                       # includes test_generation_places
make places-planes && build/places_planes OUT 77 0 4096 hillside=0
```

`godot/tests/test_gen_places.gd` covers the form, Save, reopening and standing still. Judge pictures only in lit Vulkan, at both
overview and game zoom, over several seeds. When something looks cheap, change the rule and look at the other seeds again.
