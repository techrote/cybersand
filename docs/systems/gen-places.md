---
title: GEN Places, the site planner
status: Current
document-kind: contract
scope: Schema-5 GEN recipes whose base is one plan of ground, rock, water, earthworks and buildings, drawn on four Workbench layers
canonical-for: [gen-places, generated-districts, generated-geology, generated-construction]
keywords: [GEN, places, site plan, waterworks, dam, aqueduct, hillside, retaining wall, foundation, buried district, power station, penstock, viaduct, bridge, harbour, dry dock, colliery, mine, geology, fault, strata, era, load path, seed, seam, look]
last-reviewed: 2026-12-27
related-documents: [gen-places-modules.md, procedural-world-generation.md, architectural-generator.md, strata-workbench.md, ../architecture/shared-workbench-authoring-data.md, ../reference/configuration-reference.md, ../operations/breakable-worlds.md]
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

What stands in a district is data: modules, sockets and rules that a recipe can extend or replace. See
[GEN Places modules, rules and kinds of place](gen-places-modules.md).

## Which editable maps use Places?

Choose **Maps** and search for the name. Each opens paused in Observer with four saved layers, no route and no pilot. Coordinates count cells from the top left, including the sky. Use Rulers to locate a detail and zoom in before making a small cut.

| Map and recipe | Site | Try this |
|---|---|---|
| [Caldera Works](../../examples/worldgen/places-caldera.json) | Seed 113, x −340, 2560 × 1280. A masonry works between two wild districts. | Reactions. Put a Spark at (1028, 698) just above the brass pedestal. Run the sluice and inspect the lava below. The shutter occupies (1044, 723), 12 × 84. |
| [Last Shelter](../../examples/worldgen/places-bunker.json) | Seed 100, x −960, 4096 × 1024. A concrete shelter hanging over a lake. | Breakable. Cut through the steel straps at x 1937, 2018 and 2100 on row 620. The eastern plug at (2694, 503) separates a flooded passage from the wards. |
| [R&D Tower](../../examples/worldgen/places-tower.json) | Seed 1, x −288, 2560 × 2048. Stacked labs above the original headquarters. | Breakable. Cross the diagonal and four uprights at row 522 from x 725 to 1170. The acid vessel at (1201, 1131) and cellar water tanks below row 1649 offer smaller experiments. |

Save under a new name and use **My starts** to keep painted changes. In Breakable use **Again** to return to the start. The recipe records how the site began. Opening a map reads the packed cells and rectangles directly. Only requesting a new plan redraws them.

The Last Shelter recipe still uses the hanging concrete variant. The initial waterline in the tilted ward now meets its rising floor. The wet gallery shares its level with the cave. Compared with the recovered map at `618b103693`, the update changes only starting water cells at x 1375–1583 on rows 561–564 and x 2708–2853 on row 503. All three decorative planes are unchanged.

To rebuild the pairs from source run `make places-planes` then `python3 tools/gen_places/flagships.py build/places_planes` on Linux. [The manifest](../../tools/gen_places/flagships.json) sets the view, title and recipe. The files under `godot/data/exemplar_maps` use the version 2 map format with a compressed Play plane, little-endian 16-bit IDs and a separate finish byte. A saved change to a map leaves the shipped files alone.

## How do the L and XL sites work?

The original three maps are Classic. Their shipped files and ordinary recipes stay unchanged.
The six other starts each use a **finite** drawing in planner 3. `places.edition` names
`caldera-l`, `caldera-xl`, `bunker-l`, `bunker-xl`, `tower-l` or `tower-xl`. They use
`x = 0`, the width and sky from the [source recipes](../../examples/worldgen), and
a seed. Changing the seed varies dressing within the same composition. Each site's
rooms, attachments and structural joints are laid out together. They have no
pinnable neighbours. Arbitrary district weights or landform settings on a finite
drawing are refused by the Workbench generator. Use Examples to switch back to
ordinary district planning.

**GEN Places → Find room or assembly** searches the original room inventory
on an installed edition. **Frame + select** frames that rectangle on the current
map. Copy from the active plane to reuse the parts, or edit directly. The survey
stays at its original coordinates if you move a room. Opening this tool leaves the
drawing and recipe alone. Generate it afresh previews the seed without your edits.

The [site registry](../../native/src/generation_places_editions.inc) supplies drawings
to the same native Plan as other Places. `parts()` asks the same builders to survey
a zero-area canvas. The inventory uses canvas coordinates after export. Raster
windows convert sky just once. The near and service drawings share the same
registration, while the far silhouette has parallax. None of them carries
load. The native fixtures include room bounds and slices through joints
(`build/test_generation_places editions`). The packaging tool writes each matching
survey in `godot/data/places`. Run [compare_sites.py](../../tools/gen_places/compare_sites.py)
against the pairs to measure space and built footprint. The Classic survey is
manual and approximate. A counted space is an installed room or functional
assembly, including service shafts and transfers. Identically equipped rooms
can recur in different suites. Labels are descriptive, not a measure of novelty.
The footprint counts the union of surveyed spaces plus eight cells of shell
where construction stock actually occurs on Play or either near plane. Sky,
backdrops, bare geology and fluid alone contribute nothing.

