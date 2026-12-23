---
title: Full material and authoring pass
status: Current
document-kind: guide
scope: What local branch claude/full-material-authoring-renderer added after the reaction quality pass - 37 materials, authored looks, reference grids, rooms, kit, nine large maps, ride choice - with its evidence, choices and open defects
canonical-for: [full-material-pass, material-expansion-198-234, authored-looks, material-kit, exemplar-maps, map-ride-choice, gyrocube]
last-reviewed: 2026-12-23
related-documents: [reaction-quality.md, reaction-atlas.md, ../architecture/material-light-and-texture.md, ../systems/materials-and-rule-kernels.md, ../systems/workbench-actor-composition.md]
---

# Full material and authoring pass

## What is this pass, and which build does it describe?

It lives on the local branch `claude/full-material-authoring-renderer`, based on
the [reaction quality pass](reaction-quality.md) at
`d9059142d4a5ac46f9d3e127dc7fe789c0561ad2`. Nothing here is merged, published or a
promoted default. The committed Windows and Linux libraries are not replaced, so a
checkout needs a native build before it shows these rules. The renderer and the
Display panel have their own [contract](../architecture/material-light-and-texture.md).

## Which materials were added, and what are they for?

IDs 198 to 234 are appended. No earlier ID or meaning moved. Every one has picker
help (what to try, what to watch, what stops it) in
`godot/scripts/material_expansion_help.gd`, and a working and a failing example in
the grids.

| Family | Materials |
| --- | --- |
| Fuse and firebreak | Slow Match, Quick Match, Swell Board, Fire Char, Peat Block, Smother Sand |
| Heat and cold | Hearthstone, Chill Stone, Fusible Plate, Fusible Beads, Gas Vent |
| Containment | Powder Sieve, Glazed Lining, Soda Ash, Shatter Panel, Cullet, Swell Clay, Swollen Clay |
| Growth | Rich Loam, Spent Loam, Thirst Moss, Ember Bloom, Rust Lichen, Desalt Reed, Silkling, Silk |
| Senses | Moist Cell, Thermo Cell, Load Cell |
| Signal | Delay Cell, Pair Cell, Charge Bank, Signal Lamp |
| Actuators | Glow Plug, Shutter Cell, Shutter Slat, Auger Head |

Rules worth knowing before wiring anything:

- A pulse travels one cell a tick at most, about 55 cells a second. A runner does
  105. Put a sense beside what it sets off.
- A Load Cell feels powder on top of it, or a body up to 24 cells above or below.
  With Glass set under it, it sees a body up to 160 cells straight down. It reads
  body masks only, never far cells.
- A Signal Lamp fades in about three seconds. Beside a Memory Mesh that holds a
  pulse it stays lit and the world can sleep.
- A Shutter changes on every pulse. One Memory Mesh cell in its wire lets only the
  first through. Slats under a body that leans on the shutter now leave with the rest.
- A Glow Plug needs an open neighbour or fuel touching it, and cracks Shatter Panel.

## What is an authored look, and when is it lost?

A look is chosen when a cell is painted: 27 looks over nine base materials, listed
in `tools/material_finish/finishes.py`. It changes the drawing only. Collision,
reactions and the condition channel are those of the base material. The paint value
is `material | look << 8`.

A look survives save, fresh-process reopen, undo, redo, copy, fill, stamps and
tiles. It is dropped the moment the cell becomes another material, so repainting a
burnt cell does not bring the old look back. **Looks are for stationary work.** A
cell that moves, joins a detached shard or enters a persistent-area save shows the
plain base again. Older scenes open with no looks.

## What are the grids, rooms and kit?

| Item | Where | Evidence |
| --- | --- | --- |
| Standard grid, 42 pockets | `tools/reaction_atlas/grid_full.py standard` | Labels hold at 24 positions |
| Advanced grid, 36 pockets | `grid_full.py advanced` | Labels hold at 24 positions |
| Night Kiln, Crossed Cistern, Ash Garden | `tools/reaction_atlas/rooms.py` | Each runs as drawn and at two shifts; every listed interruption stops the last stage |
| Kit: 20 stamps and tiles | `godot/data/material_kit`, Creative panel | Paint, reopen, stamp and tile are cell-exact |

