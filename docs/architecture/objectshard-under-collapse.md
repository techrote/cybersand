---
title: ObjectShard under collapse
status: Current
document-kind: contract
scope: Shared Structures in the Workbench, authored support, ordinary collapse, foreground release and theatre
canonical-for: [objectshard-collapse, whole-world-census, displaced-liquid, displacement-block, laying-and-crumbling, loose-piece-capacity, rubble-share]
last-reviewed: 2026-12-29
related-documents: [workbench-mechanical-material.md, cumulative-workbench-mechanics.md, ../operations/collapse-theatre.md, ../operations/breakable-worlds.md]
---

# ObjectShard under collapse

What loose pieces of real material do when there are many of them, they land in
liquid, and they have to become part of the World again. Ownership is unchanged:
one native World owns cells, one Rapier space owns motion, and every cell has
one owner at a time.

## Who owns a foreground support?

The [Lab](../operations/breakable-worlds.md) edits the optional version 1
`structures` value in a start. Apply validates a detached copy while paused,
after collecting any outstanding turn. The GDExtension takes numeric values
and material witnesses into `StructuralPlan`. Godot retains the foreground
to bond association, the staged history, the saved start and the view.
There are at most 512 region rules, 512 material rules, 256 joins and 128
non-overlapping rectangular foreground assemblies. A physical rectangle
has at most 4,096 cells. These are construction limits. Runtime scheduling
and body slots remain session controls.

* The coordinator bakes exact fixed and isolated membership in two bytes
  per authored Play cell. A fixed mark roots existing coherent material.
  It confers no damage resistance. A join requires a real fixed A and a
  coherent B with the saved endpoint materials. Loss at either location
  retires the join even across a same-turn refill. Withdraw B as a root
  only after its last active tie and its own fixed mark are both absent.
  A moved joint gets a fresh key. The native attachment retains up to
  4,096 retired keys, then refuses changes. Restore reconstructs the start.
* Discovery checks zero-transfer perimeters cell by cell. The strain
  calculation remains an 8 × 8 block approximation. The load path follows a
  dominant carrier for at most 4,096 hops. It cannot give all reactions of
  a multiply supported beam. Redistribution and the three-point impact
  estimate are distinct from the Theatre's Pancake script. Explicit impact
  settings permit an ordinary sever of up to 8 × 8 cells at each probe.
* Foreground pixels use the piece material shader without a Play mask or
  collision body. The Vulkan cue intersects the covered pilot shape
  (up to 64 submitted parts) with clear Play texels. The conservative mask
  suppresses the cue in occupied fluid too. A local fade is optional.
* On release, retire the owned bonds before changing the picture. Visual
  fallout follows a 90-turn presentation track. Rear-layer wear is reported
  separately. Neither writes an impulse. Physical entry waits in front at
  reduced opacity until Play, moving masks and actor shapes clear. The
  coordinator reserves a material shard directly. The ordinary synchronized
  body handoff replaces the front picture with a generation-checked owner.
  A failed handoff after commitment holds the session. There is no retry
  that can emit a second piece. Restoring starts a fresh World.

The implementation spans `object_shard_structure.hpp`,
`object_shard_coordinator.cpp`, `object_shard_structure.inc`,
`workbench_structures_runtime.gd` and `workbench_foreground.gd`.
The admission, strain and coordinator tests exercise native ownership.
`test_workbench_structures_lab.gd` and `test_workbench_glasshouse.gd`
exercise the shared entry point.

## Which changes require fresh strain input?

The mutation journal flags a block on material change, including merged
worker writes. The bulk Wave merge flags its changed rectangle on material transitions. Thermal and timer changes alone cannot change that input.
The terrain row comparison still catches topology changes. For moving
occupancy, `World::masked_blocks` counts the actual covered cells in each
8 × 8 block. The coordinator compares the union of the previous and next
sets once per block, including vacated blocks and small pieces between
grid lines. Equal counts leave the moving weight unchanged. No global
distance limit, delayed split, change in settling cadence or early exit
from a live strain solve follows from that comparison.

