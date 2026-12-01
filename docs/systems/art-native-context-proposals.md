---
title: Art native context and typed proposals
status: Current
document-kind: contract
scope: Draft collaborative Art value schema, bounded native context, no-write preview, source policy, knowledge and deterministic fixture evidence
canonical-for: [art-native-context-proposals]
last-reviewed: 2026-12-01
related-documents: [workbench-art-providers.md, workbench-direct-art-batches.md, ../operations/art-workbench-final-evaluation.md]
---

# Art native context and typed proposals

This contract describes the collaborative native authority and the
ART-WORKBENCH-WORKFLOW-003 presentation/recovery successor to #780. The successor
remains Draft/HOLD. Source behavior and executable contracts below do not
establish physical owner acceptance or genuine model creativity. The mission
ledger owns actual application, platform and package qualification identities.

## Native observation and information boundaries

The ordinary PAINT controller remains the sole consumer of its native capture
receipts. Its Art capture callback supplies a copied completed material plane;
Art does not inspect a mutable World or independently take a PAINT result.
A capture requires an acknowledged paused source and a finite selected rectangle.
Transient body coverage, native failure or a source change can refuse capture.

`art_world_context.gd::build(capture, policy, decisions)` accepts only a
completed `capture` receipt identifying `CyberNativeCellWorld`, with its exact
region, material count, generation, revision, tick and authored-baseline
generation. The observed generation must equal the captured generation.
Rendered pixels cannot stand in for stored material identities.

The result contains a private copied `_capture`, a model-visible `model`, an
`inspector`, source and policy identities, and a context digest. Only `model`
is suitable for provider transmission. Private material arrays are retained
solely for host preview and comparison. The context builder has no network,
credential, filesystem, audit or SceneTree access.

| Value | Bound and interpretation |
| --- | --- |
| Selected capture | At most 262,144 native cells, wholly inside the installed World |
| Model context | At most 24,576 UTF-8 JSON bytes; excess refuses with an explanation |
| Occupancy | A 16 by 16 grid: observed, nonempty and source-policy-eligible counts |
| Exact transmitted samples | At most 32 deterministic spatial-bin-center samples, each with world x/y and native ID |
| Material distribution | Exact histogram of the selected captured region, not the entire World |
| Creative objective | 4,096 characters |
| Style | 128 characters |
| Pinned constraints | At most 16 strings of at most 512 characters |
| Current-session decisions | Last eight admitted string entries, each at most 256 characters |
| Protected regions | At most 32 finite native rectangles |
| Destination palette | Between one and 32 distinct native byte IDs |

Cell samples are stratified across both selected dimensions; short or narrow
regions adapt the grid, and selections of at most 32 cells expose every cell.
The `native_sampling` metadata records the deterministic method and grid shape.
A sample states only its actual captured cell value, without inferring unsampled
identities. Disabling native summaries also omits this sample metadata.

The inspector explains included and omitted information, context bytes, source,
material-plane SHA-256, selected knowledge provenance and the context digest.
It explicitly omits full desktop content, unrelated windows, private files,
credentials, old audits, unselected World regions and automatic cross-session
conversation restoration.

`include_native_summary=false` removes histogram, occupancy and native samples
from the transmitted envelope. The host still needs its private native capture
to validate a proposal. `include_knowledge=false` omits all knowledge cards.
Both choices are visible and included in the request policy identity. An admitted
proposal retains the values used at compilation. Changing only those disclosure
choices for a subsequent request does not alter its native construction policy.

The occupancy grid describes stored materials. It makes no assertion about
load-bearing physics, actor intentions, reachable routes, equipment operation
or appearance. The tool-state description is separately supplied by the host;
unprovided state is explicitly unspecified.

## Host policy and creative constraints

The host supplies `extent: Vector2i`, `region: Rect2i`, `protected:
Array[Rect2i]`, `allowed: Array[int]` and `allow_destructive: bool`.
Optional objective, style, complexity, variation and pinned constraints are
copied into the admitted context. Complexity is sparse, balanced or dense;
variation is finite between zero and one.

A model cannot replace those host values. A proposal can narrow its region but
cannot enlarge it. A changed palette, protection or pinned brief requires a
new context. Model-provided host source identities, budgets, receipts, approval
flags, arbitrary executable instructions and unknown fields are refused.

Pinned natural-language intent guides a model but is not a geometric proof.
For enforcement, express passages and important structures as protected
rectangles. A future model may misunderstand prose; the host still checks its
actual raster against the explicit policy.

