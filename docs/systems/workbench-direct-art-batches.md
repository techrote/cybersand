---
title: Direct art batches, WB-ART-002 Stage 1
status: Current
document-kind: contract
scope: Direct drawing, local staging for selective review, stored-native completion, Stop, shared PAINT ordering and Undo/Redo, authored-start persistence
canonical-for: [workbench-direct-art-batches]
last-reviewed: 2026-12-27
related-documents: [../architecture/shared-workbench-authoring-data.md, ../reference/status-and-roadmap.md, ../operations/cybersand-codex-development-handover.md]
---

# Direct art batches — WB-ART-002 Stage 1

## How can I generate and combine editable parts?

Pause and choose the target layer. **Play** changes simulation material.
**Scripted**, **Effects** and **Background** change the artwork on that
Strata layer. Make the layer visible and editable. In **Paint → Parts + art**,
select a doorway or other area to preserve and press **Protect**.
Now select the destination, up to 128 × 128 cells, and open **Batch**.
Check the layer, dimensions, origin and locks in the header. The sheet
reads that layer and a one-cell rim where available.

On Play, **Art batches → Parts batch** also accepts a request rectangle.
An untouched first request takes the PAINT selection or a 96 × 64 area
at camera centre. Editing X, Y, W or H sets the bounds. Hiding, revealing
or loading a saved selection leaves them alone. Drag **Select** with
Art visible to follow the next selection. **Fit** centres the request
on the selection, trimmed to 128 × 128, or on the camera with no selection.

* **Local rules** works offline. Select Flywheel, Condenser or Rail portal,
  choose palette, mirror and seed, then **Generate 3**. **Clear** reserves
  bottom rows. Leave at least 40 × 28 usable cells. The couplings follow
  nearby metal or pipe heights where available.
* **Import** in the drawer accepts independent Parts assets as a JSON
  array. **Source → Compare** groups up to three matching briefs with
  the same part order. Try **Relay Fin** at 96 × 64 or larger. **Copy source**
  exports the ordered material rectangles and identity.
* Pick a column, then set each part to A, B, C or **Off**. Orange hatching
  marks occupied or protected cells. **Mix → source** keeps an editable
  draft for this session. **Reject** records the author's decision locally.
* The sheet uses catalogue colours. Try the mix in the scene and switch
  **Current** and **Proposed** under the same lights. Check the counts of
  additions, replacements and skipped cells. **Adopt** applies only the
  reviewed changes. Undo and Redo follow the active layer. Save the full
  Strata scene to keep rear work.
* For a touch-up, select a point on the installed piece and press **Find**.
  Check the parts to change. **Batch → Local rules → Repair checked**
  offers Replate, Relight and Edge trim. **Brief** and **Import** also
  support external repairs. An unchanged paint value cannot reveal that
  someone repainted it by hand. Protect such cells explicitly.

### How do I reuse hand-painted or imported parts?

**Lift** copies the selected cells into parts grouped by material, including
their finishes and clipped protections. Select a new destination and open
**Batch → Saved** to reuse the copy. **Donor…** works with the current
**Source**, a local JSON **File…** or the **Clipboard**. Crop in source
coordinates, optionally mirror left to right, then turn in quarter turns.
Cyan marks sockets and orange marks protections. **Save & compare** keeps
the editable donor locally and stages a comparison when the selection fits.
A session-only warning means local storage failed. Neither action paints.

