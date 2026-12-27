---
title: Shared workbench authoring data and convergence
status: Current
document-kind: contract
scope: Shared authored baseline, acknowledged edits, material-only Flatten, standalone persistence and live-session separation
canonical-for: [shared-workbench-authoring-data, workbench-convergence-plan]
last-reviewed: 2026-12-27
related-documents: [../systems/explore001-generated-playable-maps.md, ../reference/product-intent-and-priorities.md, ../reference/status-and-roadmap.md, data-ownership-and-lifetimes.md, liquid-prepared-setup-and-receipts.md, ../operations/github-development-and-release.md]
---

# Shared workbench authoring data and convergence

## Places adapter format

**Current candidate, 27 December 2026.** Claude's Places adapter should
exchange authored material data with the Workbench using these contracts.
It does not need a native World, renderer texture or access to live simulation
memory to decode the files. The eight-byte runtime cell has a two-byte ID.
Temperature, fluid state and actor progress have no slots in an authored
Play plane.

### What constitutes one painted cell?

* Coordinates are integer cells from the upper left. X runs right and Y
  down. Width and height count cells. Boxes exclude the right and bottom
  endpoints. For binary v2 Play data the offset is `3 * (y * width + x)`.
  Read an unsigned little-endian 16-bit ID followed by a separate unsigned
  finish byte. There is no padding, row pitch or palette indirection.
* The catalogue allocates IDs below 4096. Keep the top four bits of the
  material field zero. They have no flag semantics. Check membership in
  the actual catalogue, including holes, before applying a sample. Zero
  represents Empty. Finish 0 means the default surface. For a nonzero
  finish, check the base ID against `CyberMaterialFinish.ROWS[finish-1][2]`.
  A finish changes appearance only.
* In v2 JSON paint fields use the integer `id | (finish << 16)`.
  Frost Block 260 with Glacier glass 82 is `0x520104`, decimal `5374212`.
  Its raw bytes are `04 01 52` in hex. A 3 × 1 strip at (18, 4) followed
  by an erasure in its middle is
  `[[18,4,3,1,5374212],[19,4,1,1,0]]`. Preserve this order.
* Setup `edits` admits boxes `[x,y,w,h,paint]` and discs
  `[cx,cy,radius,paint]` with radius 2–24. Decorative `rectangles` and
  GEN `owned` regions use boxes. Coordinates for those three fields are
  in world space. GEN `locks` use `[x,y,w,h]`. Keep GEN provenance as
  editable metadata. Reopening does not run the generator.