### How can I check an edition?

Use the [portable harness](../../tools/windows/material_district_play.py) with
`Evaluator OUTPUT tower-xl` and a fresh output directory. Choose `--trial edit`
for a coated stroke, save, load, regeneration comparison and cancellation.
For a collapse use `--trial skin` and `--trial release` separately. Add
`--timing` to measure live turns and frame intervals without taking pictures.
`caldera-xl --trial bypass` erases both relief plugs while paused and reads
the two circuits on the same World after 1,080 turns.

Windows development preflight on 27 December 2026 used Godot 4.7
`5b4e0cb0f`, Vulkan Forward+ on TITAN RTX, and development extension SHA-256
`313401e6fb7c14fa82a9e04de195b4816a2b3852e4c0f5373a2a15d3fa89857c`.
With the drawings at `aecefecf90` and the new Workbench checks, all six
reopened with the 310/91 stroke. Regeneration matched Play and all three
ordered rectangle streams. Both relief circuits transferred stock, and
the Tower XL hanger released one 8,075-cell body at first. The three
transfer cuts released six carrying 179,240 structural cells by turn 56.
The two damaged rear images matched GPU readback before Again. These are
scripted development observations. The package records its own runtime
pair and each run writes a separate lifetime receipt.

## How is the land laid out?

The land is an endless strip, 1,024 cells deep, divided into districts of roughly 730 to 1,990 cells. A canvas is a window
onto it. Each district has a family, a way of building that family, and an era. High and low ends of the ground follow
from both neighbours.

| Family | Variants | Landform, and what ties it to the ground |
|---|---|---|
| Waterworks | dam, aqueduct, tower | `basins`: each stands lower than the last by the same fall; the last unit stands on the river |
| Hillside | sheds, terraces, mill, *old-mill, garden-terraces* | `benches`, each held by the wall behind it. Frames have a floor level with the bench above; a skip road runs from the great mass to the yard, and what is built under it stays under it |
| Buried | box, court, well, chambers | `dug`: depth of soil over rock decides which |
| Power | pipes, mountain, two-stations, cascade, *old-hall* | `cliff`: a lake, a drop and a river. Later plant stands on the piers of the old machine house |
| Crossing | arches, rib, cantilever, stayed | `valley`: pier spacing follows its depth and avoids the river |
| Harbour | dry-dock, pier, slip, *old-port* | `quay`: a gantry spans the dock, a platform stands in the sea, a tower crane reaches over the hull |
| Colliery | pit, drift, engine-house | `pithead`: shafts and roads go where the seams or veins are |
| Open country | gorge, quarry, crag | `wild`: little is built |
| Caldera works | works, drowned, breach | `caldera` cuts a crater, its terraces and a high rim into the rock |
| Bunker | hanging, drift, silo | `shelter` hollows out a cave and casts a civil defence shell |
| Research tower | stacked, slab-and-spine, terraces, unfinished | `campus` levels a site and extends the city above the ordinary strip |

The variants in italics are the houses of planner version 2, kept as choices. The seed picks them less often.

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

- **A large old thing, and what was built on it.** A `hold` is a mass of piers and openings, some closed since. A `cage` is a
  steel frame of uneven bays standing on those piers. A `pod` is one small room held by brackets, hangers or legs. These
  are modules like any other: rules decide whether and where they meet.
- **Every part carries itself.** Columns stand over piers and piers over footings. An ordinary `house` keeps one line in
  roughly every 120 cells unbroken; its doorway is a shut leaf: remove it to pass. Tunnels keep a bulkhead every 210 cells or so.
- **Openings tell what is behind them.** Stores are nearly blind, plant breathes through louvres, people get windows. Some
  have been closed since, in newer work.
- **Periods differ in construction.** Masonry: bearing walls, brick arches, stepped footings, iron ties. Riveted (`civic`): plate,
  brick or concrete between steel, deep beams, grillage footings. Concrete: flat plates on flared columns, bored piles.
- **Weathering has causes.** Dirt runs down from ledges, soot rises from flues, and weed and rust follow the real water line.
- **Services go somewhere.** Machines state what they give and need. Runs stay on walls, go round openings and join into trunks.

## How do I decide what stands where?

In the preview, each district has three lists above the picture for family, way of building and era. **Seed decides**
gives a choice back. A settled choice stays when the seed changes, so one programme can be tried on other land. Settling
a district leaves its boundaries alone and changes nothing further off than next door.

## Do two neighbouring stretches of GEN Places meet without a seam?

Yes. A cell depends on the seed, the settings and its own coordinate, never on the window, chunk or order. The
native test joins narrow slices of four lands and compares every cell of all four planes. In the Workbench, **‹** and
**›** move by one canvas along the strip.

## Does reopening a saved GEN Places map generate over my hand edits?

