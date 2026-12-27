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

On paused Play, **Select** a rectangle and open **Paint → Parts + art →
Batch**. Alternatively, set **Focus** and **Protect** in **Art batches** and
choose **Local batch**. The contact sheet reads this area and a one-cell
border through PAINT. It uses local rules and never sends a provider request.

* Select **Flywheel**, **Condenser** or **Rail portal**. Choose a palette,
  mirror direction and seed. **Clear** reserves bottom rows, useful for a
  route beneath a machine. Leave at least 40 × 28 usable cells within the
  128 × 128 Patterns footprint. The two couplings follow adjacent metal or
  pipe heights where available. **Generate 3** shares the footprint and
  part names across variants.
* **Import** in Parts + art accepts an array of independent editable
  assets in the Brief schema. Select a **Source** in Batch and press
  **Compare** to group up to three with identical briefs and part order.
  A source can also come from Direct JSON Stage. **Copy source** preserves
  each original material rectangle, order and identity.
* Pick an entire column, then change any part to A, B, C or Off. Orange
  hatching flags occupied and protected cells. The sheet uses catalogue
  colours. **Try in Play** shows the mix under the actual world lights.
  Switch to **Current** and back to **Proposed**, then **Adopt** to paint.
  **Reject** is a profile decision. The generator cannot change that vote.
* To touch up placed art, select its original location, choose its source
  in Parts + art, check the affected components and reopen Batch.
  **Repair checked** offers Replate, Relight and Edge trim. Choose one or
  mix the repaired components. The final Play preview verifies each change
  before adoption. For an independent model repair, use **Brief** and
  **Import** on its parent instead.

The generator in `workbench_art_foundry.gd` records its procedural identity,
seed, settings, ports and context hash. The source of a mixed part includes
its input ID, run and content digest. Adopted `art_receipts` optionally retain
`sources` (ordered editable planes and ancestors) and `placed` (local runs
actually placed or carried forward). Existing documents need neither field.
New local designs fill gaps. In-place local repair checks the latest matching
placement, its exact parent, the topmost adopted part, stored values, removal,
current locks and doorway protections. A manually repainted identical value
is indistinguishable, so protect such cells explicitly. Source planes and
adoption records retain 16-bit material IDs. Each placement checks the
running catalogue. A changed target invalidates the contact sheet.

Batch Lab tiles and Architecture crops continue to store two-byte, little-endian
material IDs. Capturing a v2 Workbench baseline copies the complete ID and
retains the separate finish plane in source provenance. Batch Lab reconstructs
an isolated material layout without those finishes and verifies the native
three-byte readback before starting an attempt.
Undo removes the placement and its receipt in one PAINT transaction. The
usual setup budget applies to the complete provenance before painting.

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

On paused Play in **Saltline**, open **Art batches → Direct JSON**. Set **Focus**
to X 510, Y 267, W 68, H 40. Choose **Hard wall (58)** and allow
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
clipped to Focus and retained as a local mask and destination lock. Erase
cuts a transparent hole through earlier drawing operations, leaving existing
Play untouched. One polyline is one checkbox. The first operation can include
a `source` object with nonempty `id`, `run`, `model` and `settings` strings.
Missing identity comes from the program and settings hash and the model
defaults to `direct JSON`. Staging sends no model request. The retained
material rectangles, sockets and masks are local to the asset.

The Focus must fit on the canvas and within the 128 × 128 Patterns limit.
Art proposal limits apply to staging, including 64 expanded primitives and
262,144 candidate cells. Ordinary Draw keeps its streaming behaviour.
Changing Focus, drawing, permissions or native source during preparation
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