**The existing Art source policy remains Empty (0) or Hard Wall (58).** Other
stored materials remain protected. Destructive approval allows replacing or
erasing supported occupied source cells; it does not grant authority over Metal,
Glass, actor masks or other protected native materials. A model cannot promise
those changes through ordinary Art. The familiar manual PAINT authority remains
separate.

## Versioned proposal

`art_authoring_proposal.gd::parse_text(text)` accepts one complete JSON object
or one enclosing JSON code fence, with a 131,072-byte UTF-8 bound. It rejects
partial JSON, a bare operation array and arbitrary surrounding prose.
`model_instruction(mode)` describes the same finite schema to a configured
provider.

A minimal proposal is:

```json
{
  "schema": "cybersand-art-proposal-v1",
  "title": "Reviewed structural frame",
  "summary": "A bounded frame with an open interior.",
  "region": [16, 16, 128, 128],
  "assumptions": ["This is material geometry, not operating machinery."],
  "unresolved": [],
  "stages": [
    {
      "id": "frame",
      "title": "Outer frame",
      "depends_on": [],
      "operations": [
        {
          "shape": "outline",
          "x0": 24,
          "y0": 24,
          "x1": 120,
          "y1": 120,
          "width": 3,
          "material": 58
        }
      ]
    }
  ]
}
```

All coordinates are absolute native World integers. Rectangle endpoints are
inclusive. The example is not permission to use those coordinates in another
World; the actual host region and fresh native observation remain decisive.

Supported primitives are the established rectangle, disc, line, pixels,
polyline, polygon and seeded airbrush. Outline expands into at most four
nonoverlapping rectangles, with width 1 through 32. Repeat expands one
primitive item at a finite integer step, with count 1 through 16; nested
repetition is refused. Point primitives admit at most 256 points.

Each proposal has one through eight stages, at most 64 expanded native
primitive operations, at most 262,144 conservative raster candidates per stage
and at most 1,048,576 candidates overall. These are host-computed bounds.
Sparse shapes are charged for candidate traversal, not merely eventual hits.
The model cannot lower an estimate to escape admission.

Stage IDs are unique short identifiers. Dependencies may name distinct earlier
stages only. Unknown, cyclic or forward dependencies refuse. Native modules,
articulated machines and Architecture-specific stages are explicitly unavailable
through this isolated schema; their owning qualified authority is required.

Outstanding `unresolved` questions keep a proposal visible and prevent native
approval. The zero-write preview can separately report `geometry_ok=true`,
`decision_required=true`, `status=needs_decision`: this means its raster has no
native policy conflict, not that the questions have been answered. The owner may
edit/revalidate the typed proposal locally, request a revision, or explicitly
accept the listed questions as assumptions. The last action creates a new
proposal revision, preserves the exact question strings and previous revision,
records an owner-disposition event and repeats compilation/preview. It creates
no native fact or construction approval. It is unavailable for hard conflicts,
stale captures or construction already in progress. Combined assumptions still
must fit 16 strings of 512 characters; over-capacity consolidation is an explicit
local edit. The model cannot clear owner constraints by describing a conflict as
uncertainty.

Local JSON correction is bounded to 131,072 UTF-8 bytes, reuses the existing
compiler and preserves the last admitted proposal on parse/admission failure.
Compiler diagnostics identify the stage and operation/material for recoverable
geometry errors. Correction never dispatches a provider request.

## Compilation, revision and zero-write preview

`compile(raw, context, policy, previous={})` returns normalized geometry,
finite stages, source/policy/context identities, conservative budgets and an
understandable error or warnings. It does not own a World or invoke a provider.

A revision records its parent proposal digest and identifies added, changed
and removed stage IDs. The model cannot weaken the separate pinned policy.
The host retains previous proposals and must decide whether a new request is
a revision, a separate proposal or a replan after native work.

`art_authoring_preview.gd` uses the existing lazy `art_batch_plan.gd`
raster against a private copied material plane. `configure(compiled,context)`
binds the exact compiled source. Each `poll()` advances at most one ordinary
4,096-cell chunk; the existing raster also yields over sparse misses. Cancel
retires the preview without native mutation.

The session retains three distinct values: next-request `context`, immutable
`proposal_context`/`proposal_policy`, and `execution_context` advanced only by
acknowledged native stage readback. Reinspecting context cannot replace the
proposal capture. Preview still checks the exact original context/source/policy
digests; it does not relax its identity predicate. Live construction checks all
owner region, palette, protection, destructive, source and brief constraints,
using the proposal's two original disclosure flags. Those flags alone may differ
for a future request. The next stage must match the expected post-stage material
hash before execution. Real native drift, changed owner constraints, a skipped
dependency or interrupted stage still stops continuation.