No. **Save start** stores the actual cells, including hand edits. The start also keeps its recipe under
`gen_places` so the land can be continued. Opening the form on an installed map leaves its cells alone.
**Return to map** requires no planning. Tick **Generate it afresh** for a preview of the original recipe. A
changed recipe previews a new stretch. **Open in Workbench** replaces the map, including unsaved edits.
A stretch already saved in its suggested slot offers **Open your saved map** first.
See [editing and reopening](../operations/gen-places-workbench-handover.md) for saved names and catalogue order.

## How does it combine with the rest of GEN?

A places recipe is schema 5 / algorithm 6: schema 4 plus a `places` object, with `"candidate": "places"`. Brushes, guide
paths, modules, modifiers, hierarchy and hard overrides compose over the plan in their usual order. Fields measure depth
and slope from the planned ground. A cell that composition changes loses its look, because the look belonged to the old
material. [places-composed.json](../../examples/worldgen/places-composed.json) cuts a path and seams an ore body.

| `places` field | Range | Default |
|---|---|---|
| `x`, `width` | whole-cell x from −1,000,000 to 1,000,000. Workbench keeps widths 512–8192 in steps of 64, including sizes outside the presets | 0, 4096 |
| `sky` | 0–1024 extra rows in steps of 64 above the normal 1024. Width × total height must fit 8,388,608 cells | 0 |
| `planner` | The planner that produced this map. Explicit incompatible versions cannot generate a new stretch | stamped 3 on generation |
| `families`: `waterworks`, `hillside`, `buried`, `wild`, `power`, `crossing`, `harbour`, `colliery` | weights 0–100, also for caldera, bunker, tower and custom families. Naming any leaves the unnamed out | 1, 1, 1, 0.4, 1, 0.8, 0.8, 0.8 |
| `eras`: `masonry`, `civic`, `concrete` | weights 0–100, same rule | 1, 1, 1 |
| `relief` / `scale` | 0.5–1.5 / 0.75–1.5 | 1 / 1 |
| `cladding` / `wear` / `water` | 0–1; water 0 leaves everything dry | 0.5 / 0.5 / 1 |
| `skyline` | 0.5–1.75, storeys | 1 |
| `rock` | 0 deep soft ground, 1 hard rock near the surface | 0.5 |
| `depth` | 0–1, how much is dug below and how often districts are joined | 0.5 |
| `mixing` | 0–1, how much was added or replaced by another era | 0.5 |
| `catalogue` | an author's own modules, styles, services and kinds of place, see [modules](gen-places-modules.md) | none |
| `districts` | up to 64 settled districts by number: `{"3": {"family": "power", "form": "mountain", "era": "civic"}}`; a form needs its family | none |

The planner keeps a 16-bit material ID and the finish beside it, `id | finish << 16`. That is the Workbench's own authored
paint value, so nothing is converted on the way out: any catalogue material can be placed with any finish made for it. An ID
that is not in the catalogue, or a finish that belongs to another material, is refused by name.

A style, module or override names its stock in one of four ways: a paint from the catalogue's list (`"concrete"`), a material
by its canonical name (`"boiler-scale"`), a material by number (`256`), or a pair with a finish (`["boiler-scale", 81]`).

`CyberWorldGenerator.generate_places()` returns Play as three bytes per cell (ID low, ID high, finish), the other planes as rectangles to paint in
order, the districts and their anchors. An ordinary chunk request on the same recipe returns material IDs without looks.

## What are the limits?

- A rear layer holds 32,768 rectangles. The largest of 192 plans, 4,096 wide, used 26,207. An 8,192-wide window can
  exceed the limit, so the form omits that preset. An imported recipe still keeps its width.
- The plan uses only basic arithmetic, so GCC and Clang builds give the same bytes. Both tests pin a digest. Changing a
  rule changes every recipe's result: raise `kPlacesVersion` and both digests together. Saved maps are unaffected.
- Water is drawn at rest. In 300 turns on the eight examples no solid cell moved. Deep harbours slosh and settle a few cells
  lower, because deep water compresses.
- Recipes written for planner version 1 or 2 lay out other land now. Maps saved from them open unchanged; the form says that
  land made beside them will not meet.
- No route is planned or tested. Carrying walls, shut doors and bulkheads close levels until you open them.
- With Breakable on, a building falls when its carrying lines go. Its rooms stay visible for as long as the frame around them stands.

## How do I check a change?

```sh
make worldgen-test                       # includes test_generation_places; name one part to run it alone: windows, slices, sound, plan, ground, pins, documents, open, mix, loads, registries, compose, golden
make places-planes && build/places_planes OUT 77 0 4096 rock=1 pin1=4,1,1
```

`godot/tests/test_gen_places.gd` covers the form, Save, reopening and standing still.
`godot/tests/test_gen_places_reopen.gd` exercises an earlier authored file, custom catalogue dependencies,
non-preset dimensions and a coated edit across a named save. Judge pictures only in lit Vulkan, at both
overview and game zoom, over several seeds. When something looks cheap, change the rule and look at the other seeds again.
