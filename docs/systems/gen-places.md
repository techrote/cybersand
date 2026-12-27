---
title: GEN Places, the site planner
status: Current
document-kind: contract
scope: Schema-5 GEN recipes whose base is one plan of ground, rock, water, earthworks and buildings, drawn on four Workbench layers
canonical-for: [gen-places, generated-districts, generated-geology, generated-construction]
keywords: [GEN, places, site plan, waterworks, dam, aqueduct, hillside, retaining wall, foundation, buried district, power station, penstock, viaduct, bridge, harbour, dry dock, colliery, mine, geology, fault, strata, era, load path, seed, seam, look]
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

The land is an endless strip, 1,024 cells deep, divided into districts of roughly 730 to 1,990 cells. A canvas is a window
onto it. Each district has a family, a way of building that family, and an era. High and low ends of the ground follow
from both neighbours.

| Family | Ways of building it | Rule that ties structure to ground |
|---|---|---|
| Waterworks | dam, aqueduct, tower | Each basin stands lower than the last by the same fall; the last unit stands on the river |
| Hillside | sheds, terraces, mill | Benches held by retaining walls. Terraces have rooms inside those walls. A level road at the toe drains and serves the workings |
| Buried | box, court, well, chambers | Depth of soil over rock decides: braced box, terraces open to the sky, a round shaft, or separate chambers |
| Power | pipes, mountain, two-stations, cascade | A lake on the cliff, a hall at its foot. In sound rock the drop and the hall go inside |
| Crossing | arches, rib, cantilever, stayed | Pier spacing follows the depth of the valley and avoids the river; abutments go down to rock |
| Harbour | dry-dock, pier, slip | Quay walls are tied back, decks stand on piles, the dock is dug lower than the sea behind one gate |
| Colliery | pit, drift, engine-house | Shafts and roads go where the seams or veins are |
| Open country | gorge, quarry, crag | Little is built |

## What is underground, and why there?

Nothing runs at a fixed depth, and no corridor crosses the country.

- **Seams** (coal, peat, chalk, marble) are followed along their fold, with pillars left standing, waste behind the face,
  and a heading at each fault that looks for the seam on the other side. **Dykes** are taken out floor by floor.
- **Chambers** go to the depth with the best rock over them. Sound rock gives a broad bolted cavern, doubtful rock a
  ribbed arch, soft ground short bays on piers or props.
- **Tunnels** are ringed where the ground is loose and bare where it is sound. A minority of neighbours share one, at a
  level both agree on; the rest of the height is made up in a shaft.
- **Rock** differs by seed: four suites of cover beds, three kinds of old rock, how high the old rock stands, its dip,
  dykes, veins and one water table.

## How are the buildings made?

- **One grid** carries each building. Columns, footings, facade piers and the windows of both long walls stand on it, so a
  cut opens onto rooms that belong to that facade.
- **Every building carries itself.** End walls and one line in roughly every 120 cells run unbroken to the footing. A
  doorway in such a wall is drawn as a shut leaf: remove it to pass. Long tunnels keep a bulkhead or a rock pillar about
  every 210 cells.
- **Eras differ in construction.** Masonry: walls that thicken downwards, brick arches between iron joists, stepped
  footings, iron ties. Civic: steel frame behind cut stone, riveted beams, grillage footings. Concrete: flat plates on
  flared columns, long bays, coloured panels, bored piles.
- **Later work shows.** Storeys added by another era stand on a girder with columns of their own down through the old
  rooms. Bays are rebuilt, windows walled up, spalled concrete refaced.

## How do I decide what stands where?

In the form, each district has three lists above its part of the picture: family, way of building, era. **Seed decides**
gives a choice back. A settled choice stays when the seed changes, so one programme can be tried on other land. Settling
a district leaves its boundaries alone and changes nothing further off than next door.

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
| `families`: `waterworks`, `hillside`, `buried`, `wild`, `power`, `crossing`, `harbour`, `colliery` | weights 0–100; naming any leaves the unnamed out | 1, 1, 1, 0.4, 1, 0.8, 0.8, 0.8 |
| `eras`: `masonry`, `civic`, `concrete` | weights 0–100, same rule | 1, 1, 1 |
| `relief` / `scale` | 0.5–1.5 / 0.75–1.5 | 1 / 1 |
| `cladding` / `wear` / `water` | 0–1; water 0 leaves everything dry | 0.5 / 0.5 / 1 |
| `skyline` | 0.5–1.75, storeys | 1 |
| `rock` | 0 deep soft ground, 1 hard rock near the surface | 0.5 |
| `depth` | 0–1, how much is dug below and how often districts are joined | 0.5 |
| `mixing` | 0–1, how much was added or replaced by another era | 0.5 |
| `districts` | up to 64 settled districts by number: `{"3": {"family": "power", "form": "mountain", "era": "civic"}}`; a form needs its family | none |

The planner keeps a 16-bit material ID and the look beside it. Only `places_wire()` in the Godot adapter and `narrow()` in the
native tool know the two-byte form this Workbench stores, and both refuse an ID above 255 by name.

`CyberWorldGenerator.generate_places()` returns Play as 16-bit paint values, the other planes as rectangles to paint in
order, the districts and their anchors. An ordinary chunk request on the same recipe returns material IDs without looks.

## What are the limits?

- A rear layer holds 32,768 rectangles. The largest of 192 plans, 4,096 wide, used 25,306. An 8,192-wide window can
  exceed the limit, so the form does not offer it.
- The plan uses only basic arithmetic, so GCC and Clang builds give the same bytes. Both tests pin a digest. Changing a
  rule changes every recipe's result: raise `kPlacesVersion` and both digests together. Saved maps are unaffected.
- Water is drawn at rest. In 300 turns on the eight examples no solid cell moved. Deep harbours slosh and settle a few cells
  lower, because deep water compresses.
- Recipes written before planner version 2 lay out other land now. Maps saved from them open unchanged; the form says that
  land made beside them will not meet.
- No route is planned or tested. Carrying walls, shut doors and bulkheads close levels until you open them.
- With Breakable on, a building falls when its carrying lines go. Its rooms stay visible for as long as the frame around them stands.

## How do I check a change?

```sh
make worldgen-test                       # includes test_generation_places; name one part to run it alone: windows, slices, sound, plan, ground, pins, compose, golden
make places-planes && build/places_planes OUT 77 0 4096 rock=1 pin1=4,1,1
```

`godot/tests/test_gen_places.gd` covers the form, Save, reopening and standing still. Judge pictures only in lit Vulkan, at both
overview and game zoom, over several seeds. When something looks cheap, change the rule and look at the other seeds again.
