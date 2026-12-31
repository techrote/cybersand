---
title: Breakable worlds
status: Current
document-kind: guide
scope: Breakable, the Structures and Mechanics Lab, foreground assemblies, Glasshouse, demolition worlds and detached surfaces in the Workbench
canonical-for: [breakable-world, general-strength, breakable-world-maps, world-sample-sheets, objectshard-stress-canvas, back-walls, fuel-bursts, structures-lab-authoring, glasshouse-matched-drop]
last-reviewed: 2026-12-30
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

Breakable and Collapse Theatre share the `COLLAPSE` settings in
`workbench_mechanical_controller.gd`. Ordinary canvases use native support
redistribution. The Theatre's Pancake module and joint model belongs to
that set piece.

Here everything hard can come loose. **Structures** without Breakable keeps to the older, shorter
list (wood, brick, concrete, granite, steel, tiles, glass), and everything else holds like
ground. Earlier maps and jobs hang their loads from such materials.

## How do I build a suspended deck in the Structures & Mechanics Lab?

Pause and open **Structures / Mechanics…** or **Lab** on the Breakable bar.
Choose **Idle** to use normal canvas tools while the Lab stays open.

1. Paint a steel rail above a deck on Play. Leave clearance underneath and
   at both ends. In **Author → Fixed to hull**, drag over the rail. Marked
   structural cells stay rooted while present. Neighbours can still detach.
   Blast and corrosion use ordinary material rules. Losing an endpoint
   retires its join even if material later fills the hole.
2. Choose **Join** and drag from a fixed rail cell A to deck cell B. Repeat
   at the other end. A side brace uses the same two endpoints. Ordinary
   contact from below still supports a deck. These ties have a load limit
   but no cable swing or separate tension law.
3. **Pick** cycles through overlapping targets. The selector lists every
   join and box. Use **Rename**, **Redraw**, **Duplicate** or **Remove**.
   **Copy → Paste** places settings at a new origin. A copied foreground
   panel gets fresh keys for its copied bonds. Play paint stays put.
   Pink endpoints and warnings flag lost or mismatched connections.
   Repair the material and redraw the join.
4. **Inspect** reports available loads and the dominant support path in
   8-cell blocks. **Why did this fall?** shows the last recorded support
   loss, overload, direct impact or fallout event. It cannot reconstruct
   every simultaneous break. Toggle **Play collision** for sampled fixed
   terrain and loose bounds, **Connections** for ties and regions, and
   **Occlusion** for authored front boxes.

### Which settings win when I paint a seam?

Drag **Author → Region** around a bay. In **Tune**, check only the fields
to override. Each value comes from the explicit join or foreground body,
then the last covering region that sets it, then **Rule for picked material**,
**Map defaults** and the engine. Inspect shows its source. A checked ×1
resets a multiplier. Every region also sets its own Fixed switch.

**Strength** raises capacity. Higher **Bending** makes leverage matter more.
**Load transfer** ranges from 0 to 1. A reduced value weakens a connection.
Zero on a region isolates its perimeter without carving a gap. An explicit
join can still bridge the seam. **Impact onset** measures speed lost in a
turn in cells/s. **Impact transfer** controls the share passed to the floor.
Three probes under the moving body approximate a strike. Explicit impact
tuning enables local punching failure when the blow exceeds capacity.
**Mass**, **Inertia** and centre offsets apply on body creation using the
first structural cell in row order. Pause and pick a moving slab in Inspect.
**Tune body source** stages a one-cell override at the original capture
location or selects its foreground panel. Check the local centre, mass and
inertia on the live body. Apply and restore before testing the next release.
The shortcut is unavailable for split children and unverified geometry.
A region stays in the start even if its material changes. Motor torque stays
in actor settings.

**Undo** and **Redo** stage Lab edits. **Apply** updates the start and
active mechanics while paused. **Try live** changes only this experiment.
Use **Revert → Apply** to restore authored values. **Save start** keeps
applied construction, including the original layers. Live cuts, poses and
**Advanced** scheduling stay out of the file. Starts without the optional
`structures` field retain ordinary Breakable behaviour. See
`workbench_structures_document.gd::effective` and
`workbench_structures_lab.gd::apply_draft` under `godot/scripts/`.

## How do I attach a foreground panel and release it into Play?

Drag **Author → Foreground**, then choose **Front material**. By default
actors pass through it. Use **Link / unlink** to assign a real
join to the panel. Overlap alone carries nothing. Independently check
**Physical fallout** for solid material, up to 4,096 cells with
one cell of clearance from the canvas edges. Apply, then choose the
panel in **Inspect → Release** or cut its last bond.

| Glasshouse target | Carries Play load | Fallout |
| --- | --- | --- |
| `shutter` | No | Visual only |
| `sign` | No | Physical |
| `suspender` | Through `sling` | Visual only |
| `gantry` | Through `crane` | Physical |

Release retires the bonds first. Physical material waits for a clear
footprint and body capacity before entering Play. Check the panel state
for a refusal or wait. Cosmetic sheets and rear scenery cannot strike a
floor. See `workbench_foreground.gd::_try_entry`.

