---
title: ObjectShard under collapse
status: Experimental
document-kind: architecture
scope: Shared Structures in the Workbench; draft branch claude/collapse-theatre
canonical-for: [objectshard-collapse, displaced-liquid, displacement-block, laying-and-crumbling]
last-reviewed: 2026-12-24
related-documents: [workbench-mechanical-material.md, cumulative-workbench-mechanics.md, ../operations/collapse-theatre.md]
---

# ObjectShard under collapse

What loose pieces of real material do when there are many of them, they land in
liquid, and they have to become part of the World again. Ownership is unchanged:
one native World owns cells, one Rapier space owns motion, and every cell has
one owner at a time.

## Why did a slab in deep water stop the World?

A sinking piece has to put the liquid in front of it somewhere. The planner
looked for an empty cell within 64 cells of each displaced one. Under more than
64 cells of liquid there is none, so the plan was refused and the World held.
Nothing had been jammed: the free surface was simply further away.

Displaced cells that find no empty cell nearby are now solved together
(`relieve_displacement`). The search goes outward from all of them at once
through connected movable material, and each connected group gets as many surface
cells as it has cells to place. Between two liquids each layer moves up by one,
so no parcel passes through another. Nothing crosses a wall or another piece.
The search shares the plan's probe budget.

## What happens to a piece that really is jammed?

It stops; the World does not. When a pose has no legal place for the material in
front of it, that piece alone goes back to its last committed pose, which is
known to be legal, with half its speed the first time and none the second
(`set_displacement_block`, armed only by the segment commit that can restore the
solver). The solver body is restored to exactly that pose before the next step.
A blocked piece is reported in `contact_arrests` with `confined`. A truly closed
pocket still refuses; the native test that expected it still does.

## How does a piece go back to the World?

| Action | When | What happens |
|---|---|---|
| Return (unchanged) | At rest, on a quarter turn | Cells go back exactly where they are |
| Lay | At rest at any angle, on hard ground | Three shears turn the piece onto the grid, one cell for one. Loose material in its way moves into the cells its body gives up. It is marked laid: it stays put although nothing ties it down, until a cell of it or beside it goes |
| Crumble | 64 cells or fewer, moving or not | Each cell becomes a grain: masonry to Stone, steel to Rust, glass to Cullet, timber to Ash |

All three are the same acknowledged transaction: the body is frozen, the World
is written, the terrain is read back, and only then is the body slot released.
Laying and crumbling happen only when something asks for them. A show may raise
the size limit with `object_shard_set_crumble_limit`; cells under a neighbour's
mask then come down at most 12 cells from where they were, or the whole request
is refused.

## What makes many pieces affordable?

None of these changes a result. Each was checked by comparing every piece's pose
on every turn of an 800-turn collapse, and the World's material ledger, with the
code before it.

- A piece is drawn into the grid by rows of equal local cells instead of testing
  every cell of it against every World cell it might touch.
- Occupancy is composed once a segment, at the new poses, instead of twice.
- What the per-segment passes ask of a piece's material (fuel, open pockets,
  outline) is worked out once per material revision.
- Unchanged pieces share one frozen row between snapshots; unchanged terrain
  tiles are neither rebuilt nor re-verified. Every terrain collider is still read
  back from the solver once before each step.
- Losing a surface cell of a part tied to the canvas edge no longer walks the
  whole part, if what surrounds the cell still touches itself around it.

These are opt-in, because they do change a result or a contract:

- `object_shard_set_geometry_pace(ticks)`: a piece that lost at most 12 cells may
  wait up to that many ticks for its new collision cover. Cells, inventory,
  occupancy and chemistry stay exact; only the solver's outline and mass lag.
  A piece already in two islands never waits.
- With a pace set, unchanged rectangles keep their solver slot. The compact route
  names shapes by their place in the cover, so it restores that order first.
- `overlap_alone` on the Structures controller: a scenario without actors lets
  the World step on its worker while the frame before it is drawn. Work between
  turns then belongs in `turn_finished`.

A pose set on a loose piece now reaches the solver at once. Before, it arrived at
the end of the frame, so the result depended on how many turns shared a frame.

## What are the limits?

- 16 loose pieces, 16,384 cells of bounding box each.
- 131,072 cells of bounding box together. It was 65,536, which nine tower floors
  used up while seven body slots were free.
- A cover of more than 512 rectangles bridges small pits instead of failing the
  World. Cells, mass and occupancy stay exact; only the solver's outline is coarser.
- Loose pieces rest on the canvas edge instead of leaving it.
- Laid pieces that touch become one part of the World. Something that must still
  fall has to be parted from them first.

## Which tests hold this?

- `native/tests/test_object_shard_coordinator.cpp`: rising liquid, laying at any
  angle, crumbling, crushing between neighbours, drawn cells against a
  square-by-square reference, overdue splits; `…_displacement_block.inc`: jams.
- `native/tests/test_object_shard_admission.cpp`: the surface shortcut against a
  full search and a plain flood fill.
- `godot/tests/test_workbench_wet_falls.gd`: one, eight and twelve slabs into
  liquid, twice each, with a later cut (`--case=eight`, `--case=twelve`).