The ledger's `strain_block_visits` counts block reads and
`strain_graph_builds` counts connectivity rebuilds. Neither measures a
fracture. The topology and strength passes can still reach an entire real
span. Editing root membership can explicitly reseed the census on Apply.

The 29 December 2026 WSL2 run used GCC 13.3.0 with `-O2` at
`37ea90698e` plus the Water regression committed in `0b3362868b`.
From the repository root use `make -j2 BUILD_DIR=/tmp/osh-native-tests
/tmp/osh-native-tests/test_object_shard_admission
/tmp/osh-native-tests/test_object_shard_coordinator`. The admission test passed
209,005 checks in its 120-second budget. Replacing just
`world_wave.inc` with the prior version failed the load refresh and
block read assertions. The coordinator passed 638,176 checks within
360 seconds. The standalone C++20 `test_object_shard_strain.cpp`
build with `-Inative/include` passed 232 checks within 60 seconds.

## When can I stop a support walk or reuse a release witness?

A continuous row proves support through a post only while that post
still reaches the lower boundary. The discovery owner retains at most
one such interval per row. A cut truncates or clears it. Every use
rechecks the post. A shorter search can move admission across a budgeted
physics boundary, so timed districts with active bodies keep the original
walk. See [Busy Worlds](../operations/destruction-at-scale.md) for the
six-room and unsupported-span controls.

A Ready part is one complete four-connected frontier. Its padded carrier
can use that fact until an edit invalidates it. Independent geometry,
surface bits and payload digest work joins before ownership changes.
Only the validated row-major member list drives contiguous World debits.
The original state, terrain and activation receipts still gate the live
body. The [source attestation](../audits/2026-12-29-busy-worlds-source-transition.md)
pins the debit and earlier Wave implementation. The [next transition](../audits/2026-12-29-active-water-source-transition.md) covers active depth handling.

During displacement planning, a local chunk cache expires before any
write. The first clear seed is retained while the search continues for
an empty cell in the same order. A reservation can be a surface without
being a vacancy. Liquid relief visits a vertical chain directly and
appends remaining cells to one bounded queue. Both the probe budget and
the distinct-mark limit can refuse a plan before any material moves.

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

## Why did lava leak out of a falling chamber?

A chamber falls faster than the lava in it, so its ceiling pushes lava down and its
floor drops away. The old rule sent a displaced cell to any cell the piece had just
left, up to 64 away, and that was often outside. With `set_keep_sides` (on for
ordinary Structures) a displaced cell is carried along by the face that reached it
and takes the nearest free cell on the same side of the wall, in the piece's own
frame. A liquid with no room beside it searches to its surface. A grain does the
same within a bound that grows with how much must be placed, so that a pebble does
not walk a whole heap. What still finds no room uses the old rule (`crowded_relocations`),
so keeping sides can never bring the freeze back.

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
| Shed | A part of at most `set_shed_limit` cells comes off | It never becomes a piece: it turns to rubble where it is |
| Speck | Crumbs hang on nothing | Every `set_speck_pace` ticks they shatter |
| Crumble | 64 cells or fewer, moving or not | Each cell becomes a grain: masonry to Stone, steel to Rust, glass to Cullet, timber to Ash |

For lay and crumble the desktop owner asks native for the current
immutable carriers. Each target still names a structural cell at a
specific incarnation, owner generation, pose and pair of geometry and
physics revisions. Native checks the request immediately before applying
it. A stale public frame cannot authorize an edit. M5 still uses its
fenced readback.

Returning, laying and crumbling are the same acknowledged transaction: the body is frozen, the World
is written, the terrain is read back, and only then is the body slot released.
Laying and crumbling happen only when something asks for them. A show may raise
the size limit with `object_shard_set_crumble_limit`; cells under a neighbour's
mask then come down at most 12 cells from where they were, or the whole request
is refused.