In the lower gallery hold **D** to walk behind `door`. Vulkan outlines
the covered pilot through clear Play cells. **Fade near pilot**
is a local view option. The striped east bulkhead blocks the pilot.
Cutting the column opens a sightline. Opening a Play wall requires
removing the actual wall material.

### How do I add a one-way deck or a ladder?

In **Author**, drag **Deck** across empty Play or **Ladder** along a shaft.
Select a foreground piece to change **Contact**, then **Apply** and
**Save start**. Play walls stay solid even behind a ladder. A strip four
to seven cells wide shows the rungs clearly. End it just under a thin
deck. Foreground rectangles can touch without overlapping.

| Contact while attached | Behavior |
| --- | --- |
| Pass through | Default on older panels, railings and columns. |
| One-way deck | Afterimage and the five Cableworks rigs can land on the top edge from above. A swing or jump can pass up through it. |
| Deck · Down + Jump to drop | Same support. Afterimage can leave this lip with Down + Jump. A lower deck still catches the fall. |
| Ladder | Afterimage grips with Up or Down. Release to hold, move sideways to leave or jump away. Up and toward a low lip attempts a mantle. |

Cableworks keeps its own rope, grip and brake controls. A deck cannot
serve as a rope anchor until its material enters Play. Load bonds and
physical fallout are independent of **Contact**. With Breakable active,
cutting the last bond retires that piece's contact immediately. A
released physical piece becomes solid on every side upon admission.
Afterimage senses velocity at the contact point, including rotation.
The normal must still face upward to support a jump.

Only the optional foreground field `traversal` is new in Structures v1.
Omission preserves passthrough. Values `deck`, `drop` and `ladder` use the
existing stable foreground ID, box and 128-piece ceiling. A local column
index and one Rapier lip per attached walking deck belong to the actor
session. Reapplying unchanged contact keeps the same lip. Removing the
last role restores the old controls in a sandbox. Reload restores the
authored arrangement.

## How do I repeat the Glasshouse matched drop?

In the [portable Windows evaluator](../../tools/destruction/GLASSHOUSE.md),
extract the full folder and run **1 Open Glasshouse.cmd**. This opens the
editable start directly. Use the same steps in an existing Workbench.

1. Open **Maps → Glasshouse · Twin hoists** with Breakable. Let both
   hoists settle. Close the Lab and use **Click cuts** on the amber
   ties in bay 01. Cut `west` at (128,86), wait half a second, then cut
   `east` at (240,86). The second tie carries the deck until cut. Bay 02
   stays supported. The timber floor catches the slab.
2. Press **Again**, pause and open **Lab → Tune**. Select `catch`.
   Change only **Impact onset** from 260 to 55 cells/s. Apply and
   **Save start** under a fresh Workbench name. **Load start** reopens
   it. Enable Breakable if needed and repeat the cuts. The deck punches
   through the floor and falls into the lower gallery. **Again** restores
   the saved construction.

Inspect `cartridge` to see the seam. The central 192 cells have zero load
transfer to the 24-cell seat at each end. No visible gap is needed. Two
silver 4 × 4 patches of timber, `rivet-136` and `rivet-232`, are **Fixed
to hull**. They hold this span until the strike removes their cells.
The wider `catch` region sets impact onset and bending across all three
sections. The green bonds in bay 02 remain independently supported.

### What changed between trials?

On 29 December 2026 the first trial used a continuous timber receiver.
The Windows development build from `2ddd3e54c3`
with local Lab, native and Glasshouse changes ran Godot 4.7 stable,
Vulkan Forward+ on a TITAN RTX at 1600 × 900, workers Auto, lighting on.
The first layered Save was refused while Structures owned the World.
After allowing the existing authored planes to be copied, Save and Load
passed through the ordinary Workbench. DLL SHA-256 was
`9e84b108d12e9576a8938f890bc317b97a8ec7e7561e54f576fc098676701306`.
Release took one turn in both cases. The receiver retained 1,920 of
1,920 cells at 260 and 1,080 at 55 after reopen and again after reset.
The deck bridged the broken middle, which made the two outcomes hard to
distinguish.

The new riveted span ran on the same date in the Windows headless player
(Godot 4.7 stable, workers Auto, `0aff1ed5c3` with local map and test changes,
DLL SHA-256 `ee0d36d26c825ba20d298516413f05d999d5ab072655312a5bc5355332b62ae6`).
The 2,560-cell deck released on the first turn in both trials. At 260 the
receiver kept all 1,920 cells and the deck stopped at y = 231. At 55 only
the two seats remained (384 cells). The deck had passed y = 285 after
reopen and again after reset. Both runs reached 178.68 cells/s in the
published body samples.

The integrated Vulkan run on 29 December 2026 at `37ea90698e` used
Windows Godot 4.7 stable, Forward+, balanced lighting, Auto workers and
a TITAN RTX at 1600 × 900. All 232 checks passed with `--proof=all`
and DLL SHA-256
`9cfa34e56bdf7006bccf84d5ab30b9df758dbbe0dcf398bd32af243f3835b099`.
The surviving tie carried 8,405.02 concrete-cell equivalents. The slab
released one turn after the last cut. It stopped at y = 231 or passed
y = 290 according to onset, including after reopening and resetting.
The physical door waited behind the occupied footprint until the pilot
cleared it. The brass shutter trial compared the same geometry and material
with and without collision. Only the physical shutter lost speed at the
floor and produced subsequent overloads. The gantry released its load and
its own 1,470-cell body. The receipt SHA-256 was
`ffd027bbb56bf6bd46ef7b53fc3b3547fde432ce4fc75220379f2f7a1e014a85`.