For one-byte inputs, [convert the original with its named catalogue](../architecture/shared-workbench-authoring-data.md#converting-a-legacy-byte-plane).
The [donor format](../architecture/shared-workbench-authoring-data.md#editable-donor-input)
accepts a single ordered Parts asset or a row-major material plane.
**Saved** belongs to this profile. An adopted placement travels with the
saved document, including the source geometry needed for later repairs.

### Can an existing Art provider propose editable parts?

Select **Art provider** in the contact sheet. **Settings** returns to
the ordinary Art model profile. Set the provider, model, token allowance,
timeout and key if required. Reopen **Parts batch**, type a short brief
and use **Send brief** or **Send repair**. Opening, comparing and placing
cost no requests. Each explicit Send requests up to three alternatives
in one call. Depending on the provider this can incur charges.

The request includes the direction, role, local size, orientation,
couplings, clearance, protected rectangles, selected palette, PAINT
choices, and the selected cells plus a one-cell border with finishes.
Repairs include the original editable parts and the checked names.
The seed is a model hint. It only guarantees repeatability in Local rules.
The ordinary Art Traffic view retains the request and reply under the
provider’s redaction policy.

`workbench_art_parts_request.gd` accepts a JSON object with one field
`variants`, containing one to three objects keyed by the requested part
names. Each part contains local integer `[x,y,width,height,material_id]`
boxes. The provider supplies geometry only. The host assigns source,
run and settings, saves requested and returned model IDs, usage if
available, digests and repair fingerprints. The provider callback uses
the `part-proposal` owner through `ArtProvider.send_owned`. It cannot
reach the ordinary Direct drawing completion. Valid siblings of a
malformed variant remain available. A repair can write only within
the original part footprint. Changed selection, world or locks retire
the preview. **Stop** or closing the sheet retires its owned request.

The [placement contract](../architecture/shared-workbench-authoring-data.md#material-parts-and-review-receipts)
covers ownership, coatings, source lineage and saved locks for hand,
local, provider and queue proposals. The live catalogue checks material
availability again before placement.

Batch Lab tiles and Architecture crops continue to store two-byte, little-endian
material IDs. Capturing a v2 Workbench baseline copies the complete ID and
retains the separate finish plane in source provenance. Batch Lab reconstructs
an isolated material layout without those finishes and verifies the native
three-byte readback before starting an attempt.

### How do I review an installed queue job?

Choose **Queue · Terra** or **Queue · Astra**. Dispatch uses the signed-in
Windows user's installed ArtGenQueue. The selected tier can incur charges.
Opening the sheet, reading jobs and reviewing proposals send nothing.

1. Describe the job and set **Takes** to the number of requests. **Custom…**
   accepts smaller footprints, a role and unique comma-separated part names
   in back-to-front order. Choose a mounting edge or **Free**.
   **Briefs → Edit direction** gives you a multiline editor. **Save as**
   keeps the design controls locally. Applying a brief uses current cells
   and locks, with automatic pins if size, layer or protections conflict.
2. Open **Pins…** to toggle attachment cells. Wheel to zoom, right-drag
   to pan, **Fit** to see the rim and **Auto** to restore the mount.
   The outer rim is read-only. Orange areas are protected. **May vary**
   describes where changes are welcome. Press **Use pins**. Repair keeps
   the original sockets and variation.
3. **New** creates a fresh batch ID. **Review brief** or **Review repair**
   shows the actual guide and outgoing prompts, including geometry,
   palette, locks and neighbouring cells. Enqueue from that review to
   start work. The **Enqueue** menu also sends a new design or repair
   immediately, without the review step. Closing the sheet leaves
   dispatched jobs running.
4. **Jobs** recalls the tier, batch, revision and original footprint.
   Switch to the original layer first. If the job is outside your view,
   the camera brings it back at the current zoom when it fits. Use the
   previous view to return. A visible footprint keeps its framing.
   **Read** accepts a batch ID on
   the chosen tier. The sheet refreshes pending work and lets you use
   finished takes as they arrive. The editable count opens per-job status,
   receipt, response, prompt and guide. Missing token usage stays unknown.
   A completed receipt can still yield invalid geometry. Incomplete,
   failed, uncertain and rejected jobs supply no editable take.
5. Use the A/B/C menus to bring any three compatible takes into view.
   Read another batch for the same origin, brief, order, scope and parent
   to compare across revisions or tiers. The menu identifies tier,
   revision and reported usage. Fit notes fill in while the menu is open.
   A slot swap keeps the per-part choices. **↻** adds the measured
   problem to the editable direction for a new design, including missed
   pins and sample local coordinates to avoid. A custom revision keeps
   its mounting direction and clearance unless their controls change.
   Recalled jobs retain their protected rectangles across sessions.
   Workbench counts these separately from changed or occupied cells.
   A revision of a repair keeps the original job locks for that same
   parent. Applying another template starts a new brief. A mixed
   placement inherits job locks from its contributing takes only.
   Current protections on the canvas always apply.
   **Revise one** in job details or **↻** on a take prepares a single
   successor with a fresh ID. Edit the direction and check the tier
   before submitting. Sibling takes remain available.

**Jobs** prefers a matching placement at this origin, then an exact
brief with the same part order. If **Source** still belongs to another
brief, **Compare** explains the mismatch and keeps the takes in view.
Use **Mix → source** to retain an unplaced mix for repair.

### How can I spot and refit a bad join?

1. Check the advice beside **Compose**. **Marks** highlights missed pins
   in yellow, detached cells in violet and blocked paint in pink. Orange
   marks unmatched rows where unpinned material reaches a neighbouring
   edge. A pin requests point contact. A ceiling lamp need not fill the
   side wall. **Edges…** still measures both sides. Hover for counts
   and coordinates. These are observations on the current layer.
2. **Edges…** compares the fitted mix, source alone and current cells.
   Pick a left or right recess. The silver rim shows neighbouring material.
   Probe depth defaults to eight cells. Set it to the empty width you
   need. A border recess may simply be the end of the crop. **Copy note**
   copies measured rows and placement details for the next brief.
3. **Probe in scene** carries these exact rows and the requested depth
   into **Try**. Blue shows empty cells, red shows obstructions. Switch
   A/B/C or Mix and use **Mark** or **Hide** beside Adopt to inspect the
   fitted picture. **Current** still shows the unmodified scene.
4. For an unplaced design, **Flip mix** mirrors horizontal geometry while
   keeping host pins, protected areas and A/B/C fixed. Toggle back or
   choose the original in the scene. **Donor…** can transform the
   donor's own sockets with its geometry instead. For placed parts use
   **Find → Batch → Compare** and refit the checked part alone.

Socket coverage counts material belonging to the fitted part. Mint pins
touch a four-way neighbour on the outer rim or a shoulder beside an
interior pin. In a repair, an unchanged pin still joins the original
assembly even though it is locked against writes. Late changes and
unrelated host cells cannot connect two pieces of trim.
Separate pin groups may be intentional. These diagnostics never grant
write access, veto a placement or establish structural support or passage.

For current revisioned jobs, Workbench compares the saved material and
finish context with the new capture and holds changed cells out of the
proposal. Original and current protections both apply. A repair also
needs the exact parent. Earlier plans require the original selection,
paint choices, locks, source and surrounding cells to reproduce the brief.
If the open preview expires, recapture before adopting. The [inbox and
placement records](../architecture/shared-workbench-authoring-data.md#material-parts-and-review-receipts)
have different lifetimes.

Use **A**, **B**, **C** and **Mix** to inspect variants with the selected
part mask. Play keeps a separate temporary light history for each one.

When **Compare** is opened on the latest placement, each compatible
saved take becomes a fresh revision of the current source. Only existing
material shared by the same named part in both takes can change.
The first column holds the placed colours. Its unchanged preview keeps
Adopt disabled. Switch to another column to compare under scene lighting.
The original take, current parent and derived source have distinct
identities. Comparing a previous take never replays a stale repair.

### Recorded queue exercise on Windows, 27 December 2026

The following counts describe the earlier Fittings exercise. Its Astra
job is synthetic. See the [current Windows handoff](../operations/material-district.md)
for subsequent live submissions and saved-receipt comparisons.

On #1079 at `c8fbe16345` with the custom parts, contact and Find changes
in this checkpoint, Godot 4.7 stable `5b4e0cb0fd` ran Forward+ Vulkan
on Main's TITAN RTX with native SHA-256
`c51bdf92d3a15862e26cc2d0fb5cef6e56f453bb870fdfcb622a31bacfcea4f9`.
The five plan IDs in `godot/tests/fixtures/parts-queue.json` are
`wb-acac-first` (a/b/c), `wb-winder-drum`, `wb-wall-radiator`,
`wb-bracket` and `wb-small-beacon` (a/b each). The first used
Queue.cmd from PowerShell with a Workbench-generated plan. Workbench
submitted the other four via that entry point. These 11 completed
Terra Free jobs consumed 28,033 tokens per their receipts.
An initial repair launch under the portable profile failed before
dispatch because its local app data path hid the installed interpreter.
The PowerShell child now restores the Windows known folder for Queue.cmd.

The two adopted repairs changed 608 of 6,468 and 440 of 3,696 cells
respectively, including a one-cell rim in each comparison. The drum
kept housing B, mechanism C and signal A, without lines. Repair B flooded
the hub in cyan, so A was kept. The beacon's first take touched both
sockets but left 242 disconnected cells. B had continuous geometry.
The fixture preserves those alternatives and raw reply text.

Run `godot --path godot --script res://tests/test_workbench_queue_authoring.gd -- --pilot-by-instance --lighting --desk`
on the Windows engine with a clean profile and a writable
`CYBERSAND_PIXELBOATS_OUTPUT` directory for captures. This scripted
control exercise uses the recorded replies and a synthetic Astra job,
never submits, and uses the existing Workbench operation watchdog.
It also substitutes a full-bay rectangle in a repair, checks that the
other take survives, and refuses to apply the old brief over changed
cells. On Main the first 119 checks covered Undo, Redo, reopen and Find.
An additional check from the Windows Playbook on `01e9bb3ea6` exposed
an expired repair on Try in Play for the already placed drum. With the
refit change the 127-check run also compared the current take against
its sibling after reopening, changed 390 of 6,468 cells in the mechanism
and restored all cells and sources with Undo. The editable Fittings save is the output of this exercise.
The existing provider fixture passed 71 checks separately. These are
scripted Workbench observations, with no independent play or traversal
claim and no live Astra result.

### How was this exercised?

On 27 December 2026 the Windows x64 Godot 4.7 headless
`res://tests/test_art_panel_ui.gd` check passed 394 assertions with
Art source `0e1b431eea`. It includes 520 × 320 and 640 × 400 layouts
at 100%, 125% and 150% with Protect visible. The previous row kept
both a Focus label and a Fit button, pushing the prompt and status off
the right edge. Fit now sits beside X, Y, W and H. A hidden Select gesture
previously displaced the request on reveal.

The Vulkan Forward+ run of
`godot --path godot -s res://tests/test_workbench_art_provider.gd -- --lighting --desk`
with Art source `23a3c5d10d` and concurrent Strata edits passed 68 scripted
checks on a TITAN RTX with native SHA-256
`c51bdf92d3a15862e26cc2d0fb5cef6e56f453bb870fdfcb622a31bacfcea4f9`.
The local fixture supplied three motors. The authoring script took housing
A, mechanism B, signal C and no lines. It painted a mark at (249, 204),
sent a repair for the mechanism, rejected one overflowing part, and adopted
a valid plate. Of 6,468 cells in the bay and its rim, only 613 visible
mechanism cells changed. The script compared the complete before and after
arrays through Undo, Redo and reopen, including the mark. This used the
real HTTP client and a loopback fixture, with no inference or paid calls.

Earlier on 27 December 2026 the scripted 1280 × 720 Windows x64 Workbench
exercise `godot --path godot -s res://tests/test_workbench_art_provider.gd -- --lighting --desk`
passed 57 checks under Godot 4.7 Vulkan Forward+ on TITAN RTX with
art source `de798175a3` and native SHA-256
`1f27534ca79bcd2476e62509497a6bdef3006c14b9b5faf0919d7d65139db6d2`.
Use an isolated profile and set `CYBERSAND_PIXELBOATS_OUTPUT` and
`CYBERSAND_SOURCE_REVISION` to capture frames and `lifetime.json`.
The test uses the operation watchdog from the empty desktop harness
and a ten-second loopback timeout. A first fixture exceeded the existing
rectangle work limit. The corrected source keeps the frame hollow around
the front plate. A failed repair exposed selection checks lost on reopening
the comparison sheet. The sheet now carries the checks forward.
The test includes a deliberately out-of-bounds repair alongside two valid
alternatives, a later hand mark, Undo, Redo, Stop and a named reopen.
The production LM Studio HTTP route reached a local server returning
authored motor parts. There was no inference, external service call,
independent play or automated approval.

On 27 December 2026, Windows x64 with Godot 4.7, Vulkan Forward+ and TITAN
RTX, `test_workbench_local_batch.gd` passed 52 scripted checks at 1280 × 720.
The art source was `5b3e828edf` with concurrent material work and native
`79940aaa03cbafa4904a9e010957bf1be933082ed31b3e38e6d23c3598f7cd74`.
Run Godot with `--path godot -s res://tests/test_workbench_local_batch.gd`
and an isolated profile. The test uses the existing operation watchdog and
a fresh 512 × 512 canvas. It combines three variations, protects a cutout
and two pipe couplings, rejects a repair, keeps a later manual brush mark,
undoes, redoes and verifies cells and source records after reopening.
An independent editable fixture array exercises Import, Compare and a
stale target. There was no paid batch, independent human review or gallery
submission.

## How do I review a Direct JSON batch before drawing?

On paused Play in **Saltline**, open **Art batches → Direct JSON**. In the
**Fit** row set X 510, Y 267, W 68, H 40. Choose **Hard wall (58)** and allow
**Erase**. Enable **Protect** at X 513, Y 268, W 2, H 3. Paste this
rail and directional arrow, then choose **Stage**.

```json
[
  {"shape":"rectangle","x0":510,"y0":267,"x1":575,"y1":272,"sockets":[[525,270]]},
  {"shape":"disc","x":516,"y":271,"radius":1,"material":0},
  {"shape":"polyline","points":[[516,288],[570,288],[558,278],[570,288],[558,298]],"width":4}
]
```

The panel opens **Parts + art** with a local preview. Toggle **01 Rectangle**
off, press **Preview** again and compare the proposed arrow with current
Play. **Adopt** uses the usual PAINT history. **Close** discards the preview.
**Patterns** keeps the selected parts for a decorative layer. **Draw** still
submits directly to the normal native drawing queue.

Stage uses the Direct JSON parser, Tools permissions and Art rasterizer.
The field and socket coordinates are in canvas cells. A protected box is
clipped to the request and retained as a local mask and destination lock. Erase
cuts a transparent hole through earlier drawing operations, leaving existing
Play untouched. One polyline is one checkbox. The first operation can include
a `source` object with nonempty `id`, `run`, `model` and `settings` strings.
Missing identity comes from the program and settings hash and the model
defaults to `direct JSON`. Staging sends no model request. The retained
material rectangles, sockets and masks are local to the asset.

The request rectangle must fit on the canvas and within the 128 × 128 Patterns limit.
Art proposal limits apply to staging, including 64 expanded primitives and
262,144 candidate cells. Ordinary Draw keeps its streaming behaviour.
Changing the request rectangle, drawing, permissions or native source during preparation
invalidates the candidate. **Stop** cancels it. The review rechecks Play
and protects existing materials outside Empty and Hard Wall, even with
**Gaps only** off. The adapter in `art_batch_review_stage.gd` only compiles
values. The existing review owns preview and selective adoption.

On 27 December 2026 the local staging changes on the shared authoring
branch passed `test_workbench_surface_review.gd` with 69 checks in lit
Vulkan Forward+ at 1440 × 900 and 53 headless. The scripted example
above used PAINT readback before and after staging, a disabled erase
and a changed Focus. The existing `test_art_batch_native.gd` passed
148 checks headless. The Windows source player used Godot 4.7 stable
`5b4e0cb0f`, TITAN RTX for rendering and the same native extension as
the [Tide Mill comparison](../operations/breakable-worlds.md#what-happened-in-the-27-december-2026-vulkan-comparison).
No provider request or paid generation was exercised by these checks.

## Approved collaborative stages — 25 November 2026

The [collaborative successor](../operations/art-workbench-collaborative-evaluation.md)
uses this executor for individually approved finite stages. `submit_guarded`
adds copied source identity, explicit destructive permission and a host budget.
The worker checks the identity at admission and inside exclusive native mutation;
only an acknowledged completed receipt advances the next chunk's source.
Protection, body coverage, palette, scope and the Empty/Hard Wall source rule
remain enforced. Previously painted concrete/metal outside `[0,58]` cannot be
recolored or carved through this authority. Preview exposes that restriction.
Stop retains actual prefixes; continuation needs fresh context and approval.
Native history remains shared with ordinary painting, with no atomic multi-stage
transaction or competing mutation engine. See the [context/proposal contract](art-native-context-proposals.md).

## Candidate and purpose

**Current candidate, unmerged:** issue #559 Stage 1 on
`codex/agent-art-workbench-v2`, based on main
`d4b18e7f06839b35c8f6a66195206da0f33c5fa3` (includes #542).
#531 is read-only reference; none of its controller/configuration modules is
imported. Physics/material defaults are unchanged. This is a
small direct-drawing interface in the ordinary desktop Shared Workbench, not
another World. The [provider candidate](workbench-art-providers.md) implements
context, conversation, scanlines and multiple turns. The
[integrated Draft candidate](../operations/wb-art-paint-integrated-candidate.md)
preserves these features beside the complete PAINT editor, with a source-built
native readback binding and shared mutation/receipt ordering.
Its current shared Undo/Redo implementation is newer than the qualified
`d33c10e4` package. Earlier direct-drawing and integration passes do not qualify
this new history behavior.

### Repair checkpoint — 2026-11-11

The owner-directed repair branch `codex/wb-art-repair-20261111` preserves #560
head `e5bf2916` and its implemented context, scanline, multiple-turn, provider and
diagnostic features. The repair adds one native read-only binding,
`stored_material_at`, backed by `World::stored_material`; physics, `World::get`,
material IDs and defaults remain unchanged. It requires a rebuilt source-matched
GDExtension and refuses before writing if that API is missing.

The exclusive worker explicitly excludes transient body masks before both paint
and erase, checks source eligibility against stored IDs, and confirms the actual
stored ID after each write. Receipts distinguish requested, checked, changed,
unchanged, excluded, refused and confirmed counts, plus before/after rows and
generation/revision/tick. Failed writes retain the actual prefix and any unexpected
actual material change; no requested-material success is inferred from an overlay.

Diagnosis correction: native masked `Wall` is ID 1, whereas UI Hard Wall is 58.
At the inspected #560 head the existing `[0,58]` source restriction already
excluded a masked cell indirectly. The review's exact false-success example is
not claimed reproduced. The repaired API and explicit mask test remove that
semantic dependency while preserving the human-selected destination palette.

Deferred human strokes are removed only after the replay call returns. A failed
admission or World replacement produces explicit refusal feedback and a durable
traffic event, with pending/admitted/refused human counts. `admitted` means queued,
not native-applied; the original legacy brush admission remains distinct from the
later PAINT integration's confirmed completion path. The original brush radius
and ordering are preserved.

In the integrated branch, accepted deferred gestures use PAINT's existing
planner, native executor and history recorder. The callback runs after recording;
success, partial writes, planner cancellation, stale source, refusal and World
replacement each complete the token explicitly. The next agent chunk waits for
that result. The current integrated history seam records native-confirmed agent
changes in the same chronological timeline as manual gestures; it advances the
shared source fence instead of discarding valid manual history. A PAINT recovery
hold still blocks agent drawing.

Focused repair tests: `test_art_stored_material.gd` covers actual native workers
1/4 and body masks over stored Empty/Wall/Hard Wall, with separately labelled
synthetic rejection fixtures; `test_art_deferred_manual.gd` reproduces refused
replay and replacement; the original mounted art/provider suites remain required.

Open **Shared Workbench → Art batches**. The floating, hideable test input
preserves the canvas layout. Draw/Stop sit beside its title, with shared Undo and
Redo controls labelled **Shared edit history · manual and agent edits**. Enter ordered JSON,
select an XYWH work area, optional protected rectangle and enabled materials.
Hard Wall is material 58; erase is 0. No credential, source/Git check, pricing,
mandatory preview or prepare/apply exchange is required to draw.

```json
[
  {"shape":"rectangle","x0":32,"y0":32,"x1":95,"y1":159,"material":58},
  {"shape":"disc","x":64,"y":70,"radius":12,"material":0},
  {"shape":"line","x0":32,"y0":180,"x1":95,"y1":200,"material":58},
  {"shape":"pixels","points":[[40,190],[42,191]],"material":58}
]
```

Rectangle endpoints are inclusive; discs contain exactly the integer points
within squared radius; lines use integer Bresenham endpoints inclusive. Pixels
are explicit integer world coordinates. Shapes must fit the installed finite
canvas; selected work-area and protection intersections are skipped at execution.
Input errors leave the interface available for correction.

## Ownership, capacities and completion

`art_batch_plan.gd` validates geometry and lazily emits points. Rectangle/disc
raster buffers do not grow with the entire drawing. `art_batch_executor.gd`
streams one outstanding chunk to the existing `simulation_worker.gd` owner.
The existing `MAX_BRUSH_FOOTPRINT_CELLS` (4096) is an internal chunk size,
**not** a batch or lifetime edit ceiling. Explicit pixels are not limited to 32.
Input/recipe storage still consumes ordinary process memory; this is not a claim
of unbounded capacity. No new native storage, native locks or physics is added.

The worker applies points with the ordinary native `emit_disc(..., radius=0)`
primitive, alongside ordinary brush execution. On the exclusive World thread it
checks installed canvas, selected area, protected rectangles and source material:
only existing Empty or plain Hard Wall cells can be overwritten. A hand-finished
wall remains protected. Direct and Collaborate offer the native PAINT catalogue
and require the author to enable destination IDs. The worker reads the full paint
value before and after each eligible point and reports checked/changed/excluded
counts plus per-point readback, World generation and tick. Enabled materials are
also checked at queue admission. No main-thread direct World access is added.

Queue acceptance is `queued`, never applied. `executing` means the worker has
claimed a chunk. Completion follows actual receipts for every chunk; failures or
Stop preserve/report a partial prefix. Unchanged points count as checked, not
changed. Excluded cells are distinct from failed writes. Readback is bounded to
one chunk and consumed, not accumulated as an exhaustible receipt store.

## Shared Undo and Redo

The Art batches Undo/Redo buttons and PAINT's buttons and shortcuts operate on
one chronological history. Only confirmed stored-material changes enter it.
Adjacent bounded parts of one direct batch or model drawing submission share
an action: one Undo reverses the retained parts, and Redo reapplies them in
order. A human edit between chunks closes that group and has its own entry.
Undo never jumps over later manual work to target an earlier agent action.

Use Stop and wait for batch execution, native receipts, deferred human edits,
image capture, provider activity and any scheduled follow-up turn to settle.
An idle native chunk boundary alone does not enable Undo. After retirement,
Undo can reverse the confirmed applied prefix of a stopped drawing; cancelled
or unacknowledged suffixes never enter history. The operation uses PAINT's
bounded native preflight and receipt path. Its trusted human inverse can
restore the recorded materials without granting ordinary agent submissions
broader material, source, protected-region or work-area permissions.

History retains at most 32 parts and 1,048,576 edit cells, with at most 262,144
cells per part. The UI labels a partially retained group **Agent drawing
(retained tail)** and explains when its older part is no longer undoable.
No-change agent receipts preserve the existing Redo branch. Simulation, World
replacement or another mutation outside the recorded timeline still invalidate
history through its generation/revision/tick fence. History is session-local.

Confirmed history results append a human canvas-result turn and durable
`history_result` event, with applied counts and continuation/refusal status.
They do not rewrite earlier model receipts or automatically request another
model turn. The chosen conversation/context mode still governs future requests.

The existing persistence limits also apply to history replay. Agent streaming
does not preflight the entire authored recipe, so a highly fragmented result
can exceed 32,768 stamps or the 1 MiB save envelope. Save then refuses, and
Undo/Redo can also refuse a target part before writing if its intermediate
authored recipe exceeds those limits, even when the eventual group baseline
would be compact. The UI reports the actual confirmed progress and refusal;
there is no promise of unbounded or atomic rollback for arbitrary agent output.

## Stop, replacement and ordinary painting

Stop increments the worker epoch and cancels a not-started chunk. An executing
chunk can finish; the executor consumes its receipt and reports its actual prefix
before becoming inactive. Old-epoch submissions are refused. No uncertain replay
or rollback is attempted. A new batch is accepted only after retirement.

New/Load/Restore discard stale callbacks from the old authored recipe and use the
existing native replacement transaction. A retained settings/actor transition
while drawing requests Stop and asks for retry after the current acknowledgment;
this prevents transferring live cells without their recorded authored prefix.
Geometry/settings rejection before replacement admission does not interrupt a
batch. A later native-preparation rejection retains the old World and its
confirmed authored prefix after the request-time Stop.
Human strokes during a chunk are delivered before the next chunk and recorded in
that same order with their original brush radius. Their pending queue reuses the
existing worker command capacity; a full queue explicitly refuses further strokes
until the chunk finishes. Ordinary camera/zoom, physics and paint controls remain owned by
the existing workbench.

## Save semantics and existing format boundary

The final integrated candidate fences Save on the common native mutation slot,
including ordinary brush queues and unconsumed receipts. It refuses without
altering an existing named file or consuming an unowned agent result. A requested
replacement stops old work but keeps its authored recording reference until the
new World is actually installed; rejected native preparation must preserve the
old confirmed prefix in both the live World and its saved start. The
[integrated runbook](../operations/wb-art-paint-integrated-candidate.md#final-hardening-and-evaluation--2026-11-12)
records the demonstrated failure and resulting-source qualification.

Only native-confirmed changed cells enter `Setup.edits`, coalesced into ordered
horizontal/vertical rectangles. Save while art remains queued/executing asks the
user to Stop or wait; it cannot serialize unseen pending work as applied. After
Stop, Save/reopen includes the confirmed prefix and excludes the cancelled tail.
The shared Setup-v2/generated-start format and byte limit remain unchanged.
The integrated candidate retains PAINT's current `MAX_STAMPS`/`MAX_RUNS`
capacity corrections. An excessively fragmented authored start can
therefore draw successfully but fail Save with the existing explicit format
error. No silent truncation, second save schema or material Flatten is introduced;
#548 separately owns that successor. Save reconstructs authored start, not evolved
physics state. The integrated manual editor uses PAINT's native-confirmed
recording and recovery rules.

## Qualification and launch

Run from the candidate checkout with its pinned Godot 4.7/native runtimes:

```powershell
C:/Godot47/Godot_v4.7-stable_win64_console.exe --headless --path godot --script res://tests/test_art_batch_native.gd
C:/Godot47/Godot_v4.7-stable_win64_console.exe --headless --path godot --script res://tests/test_workbench_input.gd
C:/Godot47/Godot_v4.7-stable_win64_console.exe --path godot -- --workbench
```

Linux graphical case: `xvfb-run -a GODOT --path godot --audio-driver Dummy
--rendering-method gl_compatibility --script
res://tests/test_art_batch_native_render.gd`. Set `WB_ART_EVIDENCE_DIR` to an
existing/creatable directory to retain the original post-draw PNG. CI's normal
`CYBERSAND_TEST_ARTIFACT_DIR` is also supported. The `_render` suffix routes the
wrapper through the repository's existing graphical runner; both tests are
automatically discovered. Draft-skipped production CI is not a pass.

Dated execution details and runtime hashes are recorded in the Stage-1 PR/issue
handoff. Windows headless/native checks and Linux rendered checks are distinct
from human Windows graphical acceptance and from later genuine model inference.
The test explicitly uses two native workers, without changing production defaults.
The shared apply seam publishes current frame settings before preparation captures
its revision, fixing first-render construction retirement reproduced in Xvfb.
No merge or Ready promotion is authorized.