`set_rubble_keep` sets how many cells of every hundred that break are left as rubble,
by what broke them: crushed, shed or cut. The rest is destroyed and counted. It is
100 everywhere but in the theatre. Rubble made this way is Stone in state 2, which
runs like a powder; built Stone keeps standing.

## How does a local cut find real support?

The rooted survey remembers one proven continuous run from the bottom edge
per column. Removing a cell truncates that proof before discovery. Missing
proofs fall back to the existing frontier, including cross-chunk walks.
General strength rereads changed 8 × 8 blocks. It keeps routes when their
part counts, labelled faces and per-part strengths match. Interior cuts can
therefore change weight without rebuilding routes. Every answer still applies
the new weight, moving loads and blows. A changed port or strength rebuilds
the graph. During that rebuild the owner records two bytes per block for
horizontal and vertical contacts in section order. This lets the strength
worker measure uninterrupted contact depth without revisiting both blocks.
A block spanning chunks reads each stored cell at its own address. Adjacent sections sharing
a load path compete at yield, as described in [Breakable worlds](../operations/breakable-worlds.md#how-is-it-decided-what-gives).
The [scale evaluator](../operations/destruction-at-scale.md) separates solver work
from lost cells, body creation and motion.

## How many pieces may be loose?

16 to 256, chosen when Structures starts (**Loose pieces**, or `body_slots` in
`object_shard_attach`). Structures starts with 48. The arrays are sized once for the
ceiling (`OwnerReadback::kBodySlots`); the bounding-box total, transfer and exposure
budgets grow with the choice. The M5 laboratories still ask for 16.

## What makes many pieces affordable?

None of these changes a result. Each was checked by comparing every piece's pose
on every turn of an 800-turn collapse, and the World's material ledger, with the
code before it.

- A piece is drawn into the grid by rows of equal local cells instead of testing
  every cell of it against every World cell it might touch.
- Occupancy is composed once a segment, at the new poses, instead of twice.
- What the per-segment passes ask of a piece's material (fuel, open pockets,
  outline) is worked out once per material revision.
- Unchanged pieces share one frozen row between snapshots. Each changed
  terrain shape gets immediate solver readback. In Collapse, standing shapes
  are read in strided slices across a sweep of up to 16 rounds. A dense
  floor no longer puts every expensive read in one slice. The owner patches
  the live list only when the slot membership and order permit it. Ordinary
  single-round verification and M5 retain their full checks.
- Losing a surface cell of a part tied to the canvas edge no longer walks the
  whole part, if what surrounds the cell still touches itself around it.

On a World of millions of cells the cost has to follow what changed, not the size:

- A bit per 64 × 64 tile records hard edits. Rebuild consumes the union
  of those words, deferred bites and the tiles with former or current
  protected claims. Each live relocatable claim needs a matching payload
  and mutation witness even at an unchanged address. The coordinator
  bounds the overlay by the existing claim capacity. Partial edge tiles
  clip to the attachment and the standalone lab retains the full scan.
  Only matching runs in the preceding row extend a rectangle. The order
  of new rectangles and the identity of unchanged covers are preserved.
- A large capture seeds its private inventory before refreshing the contour.
  It keeps the pending cell evidence through validation and debits the World
  only after the existing checks succeed. Frontier finalisation is measured
  separately from budgeted visits.
- Wave Flow leaves alone what holds no Water and has none beside it. A dry chunk stirs
  its neighbours' Water only when it changed within two cells of them.
- Heavy liquids keep last tick's runs of every chunk that sleeps.
- Rectangles are compared only when the circles around them meet.
- A piece is painted into the grid as runs of cells. Listing them, looking at what they cover
  and composing the mask is cut into bands of rows for the World's idle workers. The result
  is the same for any number of workers.
- A pose or geometry change can invalidate ownership anywhere two masks
  overlap. With valid prior runs and at most a third of the old mask affected,
  the coordinator clears 64-cell words under old and new runs and replays
  intersecting runs in slot order. The scratch costs one byte per word and a
  slot list. Missing prior runs or wider movement use the full path. A failed
  partial paint cannot serve a retry.