The same Windows setup and DLL at `549520c444` passed 235 checks,
including picking the airborne body, locating its authored source at
(104, 120) and undoing that edit. The updated receipt SHA-256 was
`befc8d88826b21ac358972e4b755f7ee22725857096ae3cbcdbf4fc57a45e317`.
The separate Vulkan run at 1280 x 720 passed all 40 checks with
`--script res://tests/test_workbench_structures_lab.gd --quit-after 2400`.
Tide Mill on the earlier `a50b26affe` development build passed 15 checks
using `res://tests/test_workbench_worlds.gd -- --world=tidemill`.

Run the command below to capture the weak drop with Vulkan. Repeat with
`--proof=drop` and a separate output folder for the catch. For the headless
checks, replace `--rendering-driver vulkan` with `--headless` and omit
`--capture`. Each map opening has a 90-second timeout.

```text
godot --path godot --resolution 1600x900 --rendering-driver vulkan --script res://tests/test_workbench_glasshouse.gd -- --map=glasshouse --desk --pilot-by-instance --lighting --picture=balanced --proof=weak --capture=ABSOLUTE_OUTPUT_FOLDER
```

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

[Cableworks](cableworks.md) adds three editable districts and a linked
Expedition to Maps. Its Seed Pod loadout uses the accepted mechanical
turn for pilot cuts and placement. Brace previews repeat the occupancy
check on M. A freed casting can become a local hook until the coherent
owner retires or replaces that body. Again discards the evolved run.

In the map list, best with Lighting on. `--map=ID` opens one at the start. You fly a small
lander through them; the runner and the gyrocube are under Ride when a map is opened.