Each pocket has Run and Reset. They are ordinary paint edits; the reader judges the
result.

## Which large maps are there, and what can I ride?

Open them from Commands (`map.` actions) or the evaluator's `Maps` folder. Each is
an ordinary editable start with a Course. The dialog offers other rides.

| Map | Built for | Other rides | Played end to end with key presses |
| --- | --- | --- | --- |
| Blackout | Loose Cannon buggy | Gyrocube, Afterimage, Trials Rat, Vector Rush | Buggy, Gyrocube, Afterimage. Trials Rat was not finished: it needs leaning the script does not do |
| Gridlock Mine | Afterimage | Gyrocube, Vector Rush | Afterimage, Gyrocube |
| Deep Kernel | Afterimage | Gyrocube, Vector Rush | Afterimage, Gyrocube |
| Warhead Viaduct | Scout tank | Loose Cannon, Trials Rat, Gyrocube, Afterimage | Tank, Loose Cannon, Gyrocube, Afterimage |
| Reactor Run | Vector Rush | Barrel Rocket, Wisp, Rocketblade, Gyrocube | Vector Rush, Barrel Rocket. Wisp reached 7 of 10 |
| Null Garden | Afterimage | none | Afterimage, 11 of 11 |
| Slagline | Scout tank | none | Tank, 11 of 11 |
| Stack Nine | Wisp | none | Wisp, 8 of 8 |
| Blackwater Nine | Rescue boat | none | Not driven. Its gates were checked by floating a boat under each sense |

A ride not named in the last column is offered but unproven. Maps are drawn by
`tools/exemplar_maps`; see its [README](../../tools/exemplar_maps/README.md).

## What is the Gyrocube?

A new player rig (`gyrocube`), also the eighth choice in the Player Playground. It is separate from the older Gyrocrate so saved scenes
keep theirs. A and D spin it. Hold Space to wind the flywheel and release to launch;
Space again in the air spends it on one burst. Shift grips, so it rolls up walls and
along ceilings. C slams down. Vector Rush and Barrel Rocket can now also right
themselves with A or D when they lie on their backs.

## What was checked?

Windows player built from this source, TITAN RTX, 2026-12-23. The Atlas and bench
control is the unmodified reaction quality build.

| Check | Result |
| --- | --- |
| New kernel family | 401 checks, 0 failures |
| Main native suite | 215 passed, 51,299 state hashes agree with the per-byte oracle |
| Every separate native suite against the control | Same exit for all, plus the new suite |
| Atlas, 592 pockets | 68 differ in counts or timing, all in fire, heat and small life. Three verdicts changed, each from stuck or still running to burnt out |
| Fire and contact benches | Fire pockets shift within their own scatter; 107 other pockets unchanged |
| Affected Godot suites, headless, control and candidate side by side | 165 run. 134 pass here. 31 fail or time out in this harness on both builds; their error lines were compared and none is new |
| Liquid run receipts | The previous generation is frozen byte for byte; a measured MATERIAL-EXPANSION-23 successor is current |
| Appending the catalogue | With the 198-slot digests put back into this source, every frozen physical-state pin still holds, so only the policy field moved |

## Design choices

Each can be reversed on its own.

- **Lamps can stay lit.** A lamp beside a Memory Mesh holds its light. The
  alternative was a lamp that always fades, which left finished machines dark.
- **Load Cells feel vehicles.** Without this a map could not react to the player at
  all except by touch of powder. Reverse it by setting `kPlateReach` and `kEyeReach`
  to zero.
- **Looks do not follow moving cells.** Carrying them would cost memory in every
  moving record. Decorated walls lose their paint when they break off.
- **Stack Nine turns off impact damage and fuel use** for its craft, because it is a
  long climb and not a repair puzzle.
- **Machines in maps start under your control.** The older rigs normally start by
  running their own demonstration.

## What is still wrong?

- Boat handling is unfinished by owner instruction, so Blackwater Nine is unproven.
- Looks on moving cells, shards and persistent areas are not carried.
- The packaged reciprocal tool and native library identities still describe older
  source, so `check_repository.py` reports them until release binaries are rebuilt.
- Nothing was run on the GTX 1650 Super machine: no connection to it was available.