Capture mismatch diagnostics expose safe boolean differences for context,
source, policy and missing capture. Session refusal audit events include reason
codes and proposal identity, without private capture arrays or credentials.

Individual-stage inspection uses the same completed preview. It retains at most
nine copied material planes (the initial plane and up to eight ordered stages),
bounded to **9 MiB** at the maximum admitted 262,144-cell region. These private
diagnostic arrays are not serialized into model context, preview receipts or
the proposal notebook. Returned stage differences are detached copies and reuse
the existing overlay renderer; no separate rasterizer or construction engine is
introduced.

**Preview selected stage** compares that stage's predicted before/after planes,
including the expected effects of its predecessors. It changes neither the
execution cursor nor approval. **Whole-plan preview** restores the original
projection; **Inspect next stage** returns the inspector to the applicable native
stage. The owning session requires current source/policy and admission generation
before showing a stage overlay. Historical revisions clear it, and stale captures
cannot present a current-source lens. Predicted geometry stays explicitly
distinct from native material readback.

The preview checks actual emitted points, not only bounding rectangles.
It refuses any requested cell outside scope, in a protected rectangle,
outside the palette, on a source material other than 0/58, or requiring
destruction without permission. A conservative bounding overlap is shown
during compilation; only a real raster conflict causes the final refusal.

A successful preview supplies per-stage requested, predicted changed and
unchanged counts, introduced/removed material counts, and before/after
material-plane hashes. At most 32 conflict samples are displayed, with the
complete conflict count and explicit omitted count. Later stages use the
predicted result of earlier stages, so a later attempt to repaint newly
introduced protected Metal also refuses.

These values are predictions, never native receipts. `zero_native_writes`
describes this preview's authority; it does not claim that another system or
the owner could not change the World while the preview was being prepared.

The session pins an executable-input fingerprint immediately after successful
compilation and before emitting its observable admission audit. The private
preview retains the same fingerprint over its copied input: typed proposal,
ordered expanded stages, operations, bounds, budgets, source, policy and owner
decisions. Individual approval, finite-plan review and stage lenses require both
identities to match. Preparing a later disclosure packet is outside this identity
and does not invalidate reusable geometry.

If executable host data changes after admission, refreshing a projection cannot
legitimize it, including before a first preview exists. The session refuses and
requires explicit local typed-proposal correction/recompilation or a fresh
admission. A copied old material projection cannot authorize changed commands.
Observable preview-completion and native-approval audits also have generation,
admission and executable-input checks after callbacks: Stop remains Cancelled,
a replacement keeps its own preview, and a real source change publishes stale
refusal before the session can be observed as idle.

## Execution remains under native ownership

The collaborative host requires explicit native construction approval and exact
native source validation before every stage. Approval can cover one stage, or an
immutable, reviewed finite Art sequence in Rapid/Guided. The ordinary per-stage
route remains the default and the only Architecture route. It submits through the existing Art batch
executor, which preserves native chunk ownership, source protection,
acknowledged before/after receipts and the shared PAINT history.

Rapid prototype, Guided, Structured collaborative and Advanced are bounded
presentation profiles from `creative_workflow_policy.gd`. All require reviewed
one-shot request disclosure, including loopback fixtures, and separate native
construction authority. Rapid emphasizes the next stage with optional full-plan
detail; Guided shows the whole proposal; Structured shows stage details and
conversation intents; Advanced exposes specialist controls. Rapid and Guided
also offer **Review remaining plan**, followed by a distinct **Approve N remaining
stages** action. Structured/Advanced retain the per-stage presentation. No profile
automatically authorizes construction, performs inference or introduces another
construction engine.

The explicit Context review displays endpoint/model, region, native observations,
knowledge, current-session content, optional imagery and omissions. Pagination
is one disclosure. Automatic refresh after a reply or native receipt prepares
future context but does not mark it reviewed. Review context opens that disclosure;
the subsequent Approve and send click consumes its one-shot identity. Busy
admission, repeated clicks, changed destination/source and cancelled preparation
remain fenced at eventual dispatch. Stage/revision inspection is preserved across
status publication, and historical revisions remain read-only.