- Even an unchanged pose samples live material. For a deep displacement
  search the owner caches 16 bounded chunk addresses only until preflight
  ends. The destination, wall-side, reservation and probe order stay intact.
  Composition limits each activity row to its marked span, including spill
  marks merged after worker completion. Acid, lava and fire can still keep
  a block active beside a stopped piece. With partial activity blocks the
  single-worker path uses ordinary cell composition instead of the band pass.
- Head Flow uses the previous row of liquid runs to bypass submerged
  candidates in the same traversal. A changed pool still levels on the same
  tick. There is no persistent dry certificate for a resting body.
- A piece remembers when its next cell is due. Until then its chemistry is not looked at.
- Growth is looked for only in chunks where something that grows was ever written.
- The strength answer's later parts are worked out by one helper thread beside the next turns
  (`beside.hpp`), and published on the turn they always were.
- Which cells a part has, and which of them a cut names, is answered by the library
  (`object_shard_fixed_cells`, `object_shard_terrain_since`), not cell by cell in script.
- Looks are sent only for chunks whose looks changed (`World::refresh_finishes`).
- Wave Flow walks each level of a column by itself. Rock between two levels too far apart to
  meet this round is not walked, and a dry row keeps its certificate until something is
  written there. A surface that rises takes the rows it needs above its window.
- On Vulkan a World of a million cells or more sends the card its changed tiles, not the whole
  picture (`rd_material_publisher.gd`). `CYBERSAND_MATERIAL_PUBLICATION=full` puts it back.

`CYBERSAND_OBJECT_SHARD_VERIFY_TERRAIN`, `CYBERSAND_WAVE_VERIFY_DRY_SKIP`,
`CYBERSAND_HEAD_FLOW_VERIFY_KEPT` and `CYBERSAND_WORLD_VERIFY_REST` make each check what it
left out and stop the program if it was wrong. The native suites pass with all of them on.

These are opt-in, because they do change a result or a contract:

- `object_shard_set_strength(on)`: [general strength](../operations/breakable-worlds.md#how-is-it-decided-what-gives).
- `object_shard_set_vent(on)`: displaced matter with no room anywhere is destroyed and
  booked, instead of stopping the piece. The search for room then ends at its budget; the
  motion is not refused for it.
- `set_wave_settling(ticks)`: Water no piece has moved through for that long loses its waves.
  The Workbench's lively Water has next to no damping of its own and would be solved for ever.
  Only the collapse settings ask for it: boats ground and refloat by the waves as they were.
- `Config::every_solid`: everything hard may come loose. The Workbench sets it together with
  `object_shard_drawing_stands`, that is for Breakable worlds. Without it only the materials
  that could always come loose do (`drawn_loose`), and the rest holds like fixed ground.
- `object_shard_set_burst(heat)`: [fuel bursts](../operations/breakable-worlds.md#do-gas-and-powder-explode).
- `intake` in the collapse settings: cells of bounding box and pieces taken in a turn. One
  large slab a turn, or two small ones: a slab's birth redraws the ground it leaves.
- `survey` (`object_shard_set_survey_share`): the search meters mutations and neighbour
  expansions and can continue in the next turn. A direct match at the edge or
  a proven post ends that walk before expanding neighbours. Such lookups,
  skipping invalid seeds and retiring a completed frontier can still cost
  work proportional to the cut or frontier. The share does not cap every
  visit or guarantee a wall-clock deadline. A large part comes loose a few turns after its cut,
  not in one long frame. What it finds is what the whole search finds. On the turn thread it
  waits for the World's worker, which does its share, and gets the next slab ready, after the tick.
- `ground_rounds`: every ground collider that changed is read back from the solver at once, as
  ever. Those that did not are read back in sixteen shares, one a turn, not all every turn.
- `falls` (served covers): the solver holds a piece's rectangles without a scene node for each
  (`cover_install`, `served_cover.gd`). A keeper node frees them with their body. The compact
  route still names nodes, and gets them back when it is used.
- `counts: false` (`count_physics`): the event meters of the Physics panel stand still while a
  World comes down. A World that counts makes every visit; one that does not leaves out visits
  to cells that could do nothing (`World::at_rest`). Both are the same World, tick for tick.
  With a live event counter the World bypasses this shortcut. Uncharged BlastLaminate,
  RetainedGlass, MeshConcrete, AblativeTile, CladdingPanel, LaggedPipe and
  JacketCable can now use the existing quiet-neighbour test within the
  same 24-slot limit. Every visit rechecks charge and eight neighbours. The full
  kernel handles a possible thermal or pair reaction, a nearby body, an
  edge or a missing table. See the [proof and exceptions](../audits/2026-12-29-cold-surfaces-source-transition.md).

- `object_shard_set_geometry_pace(ticks)` permits a bounded lag in the solver's
  outline and mass for a connected piece with at least 64 cells. The loss
  allowance is the remaining cell count divided by 64, clamped to 12–64.
  Collapse uses eight ticks. Inventory, occupancy and chemistry stay exact.
  Each removal tests whether the remaining cardinal neighbours still connect
  around that cell. Uncertain cases count islands before batching. A split
  bypasses pacing without forcing every other piece to rebuild.
- Ordinary served covers use `object_shard_pending_snapshot` for internal
  synchronization. The owner still receives every live inventory ID, changed
  rows needing a receipt and terrain. Public and frozen presentation frames
  keep their complete rows. The solver keeps a collider only if its actual
  placed geometry matches. Mass and native receipts still advance.
- Within a standing terrain tile the wake query subtracts the new coverage
  from the old, then intersects the lost cells with padded sleeping bounds.
  Repartitioning an unchanged floor cannot wake a load. The broad check for
  transformed pieces remains conservative. Explicit paused withdrawal still
  wakes stacked loads.
- Acid prepares transforms and two sets of 64 strip masks for one traversal.
  Their intersection is a conservative list of possible loose owners. Exact
  point tests, ambiguous overlaps, slot order and row-major reactions remain.
  The index expires with that acid pass.
- With a pace set, unchanged rectangles keep their solver slot. The compact route
  names shapes by their place in the cover, so it restores that order first.
- `overlap_alone` on the Structures controller: a scenario without actors lets
  the World step on its worker while the frame before it is drawn. Work between
  turns then belongs in `turn_finished`.
- Under the collapse settings the same holds on Windows with a pilot aboard, and a turn that
  costs over 7 ms (`DEAR_TURN`) has a frame to itself. The clock then runs slow, the picture does not.
  Such a turn is also waited for. Before, a turn that missed the next refresh by a millisecond
  lost all of it, the same picture was drawn again, and the pilot's hands were read half as often.

- With a pace set, every piece that is due reshapes on the same turn, and small bites
  out of the ground wait for it too. A survey of still-standing
  terrain after ordinary corrosion can group losses across up to three
  intervening turns at pace eight. An explicit cut requests survey at once.
  The separate connectivity check on an already loose piece does not wait
  for that terrain survey.
- Several small parts that turn to rubble in a row share one read of the pieces, and all that
  are loose at that moment go in one pass. A broken pane leaves hundreds.
- **One World update a turn** (Structures panel, on). The solver still takes its
  segments one after another, but the World makes room for the pieces once, where
  they end (`object_shard_set_motion_share`), because it moves once a turn itself.
  Two scripted mine routes ended in the same poses either way, for 20 to 30% less a
  turn. `--structures-each-segment` or the switch puts the old way back. A piece that
  is jammed goes back to where the turn began, not the segment.

The survey for loose parts keeps a record of what stands. A cell lost from it or added
to it changes the record in place when the cells around it settle the matter. Any other
loss is a cut: a walk starts beside it, goes down first, and stops at the edge of the
canvas or where another walk has been. A part that stands costs one path, and a loose one
its own size, never the World's. Several parts that stand may share a number; nothing
tells them apart by it. The walk runs on the World's worker after its tick. Small losses wait for each other for half the pace.

A pose set on a loose piece now reaches the solver at once. Before, it arrived at
the end of the frame, so the result depended on how many turns shared a frame.

## What does a blast do to a piece that is already loose?

What is solid of it within the radius turns to rubble where it is, cell for cell, turned as the
piece is (`Coordinator::blast_pieces`). The piece goes on as what is left, or as two. A piece
whose last change the solver has not taken yet is left for the next blast.

## What survives a restart?

Structures gives its World up only with the Main that made it. *Again*, *Restore start* and
switching Breakable off therefore make a new one, and it is given the four layers, the light, the
camera and the Breakable bar's settings with the Play cells (`_carried` in `shared_workbench.gd`).
The authored start says who flies. A layered map opened out of such a World goes the same way.

## What are the limits?

- 256 loose pieces, 512 by 512 cells of bounding box each. A larger part comes apart at
  its thinnest when strength is on, and stays where it is when it is off.
- A canvas of at most 16,777,216 cells, 8192 on a side. The Workbench builds 8,388,608.
- One cut takes at most 16,384 cells.
- A cover holds at most 160 rectangles (512 for the 16 pieces of the M5 laboratories).
  Over that, rows whose ends lie within a few cells share a box and small pits are
  bridged, instead of failing the World. Cells, mass and occupancy stay exact; only the
  solver's outline is coarser.
- Loose pieces rest on the canvas edge instead of leaving it.
- Laid pieces that touch become one part of the World. Something that must still
  fall has to be parted from them first.

## What differs on Windows without an OpenGL driver?

Windows then draws through ANGLE, which rewrites each shader for Direct3D. A palette
programme takes it half a minute or more to compile, inside one frame, so the World alone
gets one there. Loose pieces keep the plain shaded pictures instead of the World's own
grain and looks, and the brush preview shows tints instead of the finished picture. The
motion, the materials and the rules are the same. The driver name decides it
(`CyberPaletteShader.uses_bounded_crossfade`); OpenGL and Vulkan are not affected.

## Which tests hold this?

- `native/tests/test_quiet_cells.cpp`: a World that leaves out idle visits against one that
  makes them all, by hash at every tick, and the kept looks against the whole copy.
- `native/tests/test_wave_windows.cpp`: Water on many levels, against the literal column law.
- `godot/tests/test_served_cover.gd`: the solver holds the cover it was asked for, as scene
  nodes would have made it, and lets go of it with its body.
- `godot/tests/test_workbench_lit_start.gd`: on Vulkan, changed tiles make the whole picture.
- `native/tests/test_object_shard_coordinator.cpp`: rising liquid, laying at any
  angle, crumbling, crushing between neighbours, drawn cells against a
  square-by-square reference, overdue splits; `…_displacement_block.inc`: jams.
- `native/tests/test_object_shard_admission.cpp`: the record kept in place, with cells
  lost and gained, against a full search and a plain flood fill.
- The coordinator suite also has `a_long_search_is_shared_out`, `a_blast_breaks_what_is_already_loose`,
  `a_falling_chamber_keeps_its_liquid`, `workers_draw_the_same_mask`,
  `crumbs_on_nothing_are_loose_parts`, `a_brim_full_vessel_moves_only_if_it_may_vent`, `crushed_stone_slumps_and_built_stone_stands`.
- `godot/tests/test_workbench_rubble_forces.gd` (`--case=shove|thrust|torque|struck|buried`):
  a machine moves the wreck and the wreck moves, stops or buries the machine, each
  against the same run without the other.
- `godot/tests/test_workbench_wet_falls.gd`: one, eight and twelve slabs into
  liquid, twice each, with a later cut (`--case=eight`, `--case=twelve`).