| World | Size | What is in it |
| --- | --- | --- |
| Glasshouse · Twin hoists | 768 × 512 | Two suspended bays, a traversable foreground doorway and a [matched floor drop](#how-do-i-repeat-the-glasshouse-matched-drop) |
| The Shattered Greenhouse | 2048 × 1536 | Growing racks to climb, a full header tank on a brick pier, a nave already down, cellars under the floor |
| The Chemical Works | 2048 × 1536 | Gas and oil spheres, three columns through a steel tower, reactors, a laboratory block, drains |
| The Freight Terminal | 3072 × 1024 | A loaded ship, a quay crane, a yard, silos, a rope of ore buckets, a shed, a rail tunnel |
| The Smart-Material Lab | 2048 × 1536 | A glass atrium with a containment ring hung in it, test cells, clean rooms, four vaults |
| The Hydrofarm Bunkers | 2048 × 1536 | Four levels of raceways under a hill, a lift shaft, a reservoir behind one wall |
| The Arsenal | 2560 × 1408 | A foundry, an assembly line over a magazine, a laboratory tower, a rail range, three rockets |
| The Last City 1 to 5 | 2048 × 1024 to 4096 × 2048 | The stress canvas: four to ten full towers with loads slung between them |
| Tide Mill | 2048 × 1280 | Suspended cistern above a wet gallery, kiln stacks, two process towers and a quench dock |

They are ordinary layered starts: paint on them, add machines, save them.

## How do I run Tide Mill?

Open **Maps → Tide Mill** (`tidemill`). Choose Overview, turn on Lighting,
enable **Breakable** and **Back walls**, then press **Play**. Use **Click
blasts** at radius 14. Wait for **live** before the first click.

1. Blast the amber drain under the blue water at (1024,498). Leave the
   top collar alone to watch a local spill with the tank still hanging.
2. Break collar **1** at (1024,262) to drop the header onto the gallery.
3. Break **2** on the west pier at (781,828). The gallery can turn and
   carry water into the dock. For the larger collapse also cut both
   bands of the east tower at (1346,623) and (1556,623).
4. Press **Again**. Try the same cuts with Back walls off to separate
   the loose structure from the rear facades and signs.

Switch Breakable off to edit the four original planes. The pump repair
appears behind the east tower deck and inside the west service tunnel.
Each placement has its own adoption receipt. Rebuild the editable pair
`godot/data/exemplar_maps/tidemill.json` and `tidemill.play` from
`python tools/worlds/tidemill.py`. The Last City and Chemical Works
starts remain separate controls.

## What stays painted after a break?

In **Maps → Assay Hall**, start with the upper row. Blast a bite out of
the steel at (43,194) then cut the striped pin at (46,238). Add 152 to
both x coordinates for the next station. Compare the original scored
slot with the cut edge during the turn and after landing. Timber shows
end grain, glass has a light-scattering lip, and plate catches a shear
highlight. **Again** restores the samples. Reactions below can already
register breaks while the upper samples are still on their pins.

Before admission `workbench_piece_layer.gd` retains the original
material and finish textures. Each loose grid samples them at the native
source bounds published by `CyberObjectShardLab`, including children of
a blast on a moving body. Lamp sampling follows the pose. The palette
variant in `workbench_piece_shader.gd` exposes a narrow unpainted rim
where the same substrate used to continue across the cut. An authored
gap or a different adjoining support leaves the existing edge intact.
Projected active states take precedence. With lighting on, each piece
casts a narrow contact edge onto the layers behind it. The shader reads
the actual material silhouette, including cutouts, transformed into the
room's light direction. The Shadow setting controls the strength.
Windows ANGLE uses the existing simpler piece pictures.

When a solid leaves Play, the native coordinator takes the existing
finish byte with each promoted cell. A split child inherits it from
its parent. Giving a solid back to the World restores that finish on
the exact accepted cell, including after rotation or displacement around
water. Changing identity clears it. A crumbled grain follows its powder
policy and substrate tint. The decorative byte stays out of the mechanics
payload, mass and scheduling.

On 27 December 2026 the Windows x64 MSVC C++20 optimized fixture
`settled_piece_is_laid_at_any_angle_and_wakes_when_undermined` in
`native/tests/test_object_shard_coordinator.cpp` passed 3,198 checks
at `fc0d2ddc2d`. A focused harness called this function alone and used
a 32 MiB stack after the default Windows test stack overflowed.
Alternating finishes on red brick followed their exact cells at six
angles in wet and dry runs. The fixture also checks matter counts and
waking after the support changes. This evidence covers physical transfer.
It does not establish exact visual alignment after every later recapture.

## How is it decided what gives?

The World is read in blocks of 8 by 8 cells. Weight goes from block to block towards the
edge of the canvas; steps sideways add leverage; a thick section works as one. The first
answers, for about half a second or until somebody cuts something, are taken as the way
things are meant to be. After that a contact gives when it feels clearly more than it was
drawn to and more than its material bears. It is a game's idea of statics, not an
engineering model.

Several contacts can exceed their strength under the same load. At one answer,
a section releases at a peak along the path carrying that load. A lower peak
beside it must still be overloaded after the break to fail. Separate arms can
give together. Removing the actual last support still releases a connected
span, even across several rooms. No distance limit applies. Authors can
isolate a bay with a [zero-transfer region](#which-settings-win-when-i-paint-a-seam).
An interior hole changes the block's weight immediately. If the connected
parts still meet each face in the same places at the same strength, the
solver can use the old routes to carry that new weight. A changed joint
still forces fresh routing. See [the two-bay comparison](destruction-at-scale.md#what-failed-across-the-deck).

A loose part too large for one piece (512 by 512 cells) comes apart along the rows or
columns that cross the least of it, near even divisions.

A vessel full to the brim holds a row less once it moves by part of a cell. What finds no
room then escapes and is counted as destroyed. Without that, one full tank would hold a
whole building in the air.

## Do the layers behind come down too?

Yes. A back wall holds on to the structure that was drawn around it. Where that structure is
gone, the wall comes off in ragged patches, a little at a time, and the pieces fall behind
Play. A blast goes through it. What only covers a wall does not hold it: behind a facade or
solid ground the wall holds on to the frame around that cover. So a hole in a facade opens onto
the room, and a blast that has to go through the cover first takes less wall. Three things stay:

- what was drawn far from any structure (more than 48 blocks of 8 cells): that is scenery;
- a wall with nothing drawn behind it, as in a cave, because it would leave a black hole;
- areas the author keeps.

In the **Strata** panel, *Back walls* says which layers take part: all but the farthest (the
usual rule), only Rear architecture, every rear layer, or none. *Keep selection* protects the
selected area. Both are saved with the map and hold at once, also while things are falling.
The **Back walls** box in the Breakable bar switches it for now; off mends everything. The
layers themselves are never changed, only their picture.

### Which part of a surveyed building owns the rear drawing?

On the six L and XL starts the Workbench sends the original room rectangles
and the protected areas to `layer_ownership_begin` at the fixed boundary. The
extension reads the standing mask once. The mask and the site survey contain
no actor or physics body. A room looks for a continuous original sill and
lintel. Fittings at the head attach to the lintel, most of the lining to the
sill. A short service run uses fixings across its width. Unsurveyed details
and tall risers take nearby structure along their length. A loose panel in
front of a wall cannot take the whole room with it simply by covering it.

Each 4 × 4 square has an original fixing. When geometry changes,
`layer_ownership_map` compares those addresses with the structural roles
on each accepted shard's original lattice. It sees only detached values.
The CPU side keeps no World reference, borrows no cell storage across
frames and assigns no mass to the result. A shared RGBA8 texture records
the low and high bytes of the current visual owner in red and blue. Zero
means still attached and 65535 means lost. These numbers are transient
drawing slots independent of material IDs. A roster can reorder or split.
An already released address cannot return to standing through slot reuse.
Kept areas stay in place. A break through a fixing can take away its
middle and leave two thin lips. If neither holds half the original stock,
a lip can take the drawing only between two different moving majorities
when it also holds stock inside that fixing. A neighbouring stationary
wing or an empty gap is insufficient. Chips on direct hits and moving room skins share
the original painted picture. Again discards this session's assignments.

The renderer samples a complementary break on both moving faces. The
line wanders in source coordinates by at most 16 cells, with shorter
steps along a course. A fixed or lost edge can chip back on the moving
side. Neither the registration grid nor the collision outline changes.
Intact finishes travel with their original surfaces. At the tear, aggregate,
glass and stripped cable have different rims. On Vulkan a light grid
samples the original Scripted fixtures in 16-cell bins once, then uses
the source fixing to carry their light onto that section of the room.
A broken Play circuit can still go dark. The stock overlay reads the
completed packed images during synchronous publication. Inspection and
custom appearance callbacks continue to receive independent copies.

This registration is approximate. The survey stays at the original site
after a manual remodel. A new bay outside it has only the neighbouring
fixings. A large change of footprint may need a new survey. The ordinary
wear path below remains available for Classic and unsurveyed worlds.

#### Meridian transfer observation, 27 December 2026

A scripted Windows Workbench run at `a18c3ba58b` used the Godot 4.7
release player, Vulkan Forward+ on TITAN RTX and a local LLVM build
(Windows extension SHA-256
`b3087081dcdf0a5cee01becc213db17bed1aac5d0e1a6dfbc2f0abfe2b8100ff`).
The earlier control used the same engine, DLL and distant sky, with the
`38cd15fdf7` drawing path plus the `af1b2eae7f` sky hooks.

Use **R&D Tower XL** with Back walls on. Frame 1280 × 720 cells at
(1450,0), pause after 36 turns, then blast x 1630, 2090 and 2550 on row
606 with radius 18. In this run the pause completed at turn 37. The
rooms, lamp rings and cable moved with three slabs. The two versions
matched at 16 observations, including the body poses, geometry digests
and Again. At 525 there were 29 loose bodies. By 1080 the four main
sections had stopped and 41 of 51 bodies were asleep. Two pieces on the
right were still moving at about 0.9 and 2.4 cells per second.

The previous attachment trial left 108 of 120 four-cell squares stationary
at x 2364 on rows 100–579. In a separate comparison at turn 92 with
the split fixing rule, zero stayed behind. The Windows player check
`python tools/windows/material_district_play.py <extract> <results> tower-xl`
includes the cable, the sample room, the adjacent wing and Again. Timing
requires a separate output folder and `--timing` to omit image readback.
These observations are specific to this cut.

#### What can cause a hitch when several floors land together?

A turn can replace many terrain colliders at once. A trace of the
Last Shelter XL header cut on Windows found a 28.8 ms population
synchronization at turn 188 with 50 rebuilt chunks. The frame took
67.9 ms. The timing includes nested stages. The original test used
the attached-room code at `a18c3ba58b`, the LLVM library above, a
1024 × 576 view at (2749,901) and a radius-12 cut at (3285,1196).

On full 64-cell tiles of the attached World with no protected motion
claims, the coordinator now builds the cover and the same terrain receipt
directly from the classified hard rows. Partial bounds and claims keep
the per-cell checks. Define `CYBERSAND_OBJECT_SHARD_VERIFY_TERRAIN` for
the original classification and digest comparison. The coordinator test
passed 637,229 checks with this comparison enabled on Linux, including
the 186 descriptors after slot 131. The physics owner still installs and
checks each changed cover. It computes removed rectangles on demand
when a sleeping body needs that wake check.

For surveyed sections, Play and both rear planes interpolate over the
last completed poses using the publication interval. An observer turn
averaging more than two physics periods can draw once more on the first
frame after submission if the worker still has the World. The next
frame joins it. A ready turn, a pilot, a pause and a single Step
retain their existing publication boundaries. This can trade simulation
throughput for more regular frames on a busy scene. Compare turns per
second alongside p95 and the longest frame. No turn, contact or remote
region is dropped.

### What still stalls a large transfer?

On 27 December 2026 the Shelter XL header spill at (3285,1196) released
a 64,844-cell section at turn 188. The transfer touched 50 terrain
chunks. In Tower XL two new bodies at turn 402 each needed an occupancy
update spanning more than 211,000 projected cells. Preparing, validating
and debiting the material and projecting the new occupancy remain real
costs. Avoiding those transactions would change the simulation contract.

The coordinator in `e8c266a48c` uses the known component count to skip
the rubble scan for body-sized sections. Capture still checks membership.
Successive cells in one rebuilt tile reuse its receipt. The padded body
grid walks the same neighbours by row, without a division per cell.
The original signed terrain handoff, fragment load and coverage stay intact.

For the comparison, a scripted Windows Godot 4.7 release player at
`8774f21b98` used Vulkan Forward+ on TITAN RTX and two otherwise identical
local LLVM-MinGW -O3 builds. Only the coordinator object changed. The
control DLL SHA-256 was
`a4aedca5a72123553953be5d9d6d98d4a20a817c6e684d5b83e156713e0574b9`
and the revised DLL was
`c04ab1d062a32b7d4d60dc9233167d6bd7cee8d7edb2a948a5baec914f0f6637`.
The 1600 × 900 window, 480 second watchdog and fixed cuts match the
[site tests](material-district.md#l-and-xl-27-december-2026).
Each measurement covers release through aftermath with no capture.

| View | Local build | Turns/s | p95 frame | Worst | Frames over 50 ms |
|---|---|---:|---:|---:|---:|
| Shelter spill | Original | 26.29 | 41.84 ms | 73.40 ms | 25 of 1745 |
| Shelter spill | Revised | 27.73 | 38.35 ms | 66.82 ms | 12 of 1688 |
| Tower Overview | Original | 58.51 | 22.45 ms | 32.71 ms | 0 |
| Tower Overview | Revised | 58.29 | 22.93 ms | 35.55 ms | 0 |

Shelter pooled two runs per build in original, revised, revised, original
order. Its turn 188 had no consistent frame improvement on its own.
Tower used a single pair. Turn 402 improved by 0.78 ms but the new
worst frame occurred at turn 498. The measured physical endpoints and
upload volumes matched. No guarantee of smoother play on another machine
or identical fluid states follows from these samples.

### How does ordinary wear work?

The rear planes carry no mass and bear no load. `LayerWear` reads the
completed standing rows on the native side. It orders lost support from
the foot of each bay, using the wall behind sparse decoration as a path
to the original supports. Each released panel carries its rectangle,
dominant painted material and estimated clearance to an original ledge
still standing below. The presenter checks five points along each of the
left, right and top edges after the cut. Original paint next to a surviving
edge gives the panel a pivot. The median surviving contact can be off-centre
when a seam has a hole. A broad connection holds a sheet longer. If a later
cut takes that attachment, its turn ends the swing early. Spin carries into
flight. Thin skins catch air, so pieces released together can separate on the
way down. An isolated panel drops straight away.

The two sides of a torn sheet can fold to different angles along a crease.
The projected width and reflected light change together. Glass and timber
tip without this central fold. The front keeps the painted surface at its
original cell coordinates. The lip and thickness draw from the bare material
of each cell, even on a panel made of several materials. Haze, parallax and
drawing order follow the layer.

On L and XL, try the [hanger and transfer cuts](material-district.md#compare-classic-l-and-xl).
Blast Laminate keeps more of its face as it crazes and comes to rest.
An exposed mesh edge shows its bars, and cable ends show a copper cut.
These are rear-layer appearances. The [same stock on Play](../systems/material-appearance-and-rendering.md#building-envelopes-in-material-district-27-december-2026)
has its own physical rules.

On Vulkan, a tile-aligned RGBA8 rear plane has one writable device texture
during wear. A new mutable CPU image is populated at mount so that the
first tear doesn't copy the entire plane in the middle of the fall. The
standing picture and the separate finish stay available for moving panels.
Only the touched tiles are staged, with their original alpha. A failed
publication falls back to the full image. A new layer packet supersedes
the old wear session. Again discards the transient damage.

Where Workbench draws moving Play bodies with the material shader, a single
transparent viewport at world resolution holds their silhouettes. It shares
their current textures and interpolated poses. The falling layers project
those shapes onto the moving paint, including the holes left by a cut.
Changing **Shadow** affects the projection. The fallback flat pictures
do not supply this mask. The mask stays on the GPU and has no effect on
support, mass, motion or the document. A beam can pass in front of a
plate without knocking it aside.

On impact the face tips and flattens against the estimated ledge. Glass
crumbles faster than timber and sheet. Up to three flecks share the same
mesh. A ledge can be lost during flight, so a fading remnant needs attached
paint under its translated centre. This is a visual estimate. Pieces can
overlap one another in the pile and they never stack as physical debris.
Turning off **Back walls** clears the remnants and retires the shadow map.
Each participating plane reuses 1,024 visual slots. Oldest flights can
be replaced during heavy collapse. Pausing stops flight time while a
camera change still moves every plane.

The 27 December 2026 candidate compared a scripted Tide Mill release in
Windows Godot 4.7 Forward+ on a TITAN RTX at 1600 × 900 with native
runtime `b3edacf3`. The initial version left a floating line where a ledge
had gone. The attached-paint check removed it. Both Overview runs showed
134 broken and 16 loose after 420 turns. The ordinary zoom runs differed
in the timing of damage. Screenshots and concurrent rendering limit timing
comparisons. Run `godot --headless --path godot --script res://tests/test_strata_folding_edge.gd`
for isolated edge selection under both image formats. The revised fixture
also covers loss of a sampled connection on a later cut (22 checks).

At `4bbb0f6e25` on 27 December, the 310-material Windows extension
`fc2b6073585c` and Godot 4.7 Vulkan Forward+ (TITAN RTX, 1600 × 900)
ran the scripted Tide Mill drain, collar, pier and east cuts described
below. The 480 × 270 view reached 132 broken and 15 loose after 420 turns.
Overview reached 134 and 16, with 1,029 decorative slots in use across
the two rear layers at peak. **Again** restored the two art receipts and
pilot 1 with zero broken and loose. During captures the slowest seconds
were 28.3 and 23.3 turns/s respectively. Frame times at the 95th percentile
were 31.2 and 30.7 ms. The longest intervals reached 155 and 270 ms.
These include framebuffer readback and PNG writes. Timing and damage vary
with the asynchronous handoff.

For the overlap comparison a separate script paused at completed interval
280 with 13 bodies, held their poses and compared just the moving-piece
shadow at 0 and 0.8. The lower edge of the tilted tank now reads separately
from the torn green plates. Both views kept the original cutouts. This
checks the draw order and silhouette. It does not imply physical contact
between rear layers and Play.

### Following one section through the fall

On 27 December 2026, matched scripted runs compared `03ac349da2` with
`f224555b3c` in Windows Godot 4.7 `5b4e0cb0f`, Vulkan Forward+ on a
TITAN RTX, lit at 1600 × 900 with native SHA-256
`c51bdf92d3a15862e26cc2d0fb5cef6e56f453bb870fdfcb622a31bacfcea4f9`.
The source runner used `--disable-vsync --resolution 1600x900` and
`-- --lighting --desk --pilot-by-instance`. A local driver extending
`test_workbench_worlds.gd` opened the installed Tide Mill. It used
14-cell blasts at (1024,498), (1024,262), (781,828), (1346,623)
and (1556,623), with the turn offsets below. It invoked **Again** after
420 turns from the second blast. All five films include the reset with
two art receipts, pilot 1 and zero broken or loose pieces. FFmpeg
`gfxcapture` recorded the window with wall-clock timestamps at up to
60 frames/s, `libx264` and variable frame rate. No readback from the
game or time scaling was used in those films.

- In the 480 × 270 close view, follow the **SLUICE** lettering down
  into the dock. The camera moves from (784,545) to (784,989) over
  offsets 155 to 254. The 48 × 16 panel at (960,680) started turning
  at offset 94 with three right-edge contacts. Its finish turned
  behind the tank. Play water hides its final contact at the dock.
- For a visible landing, stay at (1212,448) at the same zoom. Watch
  the outside pipe just right of the east tower. The 16 × 32 section
  at (1568,584) released at offset 157 without a surviving fastener.
  It turned past the lit upright, tipped against the rail at row 699
  after an 83-cell clearance and settled among the short strips there.
  The full map remained active in all views.

| Source and view | Slowest second, turns/s | Frame p95, ms | Longest frame, ms | Peak rear slots | Broken / loose |
| --- | ---: | ---: | ---: | ---: | ---: |
| Before, close | 29.6 | 33.1 | 54.6 | 1,029 | 134 / 16 |
| After, close | 34.4 | 28.3 | 45.5 | 1,030 | 143 / 17 |
| Before, Overview | 31.4 | 31.0 | 55.0 | 1,029 | 134 / 16 |
| After, Overview | 32.1 | 29.3 | 55.7 | 1,029 | 134 / 16 |
| After, east pipe | 31.5 | 31.2 | 49.3 | 1,029 | 134 / 16 |

These are intervals between game process frames during the 420 turns,
excluding reset. An intermediate pass reached 70.0 ms. The release path
now stores contact samples in bits, draws only the occupied range of
slots and avoids rebinding unchanged light maps on every shard. Both
matched views still peaked at offset 150, after the second east blast,
as loose bodies rose from 13 to 16 with 660 rear slots unchanged.
The asynchronous handoff and the different close outcomes preclude
attributing a speedup to an individual change. Focused headless runs of
`test_strata_folding_edge.gd` and `test_workbench_back_walls.gd` passed
86 and 24 checks respectively, including every subset of five contacts
in both cell formats and shadow retirement when mending the layers.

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

Checks worth making before relying on a drawing include the following.

- Check the lining and its seams separately. The broad Acid rule now
  spares Chemical Glass as well as Glazed Lining and Wall. Susceptible
  surfaces vary in contact chance and the cost of a bite.
- The early wet racks failed. That observation alone cannot establish
  expansion of either loam. Test growth and support separately. Some
  early beds used inert soil with a painted wet line as a workaround.
- Flammable vapour evaporates, steam condenses and resin sets. Store fuel gas.
- Live branchite grows until it carries the floor above. Keep it in its own cell.
- Skies use the six tones the sky sheet shows without a pattern.

Gaps in the material set are collected in `tools/worlds/MATERIAL-WISHLIST.md`.

## What happened in the 27 December 2026 Vulkan comparison?

The control used the One Workbench collapse path at `c0ed236f`
(DLL SHA-256 `4f3611d2ffa586ca36d4602ba33f38b43bdd0d4195402330ff611bf975267e7e`).
On The Last City 1 a small local cut left a small hole. Three adjacent
cuts 45 turns apart peeled a larger area. Cutting the feet of two towers
one turn apart exposed the old scattered holes across entire floors.
The new order kept the upper courses together longer. An early pass
left detached lettering and tiny lamps hanging. Following contiguous
backing through sparse decoration corrected that case.

With an Observer and the same three scripted sequences, detached body
counts after 420 turns were 0, 15 and 24 on each side of the visual
comparison. This used a development build of the rear-wall changes in
`f0e8a49b21` (DLL SHA-256 `9dcbf284096e9b682b8db9fcbd0002d19d540d4b7aae72ec7153f38bfda7ebe7`).
Counts provide a narrow cross-check only. The landing estimate has no
path back into the physical simulation.

The following separate runs kept the authored pilot, Wave Flow and all
layers active. The integrated build includes Tide Mill `3d93500908`,
the material changes and detached faces through `c795195a7a` (Windows
MinGW DLL SHA-256 `79940aaa03cbafa4904a9e010957bf1be933082ed31b3e38e6d23c3598f7cd74`).
The source player was Godot 4.7 stable `5b4e0cb0f`, NVIDIA TITAN RTX,
Windows, Vulkan Forward+, Lighting on, 1600 × 900, vsync off, workers
Auto with six available. Each measurement covers 420 completed turns
after the second tower cut or the first top collar. The worst second
is the slowest rolling interval of at least one second. Frames measure
wall time between process frames with capture disabled.

| Build and map | View in cells | Worst second, turns/s | Frame p95, ms | Longest frame, ms |
| --- | --- | ---: | ---: | ---: |
| Control, Last City 1 | 480 × 270 | 35.3 | 30.7 | 44.7 |
| Control, Last City 1 | Overview | 45.8 | 22.1 | 33.8 |
| Integrated, Last City 1 | 480 × 270 | 45.3 | 24.8 | 44.3 |
| Integrated, Last City 1 | Overview | 52.3 | 20.5 | 35.4 |
| Integrated, Tide Mill | 480 × 270 | 43.7 | 23.7 | 38.9 |
| Integrated, Tide Mill | Overview | 41.4 | 24.6 | 43.4 |

These are single scripted development runs under shared machine load.
Repeat runs varied, including a Tide Mill close view at 33.8 turns/s in
its worst second before the piece shader change. The two builds also
differ in material behaviour. No rendering speedup can be isolated here.

To repeat the actions, start at turn 90. On Last City 1 sever rectangles
(146,794,335,40) and (598,810,308,40), one turn apart. On Tide Mill
blast the drain, wait 42 turns, cut collar 1 and then cut the west
pier and east bands at offsets 85, 125 and 149 turns. Close views
begin at (80,580) and (784,545) respectively. In a separate capture
**Again** restored the two art receipts and pilot 1 with zero breaks
and zero loose pieces. The moving-header test exposed a second issue.
The old pose estimate sampled (1020,343) for a split child whose
source was (1024,288). The native origin now anchors the finish.

Focused checks used `--path godot --script res://tests/test_workbench_worlds.gd -- --world=tidemill`
(15 checks headless and Vulkan), `test_workbench_world_reactions.gd`
with the same map (14 headless), and `test_workbench_back_walls.gd`
(26 Vulkan). The native `test_layer_wear.cpp` ran under MSVC C++20
with `/O2 /W4 /WX` (357 checks). These runs used completed-turn
targets and the existing scene waits, without a launch-time gate.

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

## What held the Annex after a handoff?

The loaded hook arm accumulated a small radial error during sustained aim.
Every 32 Deckwalker turns, before stepping, the Workbench bridge checks
awake actor parts. It rebuilds the rotation from the same angle and origin
only for exactly perpendicular, equal-length axes with positive orientation
and squared-length error above 0.00003 inside the existing 0.0001 bound.
Sampling stays read-only. Invalid poses still fail closed.

On 2026-12-30 a Windows headless diagnostic used the local integration
that became `471ba317fa`, Godot 4.7 `5b4e0cb0f`, Rapier 0.35.2 and native
DLL SHA-256 `4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`.
At 1440 × 900 with `--fixed-fps 60 --quit-after 32000` and
`--workbench --desk --map=deckwalker --pilot-by-instance --lighting --independent-simulation`,
the probe pinned the cursor at (893,235), tapped A + Jump, rolled right
and transferred to the second actor at turn 90. Before the correction,
turn 4,492 held at 0.000100136. The same probe reached 12,801 turns with
peak observed error 0.000031233 sampled every 50 turns. This was a local
diagnostic. The repeatable arm control below checks 6,500 solver steps.

## Which tests hold this?

- `godot/tests/test_deckwalker_traversal.gd` checks the five Cableworks
  rigs, three handling profiles, moving contact, climbing, stacked decks
  and long-running rotation with refusal cases.
- `godot/tests/test_deckwalker_deck_release.gd` checks reinstallation,
  two anchors, a falling and tilting piece, and a nearby pilot handoff.
- `godot/tests/test_deckwalker_workbench_traversal.gd` climbs and drops
  through the west shelf on the edited Annex start, then cuts its bond.
- `godot/tests/test_workbench_structures_lab.gd` exercises staged edits, copy
  and paste, overrides, trial and authored saves, and reopening.
- `godot/tests/test_workbench_glasshouse.gd` covers the two hoists, matched
  receiver, gallery and foreground combinations. Rebuild the editable
  start with `python tools/worlds/glasshouse.py`.
- `godot/tests/test_workbench_breakable_switch.gd`: the switch in every gap of the handover, many
  times in a row, on a scene that cannot; blasts on the wreck; *Again* and another map with layers.
- `godot/tests/test_workbench_worlds.gd`: each world stands untouched, is cut, comes down
  without a fault and lets go (`--world=ID` for one). Tide Mill also splits a moving
  header a second time and checks the native source coordinates of its child.
- `godot/tests/test_workbench_world_reactions.gd`: thirteen hazards in seven worlds, each set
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