Each stage is still a separate native operation, including within an explicitly
approved finite sequence. There is no multi-stage atomicity, automatic rollback
or indefinite model loop. Manual drawing stays available.
A relevant source change invalidates the pending approval; the owner must
refresh/replan. A skipped stage cannot silently satisfy dependencies or
reuse a later prediction made from its geometry.

Stop retains only the actual acknowledged native prefix. A fresh continuation
must use the current observed World and obtain its own approval. Native
Undo/Redo and authored-start Save/Open remain the existing independent
authorities; saved history is not a cross-session execution approval.

## Finite Art plan review and approval

The December 1 extension adds `creative_plan_review.gd`, a copied-value review and
ephemeral session-owned grant. It has no provider, native editor, executor or
persistence API. The review binds the entire ordered executable plan, including
completed stages, its proposal/capture/policy identities, all scopes, protected
regions, permitted materials, destructive flag, operation and raster budgets,
dependency order, and projected before/after material hashes. The current native
source, expected material plane, remaining index and two-minute execution bound
also belong to the reviewed fingerprint.

The first action prepares and displays that review; it submits no operation.
The initial presentation shows stage titles, readable material names and IDs,
cell counts, footprints, scope, protection and finite limits. An optional exact
detail control exposes the same review's native source and hashes without
altering its fingerprint. The
second action authorizes that exact fingerprint once for the current session.
The session then consumes one stage immediately before the existing guarded
executor admission. After synchronous audit callbacks it checks source, policy,
the exact admission fingerprint/cursor and the finite deadline again. It does not
submit the next stage recursively from a receipt callback.

Every completed stage still obtains actual native material readback. The grant
advances only when completed status, exact requested/changed/unchanged accounting,
zero excluded/refused cells, expected after-material hash and native source
continuity all agree. A later poll can then consume the next reviewed stage.
The deadline is checked during active work as well as at admission/readback.
Stop, expiration, failure, drift, a new proposal, relevant owner-policy change,
history operation or a switch to per-stage modes retires the remainder. There
is no implicit retry, automatic rebase, persistent permission or model request.
A cancelled or interrupted stage retains its acknowledged prefix and is never
promoted to verified completion.

A reused proposal can have the same geometry digest as an earlier construction.
Current native-result presentation therefore also binds the session's admission
generation. Earlier receipts remain retained in traffic/history, but cannot
appear as proof that the newly admitted instance has already executed.

## Local proposal notebook

`art_proposal_notebook.gd` keeps up to **24** named entries in a **2 MiB** local
`user://art-proposal-notebook.json` document. Saving is explicit. Each entry
contains a label, save timestamp, content identity and a bounded typed proposal:
title/summary, original region, assumptions/questions and ordered geometry.
It contains no World capture, private material array, source/policy authority,
native receipt, provider configuration, image, disclosure grant or construction
approval. Unknown envelope/stage/operation fields are refused.

The notebook uses the existing `workbench_file_transaction.gd` closed-byte
verification and native sibling-file replacement. A malformed, oversized or
unreadable existing notebook blocks writes and is preserved; it is not silently
reset. This provides the existing completed-file replacement guarantee, not a
cross-process editing lock or a new power-loss durability claim.

**Reuse with fresh preview** obtains a new bounded native capture and runs the
ordinary compiler/preview under the owner's current region, palette, protection,
destructive setting and brief. The optional explicit alignment translates the
original region origin into the selected region; it performs no scaling or scope
expansion. The whole saved footprint must fit. Invalid material/bounds/schema
admission retains the earlier admitted proposal. Geometry that passes compilation
but conflicts with actual materials/protection remains an inspectable refused
preview and never gains native authority.

Before computing its content identity, the notebook canonicalizes every validated
integer geometry field (including width, radius and seed) and continuous airbrush
parameter. Full-precision JSON and a semantic reload check preserve the same
typed values across a durable save. The ordinary primitive validator checks
shapes and expanded operation limits without rasterization or World access;
only canonical proposal fields are persisted. This value validation does not
replace fresh native admission on reuse. Invalid, nonintegral, nonfinite or
out-of-range primitive values are refused rather than truncated or clamped.

Saving, inspecting, translating and previewing a notebook entry cause zero HTTP
and zero native writes. Reuse does not undo existing construction, restore
previous execution receipts, satisfy dependencies or carry approval across
sessions. A successful fresh preview requires its own stage or finite-plan
approval.