* Art source `parts` and receipt `placed` use local `[x,y,w,h,paint]`
  boxes. A plain ID still means the default finish. A coated selection
  uses the same paint word as a v2 edit, including `5374212` for 260/82.
  The finish sits above both ID bytes. `target` gives the world origin.
  Preserve the [entire receipt](#material-parts-and-review-receipts).
  Never replay it over the authored cells. Model replies, palette choices
  and the legacy Setup `material` selector still use plain IDs.

### Which envelope did I open?

Inspect the first eight bytes of a saved start even when its suffix is
`.json`. Use the following discriminator before decoding cells.

| Input | Envelope and interpretation |
|---|---|
| Ordinary setup | UTF-8 JSON, `version: 2` with `paint_version: 2` inside the setup. Place the ordered edits on an empty canvas. |
| Generated start | UTF-8 JSON, `format: cybersand-generated-start-v1`, `version: 1`, `generation` and `starting_setup`. Reconstruction depends on generator provenance. Preserve the recipe and reject unsupported reconstruction. |
| Flattened start | Magic `CYSFLAT` plus NUL, followed by the [52-byte header layout and manifest below](#paint-encoding-and-standalone-material-baseline-v2). Apply the setup edits after the baseline. |
| Strata start | Magic `CYSSTRAT`. The same 52-byte layout stores scene version, UTF-8 manifest length, payload length and raw SHA-256 of manifest bytes concatenated with payload bytes. The manifest limit is 8 MiB. |
| Exemplar map | UTF-8 JSON `<id>.json` plus adjacent `<id>.play`. The map’s own `version` determines paint encoding. The binary file is a zlib-wrapped DEFLATE stream without a CyberSand header. |

Strata's manifest keys are `format` (`cybersand-strata-workbench`),
`version`, `starting_setup`, `scene`, and `play_source`. Header, manifest
and scene versions agree (1, 2 or 3). Check `starting_setup.paint_version`
independently. A `play_source` contains `kind` and `byte_count`. For
`setup`, count is zero. For `material-baseline`, check the additional
`sha256` of the raw plane. For `generated`, validate the additional
`provenance` and use the generator's own one-byte palette payload.
Scene planes use IDs `play`, `scripted`, `effects`, `background`.
Keep decorative boxes on their own planes.

For an exemplar v2 map use `format: cybersand-exemplar-map`, `version: 2`,
`looks: 2`, `extent: [width,height]`, `view: [x,y,w,h]` and
`play: {bytes,sha256}`. Both the byte length and the hexadecimal digest
refer to the **decompressed** plane. Its length is exactly three times
the area. `planes` maps `scripted`, `effects` and `background` to lists
of boxes. Preserve `id`, `title`, `about`, `actors`, `route`, `fog`,
`parallax`, `atmosphere`, `lighting`, `rides` and any authored extensions.
See [the writer](../../tools/exemplar_maps/art.py) and
[the Workbench reader](../../godot/scripts/workbench_exemplar_maps.gd).

Check versions, exact lengths, dimensions, payload hashes, overlays and
catalogue support before publishing any result. Bound decompression by the
declared valid dimensions. For v1 material data check the original hash and
two-byte stride first, then widen ID8 and move the second byte to finish8.
Only unmarked Setup paint fields and v1 map paint fields use the old
`id | (finish << 8)` encoding. Unknown versions, mismatched base/finish,
invalid rectangles, truncated or extra bytes and unavailable generator
inputs should leave the source file and current canvas untouched.

A start also names the material catalogue in its liquid policy. Opening one from a listed older catalogue with the same liquids
renews that name; see [older authored starts](liquid-solver-family-policy.md#older-authored-starts).

### Saved placement context

A Studio save can include optional `paint_context` in the Setup dictionary.
It records paint words `a` and `b`, active slot `second`, palette family,
query and tab, tool, radius, selection, camera origin, view size, mode and
the legacy zoom preset index. In Free camera mode with whole pixels, the
optional numeric `cell_pixels` records actual screen pixels per cell.
Allowed steps are 1/8, 1/6, 1/4, 1/3, 1/2, 1, 2, 3, 4, 5, 6, 7, 8, 10,
12, 16, 20, 24 and 32. A 200% view uses 2 even when `zoom` is 1.
Keep these fields when preserving the author's workspace.

Workbench consumes the context once on install. At a different available
canvas size, it keeps the magnification and centre subject to map bounds.
When My starts switches the workspace from Classic to Studio, the display
rechecks the original request after the side rails take their space.
This single adjustment is discarded on a replacement, pan, camera switch
or new zoom. The initial wider canvas could otherwise clamp the saved
centre even when the final view fits.
Older files with a view but no pixel step recover it from an exact
uncropped width match where possible. Other legacy views use the existing
fit policy. Fresh maps, Overview and Follow keep their own framing.
Live gestures, pending proposals, clipboard and Undo history stay out of
the file. Legacy documents require no context.

On 27 December 2026 a scripted Windows x64 Godot 4.7 Vulkan Forward+
run on TITAN RTX passed 34 checks. Run
`godot --path godot -s res://tests/test_workbench_generated_camera.gd -- --pilot-by-instance --lighting --desk`
with a fresh profile. This used camera source `93f6089dc7` with concurrent
Strata edits and native SHA-256
`c51bdf92d3a15862e26cc2d0fb5cef6e56f453bb870fdfcb622a31bacfcea4f9`.
The previous fit policy had dropped the magnification to 100% when Save
showed the file location. On the updated 1280 × 720 desktop, reinstalling
the named 1024 × 1024 Deepworks start retained 200%, the protected GEN
opening, selection and adopted flywheel. Hiding the 78-pixel location
receipt restored the exact 384 × 276 view at (127.5, 136.75).
The fresh generated map and separate Wisp start both used 100% and the
same world centre. The scripted check borrowed the ordinary operation
watchdog and did not run a flight.

A second check on the same desktop opened the 1280 × 720 save from a
new 1600 × 900 process through **Maps → My starts → Open start** and
**Install into workbench**. With the earlier 93f6089dc7 executable the
horizontal centre shifted from 319.5 to 390 cells. With 6ec19a7720 and
the display adjustment in this change, the rulers and selection returned
to the intended position at 200%. The corresponding Classic-to-Studio
case in the camera check measured a 544 × 378 view at (47.5, 85.75).
This keeps the original centre (319.5, 274.75).

On 27 December 2026, Windows x64, Godot 4.7, the focused command
`godot --headless --path godot -s res://tests/test_workbench_places_format.gd`
passed 22 checks with test source `8725d8b83e` and native SHA-256
`1f27534ca79bcd2476e62509497a6bdef3006c14b9b5faf0919d7d65139db6d2`.
It checked the 512 × 512 baseline and Strata files, ordered overlay,
reserved ID and wrong coating refusals, and v1 widening. The
[scripted Vulkan exercise](../systems/workbench-direct-art-batches.md#how-can-i-generate-and-combine-editable-parts)
also painted, picked and reopened 260/82. The external Places client was
not run.

## Material parts and review receipts

[Parts + art](../systems/workbench-direct-art-batches.md#how-can-i-generate-and-combine-editable-parts)
reads the selected layer on a paused canvas. A Play preview borrows the
World shader and copied cell and finish images. The [finish shelf](../operations/material-district.md#how-do-i-compare-finishes-build-parts-and-review-art)
compares two brush choices at the current light and zoom. A decorative preview
temporarily replaces the selected Strata picture. **Current** restores
the previous image. Adopting rear art changes no Play cells or supports.

| Record | Owner and lifetime |
|---|---|
| Play placement | Setup `art_receipts` follows the confirmed PAINT edit through Undo, Redo and save. |
| Decorative placement | The matching `scripted`, `effects` or `background` row in `scene.planes` owns its rectangles, `art_receipts` and layer history. A receipt naming a different plane is invalid. Save a Strata document to retain it. |
| Queue inbox | `user://art_queue/<batch>/` holds the tier plan, job index, revision tags and verified receipts. A settled batch can be read offline. Opening a job does not resubmit it. |
| Personal library | `user://workbench/art-donors-v1/` stores editable donors. Patterns stores a flattened mask. The review profile holds human decisions keyed by run and source ID. These files stay outside document Undo. |

A placement records world `target`, `plane`, selected `parts`, `locks`,
`mode`, `review` and the editable `asset`. Keep its `id`, `parent`, `run`,
`model`, `settings`, `brief`, local rectangles and back-to-front `order`.
Optional `sources` retain other takes and ancestors. Optional `placed`
records the paint applied or carried forward at that location. Older rows may lack
both. A saved placement reopens without a queue, receipt cache or source
file. Cell history itself stays in memory.

**Brief** records the requested parts against the source in the local
profile. An imported repair must preserve the parent, brief, order,
unchecked parts and the bounds of each checked part. New designs from
the generators and donor tool fill gaps. Only explicit adoption can write.

**Find** uses the selection centre and latest placement per origin on
the active layer. An in-place repair checks that parent, the topmost
adopted part at each cell and the full current paint word. Deleted or
changed cells and unrequested parts stay untouched. A partial repair
keeps the original proposal and parent alongside the merged result.
Temporary protections expire on Clear or Close. Saved locks, protected
openings, sockets and Deck headroom constrain future proposals on that
plane. GEN Replace also skips placed art.

For [queue jobs](../systems/workbench-direct-art-batches.md#how-do-i-review-an-installed-queue-job),
the installed dispatcher owns execution. Workbench checks plan and job
identity, model, completion and reply integrity before validating geometry.
A queue asset keeps the batch, tier, job, prompt, guide, hashes and API
receipt with reported usage. Revisioned requests identify the series
and any retried job. Mixed parts name their contributing run, ID and
digest. Reading a revisioned job reconstructs its original cells and
finishes from `current_xywh_id_finish` and checks the context digest.
Differences from the fresh capture become exclusions. A change of layer,
capture, selection or locks after preview requires a new review.

The [join preview](../systems/workbench-direct-art-batches.md#how-can-i-spot-and-refit-a-bad-join)
reads a one-cell rim on the active layer. Only the inner footprint can
become proposal or receipt cells. The clearance probe and mark texture
belong to the preview and disappear with it. A flipped mix keeps the
original in `sources`. Its `mirror-x` settings identify the exact source
key and digest. The review follows those inputs through the same changed-cell
guards as the original mix. In-place repairs keep their original orientation.

### Editable donor input

[Donor…](../systems/workbench-direct-art-batches.md#how-do-i-reuse-hand-painted-or-imported-parts)
accepts one ordered Parts object or JSON with a nonempty string `id`,
`size` as `[width,height]` and a flat row-major `ids` array. Empty cells
are transparent. Supply a parallel `finishes` array for coatings. To name
parts, supply both a back-to-front `order` and zero-based `part_index`
for every cell. Otherwise the importer groups by material.

```json
{
  "id": "sight-port",
  "size": [3, 2],
  "ids": [62, 260, 62, 62, 0, 62],
  "finishes": [0, 82, 0, 0, 0, 0],
  "order": ["frame", "lens"],
  "part_index": [0, 1, 0, 0, 0, 0],
  "plane": "scripted",
  "sockets": [[0, 1], [2, 1]],
  "protect": [[1, 1, 1, 1]]
}
```

Optional `material_sha256` and `finish_sha256` cover the **original**
uncompressed planes separately, little-endian uint16 IDs and uint8
finishes respectively. The importer clips rectangles and protections
to `crop` (`[x,y,w,h]`), drops outside sockets, then applies `mirror_x`
and clockwise quarter `turns` to all surviving geometry. A crop fits
within 128 × 128. The new source's JSON `settings` retain `original`,
the source and plane digests, transform, `source_layer` and `target_layer`.
The [record validator](../../godot/scripts/workbench_art_record.gd)
checks the paint words. The running catalogue authorizes placement.

### Converting a legacy byte plane

Use [convert_donor.py](../../tools/worlds/convert_donor.py) for an
uncompressed plane with one material byte per cell. Supply the original
ID-to-name dictionary as JSON, including `"0":"empty"`. Names must match
valid material labels in the [target catalogue](../../native/include/cybersand/material.hpp).
The converter checks every used ID in the whole parent, including cells
outside the crop. It never guesses a label or interprets zero as erasure.

Run `python tools/worlds/convert_donor.py --help` for the full syntax.
Pass the original file and a new output path, `--labels`, `--size W H`,
`--crop X Y W H`, and the expected full-plane `--sha256`. Add `--crop-sha256` to
check a known extraction. Identify the source with `--namespace`, `--id`,
`--model` and `--layer`. `--orientation` labels the original alignment.
Transform it in the donor preview. The output keeps the exact crop
bytes as base64, parent dimensions and digest, crop rectangle and
digest, and the explicit old ID, label and target ID mapping in
`settings.original.legacy`. The model label is supplied by the author. The converter
creates no provider receipt.

## Local GEN brush and Saltline

**Current desktop candidate, 27 December 2026.** From **Maps → Saltline**
pause on the first gap and choose **Paint → Draw → GEN brush**. Keep
**Play** selected. Pick **Deck 1 · 17**, press **Next seed** and switch
**Proposed** to **Current** to compare the two spans under the same lights.
The cyan endpoints pin the two floors. **Keep recipe** replaces this one
region and preserves its editable mask. Undo and Redo include the seed.
Save the start and reopen it. Drive the Scout with D past the rinse tank,
continue over the spillway to the nursery, then hold A back to intake.

* For a new join choose **New**, **Deck** and radius 11. Drag between
  the exposed roof edges near (418,168) and (854,152) with a shallow bend.
  A deck follows the stroke inside the mask. It can rise a cell every five
  columns. The seed changes the underside and stripes. Fixed floors and 28
  clear cells above the deck are static checks. Obstructions, moved pins and
  protected holes in the tread give a conflict. Drive the result to test it.
* **Add** combines separate strokes. Lift the pointer, change the radius
  and continue on the same or a different part of the canvas. **Protect**
  paints freehand holes. Right-drag protects a box in any mode.
  **Back** removes one uncommitted stroke or protection. **Cancel** or
  Escape discards the proposal. **Brush** returns to ordinary painting.
* Start with **Bond** to repair gaps in brickwork, **Pipe** for copper
  banding or **Glass** for float panes and aluminium frames. **Bank**
  reads adjacent cover above the stroke before adding moss to exposed
  soil. **Liner** draws a hollow glazed shell with steel trim. Check seams
  in Play. **Fill gaps** preserves existing matter. Toggle it to **Replace**
  before starting a new patch on a painted cell. It samples that exact
  material and finish across the strokes, respecting locks, art placements
  and other retained output. The hollow part of a lining leaves the wall
  behind it intact.
* Change surface or seed and compare the same mask with its holes intact.
  Choose **Only** and paint over parts of a proposal to keep. Picks add
  together. **Back** drops one pick. A window frame stays in the same place
  when trimming. Unpicked cells stay editable outside this recipe.
* **Keep result** commits ordinary editable cells and detaches a revised
  recipe. **Keep recipe** retains the accepted mask on the current layer.
  Scenery planes use [Patterns](workbench-interoperability.md#patterns-and-copperlight)
  proof, their own Undo and a local recipe list. Deck uses a separate single
  Play stroke between two floor pins and needs the entire span.

The [GEN-007 workbench](../systems/generation-workbench-2.md) still owns
whole recipes, intermediate stages, grammar and field graphs. GEN-006 handles
residency. The [architectural generator](../systems/architectural-generator.md)
and [Strata](../systems/strata-authoring.md) retain their own layouts and
authored layers. The local brush needs none of these setups. It reuses PAINT
line masks and seeded noise. The combined surface footprint may contain up
to 262,144 Play cells or 16,384 scenery cells. `workbench_gen_mask.gd`
merges overlapping row intervals. Larger spans read the touched tiles in
sequence, including one row of cover for Bank. Their proposals use absolute
world coordinates, keeping window spacing and painted edges continuous.
Deck requires one capture including headroom. `workbench_gen_patch.gd` plans on copies. The controller
`workbench_gen_brush.gd` checks source identity and displays the difference.
Play acceptance uses `workbench_paint_editor_controller.gd`'s
`commit_proposal` with the expected old paint values. Only a full native
receipt installs the accompanying metadata. A stopped partial stroke retains
ordinary prefix Undo. A stale preview must be generated again.

Setup v2 may include Play `gen_regions`. Each decorative plane may carry
its own `gen_regions` inside the Strata document, validated before the
owner admits edits and restored together with the corresponding paint
by that plane's Undo. Each v1 row carries the target plane, recipe, path
of up to 4096 cell pairs, radius 1–24, seed 0–1,000,000, protected rectangles,
last generated nonempty paint stamps (`owned`) and, for a pinned Deck,
two floor coordinates. Extra surface strokes are optional `passes` of
path and radius pairs. A v2 row also admits radius 0, a one-cell line.
All passes share the 4096-point budget. Optional `omit` rectangles exclude
unselected or unmatched cells from every revision of this recipe without
locking other work. `workbench_setup.gd` validates these fields.
Older documents omit them. Older strict readers reject the new keys. Opening
a start restores its authored paint without running the brush. On revision
a changed or erased owned cell becomes a lock. Equal-value repaints cannot
be detected, so protect them explicitly. Other retained locks and adopted
art's protected areas and sockets are also read on the target plane.

Run `godot --headless --path godot --script res://tests/test_workbench_gen_patch.gd`
for sparse mask, seam, doorway and protection checks. With the matching
native extension, `test_workbench_gen_authoring.gd` exercises independent
strokes in a blank mounted Workbench, preview cancellation, single-step
Undo, manual override, save and reopening. These checks do not drive a route.

On 27 December, Godot 4.7 Windows Forward+ Vulkan (TITAN RTX, extension
`1f27534ca79b`, working changes over `16ee7be3fa`) passed the 39 checks in
`godot --path godot --rendering-method forward_plus --rendering-driver vulkan --script res://tests/test_workbench_gen_adoption.gd -- --lighting --desk`
with `CYBERSAND_PIXELBOATS_OUTPUT` set. Scripted mouse input replaced part
of a two-finish wall on Play and Scripted. The fixture compares picked cells
to the full mask, saves a hand-edited rear recipe, reopens it, detaches it
and undoes the detachment. `rear-current.png` and `rear-proposed.png` show
the same source under the same camera. This is an editing test only.

### Saltline evidence

Rebuild `godot/data/exemplar_maps/district.json` and its `.play` from
`tools/worlds/district.py`, `district_asset.py` and
`godot/tools/bake_service_district.gd` with NumPy and a matching desktop
extension. Example commands from the repository root with Godot 4.7 on PATH
and a writable capture directory in `CYBERSAND_PIXELBOATS_OUTPUT` follow.

```sh
python tools/worlds/district.py --godot godot
godot --path godot --headless --script res://tests/test_workbench_gen_patch.gd
godot --path godot --rendering-method forward_plus --rendering-driver vulkan --resolution 1440x900 --audio-driver Dummy --script res://tests/test_workbench_service_district.gd -- --lighting --spillway
```

Windows, 27 December 2026, `ac4b064663` plus concurrent exemplar registration,
Godot `5b4e0cb0f`, TITAN RTX Vulkan Forward+, default workers, native DLL SHA-256
`79940aaa03cbafa4904a9e010957bf1be933082ed31b3e38e6d23c3598f7cd74`,
standard operation watchdog. The scripted Workbench run passed 96 checks.
It drew and undid a roof span, protected an 8×11 opening, undid Scripted
Pipe without changing Play and refused a stale proposal and a beam at (517,357).
Deck 1 changed 1086 cells and kept the hand plate and a brass rivet. Both
panel receipts survived reopening. Afterward the tracked body reached x2110
at tick 2747 and returned to x174 at tick 5435. Wet and dry nursery beds
then contained 182 and 14 Trellis Bud cells respectively. This run used
scripted world input and Workbench controls in the source project. Independent
play and exported evaluator verification are separate.

## Approval and current boundary

**Experimental desktop addition · 21 December 2026.** Optional `surveys`
stores 1–16 authored material goals. Each carries label, hint, region
(x, y, width, height), material ID, signed nonzero change, gate rectangle
or [] and ink ID. Use at most 65,536 measured cells and 2048 per measured
side. The disjoint gate admits at most 4096 cells. Empty ink erases.
No sample, temporary run or observed result is a document field. See
[Meridian and Fieldwork](workbench-interoperability.md#meridian-and-fieldwork).


**Local integration candidate, 20 December 2026.** See the
[interoperability contract](workbench-interoperability.md) for the tracked
model and optional Setup v2 field `finish_region`. It stores [x,y,width,height]
in whole cells within the map. Progress is transient. Preserve the field
through named start reconstruction. It is absent from legacy starts and
older strict readers reject it. Studio layout and the Wideworld tour are
presentation state. The map itself is a normal editable start.


**Approved, 2026-11-08:** the owner directs incremental convergence of exploratory
authoring implementations into the ordinary main Shared Workbench. Desktop,
local-agent and remote-client interfaces share native authority, reconstruction,
authoring and persistence semantics; their permissions and budgets may differ.
This is a common semantic contract, not a newly implemented schema or permission
to promote every experimental feature. Preserve each feature's acceptance gates.

**Current candidate:** EXPLORE-001 PR #542 at `9319e689` reconstructs generated
terrain using generated-start v1 around unchanged Setup-v2. Its baseline comes
from the exact GEN-007 recipe/global region and material/source receipts; ordered
edits and actor spawns reconstruct the authored start. It does not save evolved
simulation state. Source: `godot/scripts/workbench_generated_map.gd`,
`workbench_setup.gd`, `shared_workbench.gd` and `workbench_generator_dialog.gd`.
The [generated-map contract](../systems/explore001-generated-playable-maps.md)
owns current formats, capacity and user controls. Accepted main remains distinct
from a reviewed or runtime-qualified PR.

**Unmerged successor candidate, 2026-11-10:** #559 Stage 1 adds direct batch drawing and worker completion in the existing owner; see the [direct art batch contract](../systems/workbench-direct-art-batches.md). It records confirmed edits in unchanged Setup-v2, without importing #531 runtime admission rules.

**Integrated candidate, 2026-11-11:** the
[PAINT + agent runbook](../operations/wb-art-paint-integrated-candidate.md) identifies
the current heads and their history-preserving reconciliation. It implements
native stored-material readback, reciprocal mutation/result exclusion, deferred
human completion and shared authored-history ordering. It retains both original
interfaces and uses the existing Setup/generated-start formats. It remains Draft;
its combined source-built acceptance is separate from either PR's earlier results.

**GEN-008 implementation candidate, 2026-11-13:** issue [#548](https://github.com/techrote/cybersand/issues/548)'s
**11 November revised specification** supersedes the earlier expanded Flatten
proposal. Accepted foundation `ac0d9fb944cb` includes #564/#565; this dedicated
Draft adds a native-backed authoring transaction on that foundation. The
[qualification and Owner workflow](../operations/gen008-flatten-qualification.md)
separates source-matched tests, retained-runtime publication and human acceptance.
Keep Draft/HOLD. The dated candidate paragraphs above retain their original scope.

## Common authored document semantics

The [Workbench composition contract](../systems/workbench-actor-composition.md#authored-data-options-and-compatibility)
retains the accepted optional actor-control extension within existing Setup-v2,
generated-start and material-baseline containers. WB-ACTOR-COMPOSE-002R additionally
admits optional finite `spawn_rotation_degrees` per actor and version-1 root
`sandbox_capacity` logical/body/proxy budgets. Missing fields retain zero rotation
and 8/64/64 limits; a saved larger composition is never silently truncated.
The optional Setup-v2 root field `start_pilot` is a positive instance ID
with an enabled human controller. Missing IDs and incompatible controls
refuse the start. Omitting the field preserves legacy selection and route
defaults. Inspection (`selected`) can name a different actor. Removing or
replacing the chosen actor or disabling its human control clears the choice.
Source, bounded cadence, starting equipment and compatible tuning are authored values. Live policy
memory, leases, issued observations, resource consumption, momentum and evolved
cells are not serialized by ordinary Save. Invalid definitions or controls refuse
the complete preparation while retaining the previous applied map and session.
Paused drag/rotation commits the authored start through one prepared transaction;
its value-only preview and temporary live physical mouse grab are not saved.
Live Brush/Eraser and their accepted authored strokes remain the existing
Workbench contract, including the distinct release endpoint and history fences.

**Approved requirements for convergence:**

| Part | Meaning |
|---|---|
| Baseline | Starting terrain supplied by existing ordinary setup, verified procedural reconstruction, or a versioned standalone material baseline |
| Authored changes | Ordered accepted edits after the baseline, including erase/replacement semantics; both human and agent changes must survive Save/reopen |
| Actors and configuration | Supported authored spawns, selection and applicable response/liquid/material policy; view metadata is separate from material content |
| Live session | Evolving native cells, tick, motion, active tasks and transient physics; not implicitly serialized by a starting-map Save |
| Provenance | Reconstruction-critical identity where required; descriptive origin/history must be distinguishable from required inputs |

These are semantic components, not mandated JSON keys or an unbounded operation
journal. Existing bounds remain enforced. Exhaustion must be explicit and must
not silently omit an accepted edit from the saved start. Ordinary Save persists
the authored start; Restore reconstructs it. Neither implicitly captures evolved
materials or promises deterministic coupled simulation replay.

**Approved:** use shared reconstruction/validation, native preparation/adoption
and authored-state recording services rather than interface-specific copies.
Native C++ remains authoritative; the existing worker owns installed cells.
Godot owns UI/input and main-thread scene/Rapier objects. Immutable copied
snapshots retain their existing lifetime. Remote adapters do not simulate cells.
An accepted queue entry is not proof of native application or durable recording;
future exact-cell authoring seams need acknowledged application and a defined
capacity/failure outcome for the authored record. This requirement is not a claim
that today's ordinary brush already has the agent bridge's durable receipts.

## World replacement and stale work

On the [experimental desktop route](workbench-interoperability.md#accepted-turns-and-recovery),
Main rechecks the current mailbox on adoption. A newer physical generation
may still carry the old render generation. A lost adoption holds both
clocks and retains the last authored setup for fresh reconstruction.
High serials from unrelated generations cannot spend the new owner's
physics or render receipts.


**Current/Approved convergence requirement:** generated install, Load and Restore
use the existing prepared-World transaction and one owner commit/adoption boundary.
Flatten has a separate authoring-data adoption boundary and never replaces a World. Before replacement commits, retire/fence active agent tasks and pending
proposals. Results from an older session/World generation/revision must not
authorize edits in the replacement. Refused/cancelled preparation preserves the
installed World and valid authored configuration/files. Preview/cancel remains
non-mutating. Actor and collider lifetime follows the existing host/Rapier owner.

Generation integers are not globally unique across processes. Remote identity
must include its owner/session identity plus native generation/revision. A client
reconnect to a live World is distinct from a fresh process or service restart.
Persistent transport sessions do not imply persistence of evolved simulation.

## Large Workbench starts and host-claim projection

**WORKBENCH-HOST-CLAIMS-001 candidate, 20 November 2026; Draft/HOLD:**
Workbench's source construction budget permits **32,768 rectangles**, while
`liquid_host_evidence.gd::_claims` permits **32,768 values per Array** in an
unverified host observation. A rectangle contributes five integer words
`[x,y,width,height,material]`: 6,553 rectangles fit that observation Array,
but 6,554 do not. These capacities govern different data and do not establish
the installed native bridge's actual construction capability.

The candidate keeps four authorities distinct:

| Stage | Data and authority |
|---|---|
| Source validation | `workbench_setup.gd` validates the authored start and coalesces its ordered edits. `microscenario_contract.gd::validate` validates the complete resulting definition and computes its SHA-256 from canonical JSON, including every ordered rectangle. |
| Native preparation | `microscenario_host.gd::install` passes the complete validated rectangle array, transport, Water semantics and options to `CyberDemoBridge.prepare_liquid_world`. The full source definition remains retained; native construction and material/body admission retain their own checks and receipts. |
| Unverified observation | Only when the validated definition is Workbench and its rectangle Array exceeds 32,768 words, `host_definition_claim` copies the definition dictionary and removes `rectangles` from that observation copy. All other definition fields remain. |
| Installation acknowledgement | The prepared token, native receipt and existing owner/physical commit fences determine whether the candidate is adopted. Creating an observation or its digest does not install a World or prove complete executed-host identity. |

The observation's `definition_projection` identifies the omitted `rectangles`
field, `flat_xywhm_integer_words` encoding, exact `integer_word_count` and
`rectangle_count`, and `validated_complete_definition_sha256`. Its explicit
status is `unverified_host_claim_projection`, schema version 1, with reason
`per_container_host_claim_capacity`. That digest identifies the **complete
validated definition**, not the smaller observation dictionary. It is source
identity supplied alongside independently checked native preparation, not a
substitute for native execution evidence. Projection consumes the validation
result inside the host installation path; it is not an alternative validator
for arbitrary or malformed geometry.

At or below 6,553 Workbench rectangles the original full observation is unchanged.
Non-Workbench definitions retain their complete claims and strict refusals.
No global claim depth/value/text budget, native World size, material, response,
liquid policy, body-mask or construction-work limit is widened. Unsupported
input refuses rather than truncating the construction array. The installed
`workbench_start_rectangle_capacity()` response must be checked separately;
an older 4,096-rectangle runtime or the legacy fallback is not upgraded by this
GDScript observation repair.

Source validation precedes preparation. Observation failure discards the pending
candidate before commit; native or final-owner refusal retains the valid old
World, authored start, physical ownership and observation. This change preserves
the existing prepared-World transaction, including its deferred readiness and
post-commit fault classifications. See the
[owner-bound observation contract](liquid-prepared-setup-and-receipts.md#owner-bound-construction-observation).

Ordinary Setup-v2 and generated-start-v1 Load/Restore still reconstruct their
full authored geometry through that same host. Neither saved format gains a
projection field, loses rectangles or becomes a save of evolved simulation.
The existing material-baseline format is unchanged. The
[qualification record](../audits/2026-11-20-workbench-host-claims-qualification.md)
owns exact source/runtime identities, boundary and refusal controls, installed
material/actor progression, and fresh-process saved-start results on each
actually tested platform. Keep this candidate Draft/HOLD until owner approval;
source capacity and static map checks alone do not qualify an installed build.

## Flatten and storage compatibility

**Current on the GEN-008 implementation branch; approved 11 November 2026:**
Flatten copies the complete current native **stored material IDs**, including
Empty and identities produced by material motion or reactions. It captures at a
completed tick boundary on the existing exclusive worker. It does not read RG8,
palette colours, fractional Water dithering, body masks or ballistic presentation.
The captured plane becomes the new authored baseline and earlier construction,
procedural reconstruction and manual/agent Undo/Redo history are discarded.
Subsequent supported edits use the same chronological history relative to it.

**The installed live World is unchanged.** There is no prepared-World call during
Flatten, no tick restart, cell-state initialization, actor respawn, Rapier rebuild,
velocity reset or change to simulation options/material laws. Simulation resumes
its ordinary owner loop after copying and may advance while the UI validates the
snapshot. Such later simulation changes are deliberately outside the captured
baseline. Actors retain live positions and velocities; their existing authored
spawns/configuration remain the normal Save/Load reconstruction inputs.

Flatten does not Save. Explicit **Save start** writes the standalone baseline,
supported acknowledged post-Flatten edits and unchanged Setup-v2 actor/configuration
metadata. **Load start** and **Restore start** construct a normal fresh World from
that data through the existing prepared native/Rapier transaction. Full saved
material identity is checked before publication. Old generator recipes, source
files and pre-Flatten painting instructions are unnecessary. Temperature,
velocity, fractional fluid quantity, airborne parcels, tick and other transient
physical state are not persisted by this material-only format.

### Native readback, edit fencing and failure atomicity

`CyberDemoBridge.capture_material_baseline` returns privately allocated, complete
ID16 and finish8 bytes, extent, SHA-256 and source generation/revision/tick. It is invoked
only by `CyberSimulationWorker._consume_material_capture`, outside a native tick,
and reads `World::stored_material` without mutating the World. No pointer to live
cell storage crosses the boundary. A single finite copy and value handoff replace
per-cell cross-language reads. `validate_material_baseline` checks complete length
and the real native catalogue before any narrowing. Staging explicitly detaches
the PackedByteArray so an old readback cannot alter the retained authored plane.

The request refuses queued/executing PAINT, agent chunks, legacy brush commands,
unconsumed receipts and prepared replacements. A native queue admission is not
an acknowledged edit. While capture/staging owns its slot, new construction edits
are refused; ordinary simulation is not paused. The request carries worker/session
World generation, owner request revision, authoring generation and a **15-second
bounded deadline**. UI polling and Cancel never wait for a thread join. A cancelled
in-flight copy can finish on the existing owner, but its retired token cannot
publish a new baseline. A failed capture, allocation, validation, stale token or
owner fault retains the old authored baseline/history and existing saved files.

Once the whole baseline is staged, `material_capture_finish(token,true)` checks
the lease again and advances the authoring generation and editor epochs. Main
then swaps authoring references in the same callback, without yield or a native
write. The independent authoring generation is necessary because paused Flatten
does not change native World generation/revision/tick. Old PAINT requests are
refused even if those native values still match. Legacy requests without the new
field are admitted only in initial authoring generation one. Old provider replies,
agent chunks and deferred turns are retired on successful adoption. Failure does
not retire unrelated history or cancel a pending model request.

No Undo Flatten, previous-World rollback or special simulated-world capture mode
exists. Ordinary subsequent Undo/Redo and explicit Restore retain their existing
bounded semantics. Process death before explicit Save cannot change an existing
named file.

### Recovery after a native owner fault

A failed native owner cannot be captured or edited. Its already acknowledged
authored document remains independent of the quarantined live World. Explicit
**Save start** may persist that retained document, including an unsaved flattened
baseline and subsequent acknowledged edits, once all edit and replacement work
has settled. Save does not read current native cells, attempt another Flatten,
reset the World, clear the fault or create a simulation checkpoint.

This recovery route bypasses only the general failed-owner admission refusal.
Queued/executing edits, unconsumed native completion receipts, agent/manual
queues, prepared replacements, pending Flatten and a partial-edit Save hold
still refuse Save. The editor and worker fences are checked again after polling
agent completions, so polling cannot admit new work through an earlier check.
A refusal does not discard the retained baseline/history or change valid saves.

After native failure, Save also conservatively refuses **any four-field legacy
disc recipe** in `applied.edits`. Those intended brush instructions have no
individual native acknowledgement, so their execution cannot be confirmed from
the failed owner. The refusal preserves the complete authored document. A retained
flattened baseline with acknowledged five-field PAINT/Art overlays remains eligible
once the other guards settle. This restriction applies only after owner failure;
healthy Save behavior and the Setup-v2/generated-start-v1 readers are unchanged.

After a successful Save, completely exit the application, restart and **Load
start** into a fresh native owner. Load reconstructs the saved material baseline,
acknowledged overlays and supported actor/configuration state with normal initial
physics. Runtime changes since Flatten remain outside that authored document.
Failed-owner **Reset / R** and **Restore start** remain refused for generated or
flattened starts because their legacy recipe-only recovery route cannot preserve
those baselines; the refusal directs the user to Save, restart and Load. Recovery
does not promise to turn unacknowledged or partial work into a saved edit.

### Paint encoding and standalone material-baseline v2

**Current candidate.** Ordinary starts, generated overlays, flattened starts
and Strata each serialize `paint_version: 2` in the starting Setup dictionary.
A paint value carries its material ID in bits 0–15 and its finish in bits
16–23. Source selectors and art source parts already carry IDs. Reusable
material stamps and exemplar maps distinguish the formats with their own
version field. GEN reconstruction still has its own fixed generator palette.

The binary baseline uses a three-byte cell. A little-endian unsigned
16-bit native ID starts at `3*(y*width+x)` and one finish byte follows.
Reserved or unallocated IDs and incorrect combinations of finish and base
are refused. Both sides measure 512–8192 in multiples of 64, up to
8,388,608 cells. A caller can provide a smaller staging budget.

| Extent | Raw bytes | Size |
|---|---:|---:|
| 512 × 512 | 786,432 | 0.75 MiB |
| 1024 × 1024 | 3,145,728 | 3 MiB |
| 2048 × 2048 | 12,582,912 | 12 MiB |
| 8192 × 1024 | 25,165,824 | 24 MiB |
| 4096 × 2048 | 25,165,824 | 24 MiB |

| Byte offset | Encoding | Meaning |
|---:|---|---|
| 0 | 8 bytes | CYSFLAT followed by zero |
| 8 | uint32 LE | Container version 2 |
| 12 | uint32 LE | Manifest size, up to 1 MiB |
| 16 | uint32 LE | Plane size, exactly three bytes per cell |
| 20 | 32 bytes | SHA-256 over manifest bytes followed by plane bytes |
| 52 | UTF-8 JSON | Manifest |
| 52 + manifest size | ID16 LE and finish8 | Stored paint in row-major order |

The manifest has exactly `format`, `version`, `encoding`, `width`, `height`,
`byte_count`, `sha256` and `starting_setup`. Format is
`cybersand-material-baseline-v2` and encoding is `uint16-le-finish8-row-major`.
The manifest hash identifies the plane. The header covers both sections.
The file limit is 25 MiB + 52 bytes. Full-precision JSON retains authored
placement. Post-Flatten overlays remain ordered, including Empty.

### Standalone material-baseline v1 container

**Compatibility.** Starts without the paint marker use ID8 plus finish8
for stamps, GEN ownership and Strata rectangles. A v1 flattened plane uses
`cybersand-material-baseline-v1` with `uint16-le-row-major`. The reader
verifies its original checksum and exact two-byte length before expanding
the copy in memory and computing the new plane hash. The named source
under `user://workbench/setup-<name>.json` remains untouched until Save.
The next Save records the current version, so reopening cannot apply the
conversion again. Legacy and v2 headers each require matching metadata.

Run `godot --headless --path godot --script res://tests/test_workbench_paint_migration.gd`
for the mixed envelope and ID checks. On the Windows Godot 4.7 headless
build with DLL `b3edacf3`, 32 checks passed on 27 December 2026, including
a switch from a finished low ID to 256 and 301 on a static rear plane,
Undo, Redo and a separate ambient observation. This tests the uploaded
data and surface image formats. It does not evaluate visual quality.

**Source and qualification boundary, 14 December 2026:** the recoverable
[#1014 source](https://github.com/techrote/cybersand/pull/1014) is
`bda9db9984d26fcd9982fe864a847af335f84263`, tree
`d1fafe6785fd6407c61fbf4b379e9e81903d2ab9`, based on admitted main
`bd060b2c8da15a69c1f00b68fdb26e88c92591c5`. It changes the GDScript codec,
native header and native fixture only. The same three files are byte-identical
in the frozen [#1013 application](https://github.com/techrote/cybersand/pull/1013)
`ae8e0fe99842be0162051645bd6e3809d9cc5853`; its successful hosted codec and
8M-cell save/reopen witnesses are integrated-application evidence. They do not
establish an independently built or fully qualified #1014 head. The inherited
Windows/Linux runtime manifests still bind the older native codec header.
Standalone source-matched runtime publication, applicable final-head gates and
independent admission remain required; Draft/HOLD is retained. See the
[qualification runbook](../operations/gen008-flatten-qualification.md#material-baseline-capacity-prerequisite-1014).

Read validates version, exact keys, dimensions, lengths, complete checksum,
current supported material IDs and the Setup metadata before preparation.
Unknown/truncated/corrupt encodings and excessive capacity are refused.
Write prevalidates, writes/flushes one unique temporary file and checks its complete
length. The native baseline-file replacement validates absolute same-directory
paths, then uses POSIX `rename` or Windows `MoveFileExW` with replacement enabled
and no copy/delete fallback. It never deletes the destination before replacement.
This provides atomic file-name replacement for the tested process/I/O failures;
filesystem and hardware power-loss durability are not part of this contract.
Godot 4.7's general Windows directory rename is unsuitable here because it removes
an existing target first. Failure removes only the new temporary file and preserves
the prior valid save. Save does not sample
live cells. The two existing **Setup-v2 and generated-start-v1 readers remain
operational**; CYSD1 and CYPS2 are unchanged.

**Historical superseded proposal:** the 8 November document at
[`5ae183cf`](https://github.com/techrote/cybersand/blob/5ae183cf2bce98fe667801a7b609a586bfc274be/docs/architecture/shared-workbench-authoring-data.md)
and the early issue comment describe an 8-bit baseline, World replacement,
actor respawn, tick-zero reset and bounded Undo/discard framework. The owner
withdrew those requirements on 11 November. They are provenance only, not a
second active specification or an alternative mode.

**Deferred:** sparse/content-addressed chunks, streaming persistence, Deep export,
complete physical-state saves and a general operation journal. They are not
prerequisites for finite-World Flatten.

## Strata authored composition successor — 2026-11-24

The Draft/HOLD [Strata Workbench contract](../systems/strata-workbench.md) adds a
distinct checksummed outer envelope at the normal named-start path. It embeds
the unchanged Setup/generated/GEN-008 play source and three static decorative
material layouts plus settings. Ordinary readers and Flatten's play-only meaning
remain unchanged. It does not claim exact multi-World physical continuation or
introduce a second play owner. All candidate native Worlds and copied display
packets are validated before ordinary play admission.

## Incremental source convergence plan

**Historical 8 November convergence register; later joins need current-source inspection.** Reconcile/rebase as
main advances and land qualified foundations promptly. Branch isolation protects
active work and evidence; it is not a permanent product split. Do not blindly
import unfinished branches or overwrite another owner's active files.

| Source/dependency at this checkpoint | Next bounded transition |
|---|---|
| #542 `9319e689`, based on main `1f82dac1` | Record this contract, promote only #542 to Ready under owner authorization, run resulting-head gates; no merge authorized |
| #529/#530 foundations consumed by #531 `3cb6792a` | Reconcile generated install/load/restore, task retirement and shared authored edits onto the admitted main source; preserve agent acceptance requirements |
| #545 `b7c62046`, stacked on #531; #547 `08e79b7b`, stacked on #545 | Restack transports after the shared foundation; keep one World/owner and common reconstruction. #545 currently starts ordinary Setup plus host stamps, not a qualified generated-manifest load path. Actual Codespaces acceptance remains separate |
| #543/#544 `e4bfd989` bounded shape planner | Admit one acknowledged exact-cell edit/recording seam before UI mounting; planning or queue admission alone is not persistence qualification |
| #402 `80bae884` and #409 `6bdab8ef` (stacked on #402) | Reconcile flyer options/Setup-v3/v4, actor configuration and explicit compatibility/migration tests; no competing save authority |
| #548 after the shared source/ownership handoff | Implement finite material-only Flatten and standalone save support on the common foundation; no implementation in #542 |

These heads identify the inspected checkpoint, not permission to force-update an
active branch. Re-read current heads/ownership before each join. Required order
follows dependencies and admitted source, not issue numbering. #542 need not wait
for the whole agent/transport stack to finish; no downstream gate is waived.

## Required integration evidence

**Planned join gate:** generate/install terrain in ordinary Workbench; authorize
an agent against that same World; apply/revise an edit; add human paint/erase;
Save; fully exit; reopen in another process; verify regenerated baseline, human
and agent edits and actor configuration; continue authoring. Assert native
application and authored-record outcomes, not just queue or UI success.

Replace/load/restore while a proposal is outstanding and verify stale refusal,
correct task retirement and unchanged state on failed preparation. Preserve
source-global versus local/agent coordinate frames. Run existing Workbench,
GEN-007/EXPLORE, painting and relevant agent/transport controls on the resulting
source with source-matched native libraries and Windows/Linux runtime evidence.
No combined pass is inferred from individually green branches.

#548 additionally requires full per-cell stored-ID comparison, unchanged live
World/tick/actor/transient state, stale-authoring refusal, corruption/capacity/failure
controls and fresh-process standalone-baseline persistence. A real native capacity
failure must quarantine the owner after Flatten and acknowledged edits; explicit
Save must preserve the settled authored document without capturing or restarting
that failed World. After the author process exits, a fresh process must reconstruct
every expected stored material and continue editing. Synthetic receipt failures
alone do not establish this recovery path. Human GUI acceptance is separate from
hosted graphics. No new numeric performance target is asserted by this contract.