The extension regression `test_art_workflow_extension.gd` exercises the mounted
native Workbench, durable geometry reload, rejected authority fields/corrupt-file
preservation, fresh identical-geometry admission, explicit bounded translation,
palette refusal, one finite approval with three separate readbacks, Undo/Redo,
pre-dispatch cancellation, genuine within-stage partial-prefix Stop, actual
source drift, copied stage lenses, and post-audit plan/cursor mutation or grant-only
revocation. Current workflow facts and displayed results both use the admission
identity and the current native source; prior receipts cannot supply verification
for newly reused geometry or material changed by Undo/Redo or manual editing.
Acknowledged counts and original verified receipts remain visible as historical
facts without asserting present occupancy. The regression also exercises first-
admission and individual-stage audit mutation, explicit safe recompilation,
benign disclosure reinspection, preview-audit Stop/replacement, and current-source
verification after history changes.
The same regression selects **Terraced arcology study** through the actual
Offline examples control, then captures, previews, saves, reviews, approves and
verifies its three stages through shipped controls. It independently checks the
protected passage, final-stage Undo/Redo and notebook reuse. The result records
the explicit fixture region, ordered native stage IDs, acknowledged change counts
and complete observed material hash; it does not call fixture admission directly
for that owner route.

Runtime/platform results belong to the source-specific workflow qualification
record; the test's presence alone is not a passing or owner-acceptance claim.

## Bounded knowledge and provenance

`art_knowledge_context.gd` contains four small reviewed cards. They are
selected by explicit brief/style keyword relevance, with at most three cards
and 4,096 bytes of card content. The inspector records matching terms and
omission reasons. There is no automatic network retrieval, repository scan,
audit ingestion or executable example import.

| Source | Immutable authority | Use and limit |
| --- | --- | --- |
| Native Art contract | CyberSand accepted main `00cdb02f103265b6dc5224c68283e9a0c8cb449f`, `docs/systems/workbench-direct-art-batches.md` | Native source, geometry and receipt constraints |
| GOLDMAPS rubric | sandmapsreference `b9535405853a5cd16e4bba968ec7167222861c42`, blob `256b609b1f5c18cfee0f2f5f7b0435c517b52681` | Negative space, structural legibility, preservation and honest evaluation |
| GOLDMAPS prior-reference review | Same commit, blob `3c8e134b52e2bc46f399ee3173f15d9472c8957b` | Apparatus/workspace relationships and distinct structural expression |

The GOLDMAPS cards are source-pinned research interpretations. They do not
claim that any map has owner Gold adoption, that a visual mechanism functions
physically, or that the examples are native construction modules. External
text remains untrusted reference data and grants no execution permission.

## Creative fixtures and evidence claims

`art_creative_examples.gd` supplies nine explicitly deterministic examples:
industrial repair, structural facade, science-fiction interior, revised
arcology, preserved courtyard, palette foundry, interrupted workshop, staged
megaframe and alien vault. They require an admitted region of at least
128 by 128 and at most 262,144 cells and Hard Wall in the palette.
Selecting an example creates values only; application remains reviewed.

`godot/data/art_collaborative_briefs.json` retains 24 distinct owner-style
briefs, including ambiguity, contradiction, revision, Stop and stale-context
cases. Four are labelled held out for a future owner-operated genuine-model
cohort. The deterministic fixture policy knows their mappings; its outcomes
do not establish model generalization.

The pure `test_art_creative_cohort.gd` comparison retains every terminal
outcome and the failed precursor to a repaired proposal. Fixed identical
packets are compared as one stage, finite stages, knowledge-disabled context
and native-summary-disabled context. Identical geometry is a control, not a
causal retrieval or creativity result.

The separate `test_art_collaborative_native.gd` campaign uses the actual
ordinary Workbench, PAINT capture, existing native Art executor, original
chunk receipts, protected-region readback, complete material-plane hashes
and ordinary authored-start Save/reopen. It pairs staged constructions with
matched geometry through the original direct route in separate virgin
regions. Native before/after diagnostics and actual displayed Workbench
screenshots are labelled separately. Timings expose both scenario wall time
(including readback and image artifacts) and per-stage native submission to
terminal time, summed separately. Only the latter has a matching scope in
the direct control. Fixed arm order and differing stage boundaries mean these
are observed fixture costs, not a randomized performance or causal speed claim.

Static Empty rectangles are clearance diagnostics only. Actor traversal,
physical stability, playfeel and subjective usefulness need their own
observations. A successful fixture demonstrates compiler/context/native
behavior and source custody; no genuine model invocation or paid inference
is implied.
